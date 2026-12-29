import Foundation
import HealthKit
import Observation

/// Data kesehatan hari ini untuk ditampilkan. nil = tidak ada data.
struct HealthSnapshot: Equatable {
    struct Beat: Equatable { let hour: Double; let bpm: Double }
    struct Sleep: Equatable {
        /// 0 nyenyak, 1 ringan, 2 REM, 3 terjaga
        let level: Int
        let start: Date, end: Date
    }
    var steps: Double?
    var kcal: Double?
    var minutes: Double?
    var heart: Double?
    var resting: Double?
    var oxygen: Double?
    var sleepHours: Double?
    var beats: [Beat] = []
    var sleep: [Sleep] = []
    var battery: Int?
    var stress: Double?

    static let sample: HealthSnapshot = {
        let beats = stride(from: 0.0, through: 18, by: 0.25).map { h -> Beat in
            let day = h < 6 ? 56 : 74 + 9 * sin(h * 1.3)
            return Beat(hour: h, bpm: day + 5 * sin(h * 7) + 52 * exp(-pow((h - 16.5) / 0.6, 2)))
        }
        let t0 = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-3600)
        var t = t0
        let sleep = [(1, 35), (0, 55), (1, 40), (2, 25), (1, 50), (0, 40), (3, 8), (1, 45), (2, 40), (1, 35), (2, 45), (1, 20)].map { l, m -> Sleep in
            defer { t += Double(m) * 60 }
            return Sleep(level: l, start: t, end: t + Double(m) * 60)
        }
        return HealthSnapshot(steps: 7432, kcal: 386, minutes: 24, heart: 78, resting: 58, oxygen: 98,
                              sleepHours: 7.2, beats: beats, sleep: sleep, battery: 82, stress: 31)
    }()
}

/// Membaca dan menulis Apple Health.
@MainActor @Observable
final class HealthHub {
    private(set) var stored = HealthSnapshot()
    private(set) var connected = UserDefaults.standard.bool(forKey: "healthOn")
    var message: String?

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var lastHeartWrite = Date.distantPast
    private static let bpm = HKUnit.count().unitDivided(by: .minute())
    private static let written: Set<HKSampleType> = [
        HKQuantityType(.heartRate), HKQuantityType(.stepCount), HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.restingHeartRate), HKQuantityType(.oxygenSaturation), HKCategoryType(.sleepAnalysis),
    ]

    func connect() async {
        guard HKHealthStore.isHealthDataAvailable() else { message = "Apple Health tidak tersedia di perangkat ini."; return }
        let read: Set<HKObjectType> = [
            HKQuantityType(.stepCount), HKQuantityType(.activeEnergyBurned), HKQuantityType(.appleExerciseTime),
            HKQuantityType(.heartRate), HKQuantityType(.restingHeartRate), HKQuantityType(.oxygenSaturation), HKCategoryType(.sleepAnalysis),
        ]
        do {
            try await store.requestAuthorization(toShare: Self.written, read: read)
            connected = true
            UserDefaults.standard.set(true, forKey: "healthOn")
            await refresh()
        } catch { message = "Apple Health tidak bisa dihubungkan: \(error.localizedDescription)" }
    }

    // MARK: Baca

    func refresh() async {
        guard connected else { return }
        let now = Date(), day = Calendar.current.startOfDay(for: now)
        var s = HealthSnapshot()
        s.steps = await sum(.stepCount, .count(), day, now)
        s.kcal = await sum(.activeEnergyBurned, .kilocalorie(), day, now)
        s.minutes = await sum(.appleExerciseTime, .minute(), day, now)
        s.heart = await latest(.heartRate, Self.bpm, since: day)
        s.resting = await latest(.restingHeartRate, Self.bpm, since: day.addingTimeInterval(-2 * 86400))
        s.oxygen = await latest(.oxygenSaturation, .percent(), since: day.addingTimeInterval(-86400)).map { $0 * 100 }
        s.beats = await heartCurve(day, now)
        s.sleep = await sleep(since: day.addingTimeInterval(-6 * 3600), until: now)
        s.sleepHours = Self.asleep(s.sleep)
        stored = s
    }

    private func predicate(_ a: Date, _ b: Date) -> NSPredicate { HKQuery.predicateForSamples(withStart: a, end: b) }

    private func sum(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ a: Date, _ b: Date) async -> Double? {
        let q = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate(a, b)), options: .cumulativeSum)
        return try? await q.result(for: store)?.sumQuantity()?.doubleValue(for: unit)
    }

    private func latest(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, since: Date) async -> Double? {
        let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(id), predicate: predicate(since, Date()))],
                                        sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 1)
        return try? await q.result(for: store).first?.quantity.doubleValue(for: unit)
    }

    private func heartCurve(_ day: Date, _ now: Date) async -> [HealthSnapshot.Beat] {
        let q = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.heartRate), predicate: predicate(day, now)),
            options: .discreteAverage, anchorDate: day, intervalComponents: DateComponents(minute: 15))
        guard let all = try? await q.result(for: store) else { return [] }
        return all.statistics().compactMap { s in
            s.averageQuantity().map { .init(hour: s.startDate.timeIntervalSince(day) / 3600, bpm: $0.doubleValue(for: Self.bpm)) }
        }
    }

    private func sleep(since a: Date, until b: Date) async -> [HealthSnapshot.Sleep] {
        let q = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate(a, b))],
                                        sortDescriptors: [SortDescriptor(\.startDate)])
        guard let all = try? await q.result(for: store) else { return [] }
        return all.compactMap { s in
            let level: Int
            switch HKCategoryValueSleepAnalysis(rawValue: s.value) {
            case .asleepDeep: level = 0
            case .asleepCore, .asleepUnspecified: level = 1
            case .asleepREM: level = 2
            case .awake: level = 3
            default: return nil
            }
            return .init(level: level, start: s.startDate, end: s.endDate)
        }
    }

    /// Lama tidur tanpa menghitung dua kali bila beberapa sumber mencatat jam yang sama.
    private static func asleep(_ list: [HealthSnapshot.Sleep]) -> Double? {
        var total = 0.0, until = Date.distantPast
        for s in list where s.level < 3 && s.end > until {
            total += s.end.timeIntervalSince(max(s.start, until))
            until = s.end
        }
        return total > 0 ? total / 3600 : nil
    }

    // MARK: Tulis data dari band

    private static let band = HKDevice(name: "Xiaomi Smart Band 10", manufacturer: "Xiaomi", model: nil, hardwareVersion: nil,
                                       firmwareVersion: nil, softwareVersion: nil, localIdentifier: nil, udiDeviceIdentifier: nil)

    /// Detak jantung langsung. Langkah dan kalori ditulis dari riwayat band supaya tidak terhitung dua kali.
    func writeLive(heart: Double) {
        let now = Date()
        guard connected, now.timeIntervalSince(lastHeartWrite) >= 10, allowed(.heartRate) else { return }
        lastHeartWrite = now
        let s = sample(.heartRate, Self.bpm, heart, now, now)
        Task {
            do { try await store.save(s) }
            catch { message = "Gagal menulis ke Apple Health: \(error.localizedDescription)" }
        }
    }

    /// Menulis satu berkas riwayat. Tanda pengenal tiap data membuat penulisan ulang tidak menggandakan catatan.
    func write(_ h: BandHistory, skipping done: Int) async throws {
        guard connected else { return }
        let version = Int(Date().timeIntervalSince1970)
        func tagged(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ v: Double, _ a: Date, _ b: Date) -> HKSample? {
            guard allowed(id), b <= Date() + 60 else { return nil }
            return HKQuantitySample(type: HKQuantityType(id), quantity: HKQuantity(unit: unit, doubleValue: v), start: a, end: b, device: Self.band,
                                    metadata: [HKMetadataKeySyncIdentifier: "bandnav.\(id.rawValue).\(Int(a.timeIntervalSince1970))", HKMetadataKeySyncVersion: version])
        }
        var out: [HKSample?] = []
        for m in h.minutes.dropFirst(done) {
            let end = m.date + 60
            if m.steps > 0 { out.append(tagged(.stepCount, .count(), Double(m.steps), m.date, end)) }
            if m.kcal > 0 { out.append(tagged(.activeEnergyBurned, .kilocalorie(), Double(m.kcal), m.date, end)) }
            if m.heart > 0 { out.append(tagged(.heartRate, Self.bpm, Double(m.heart), m.date, m.date)) }
            if m.oxygen > 0 { out.append(tagged(.oxygenSaturation, .percent(), Double(m.oxygen) / 100, m.date, m.date)) }
        }
        out += h.heart.map { tagged(.heartRate, Self.bpm, $0.value, $0.date, $0.date) }
        out += h.oxygen.map { tagged(.oxygenSaturation, .percent(), $0.value / 100, $0.date, $0.date) }
        if let r = h.resting { out.append(tagged(.restingHeartRate, Self.bpm, r.value, r.date, r.date)) }
        let samples = out.compactMap { $0 }
        if !samples.isEmpty { try await store.save(samples) }

        let type = HKCategoryType(.sleepAnalysis)
        guard store.authorizationStatus(for: type) == .sharingAuthorized else { return }
        for n in h.nights {
            func row(_ v: HKCategoryValueSleepAnalysis, _ a: Date, _ b: Date) -> HKCategorySample {
                HKCategorySample(type: type, value: v.rawValue, start: a, end: b, device: Self.band, metadata: nil)
            }
            let rows = [row(.inBed, n.start, n.end)] + n.stages.map { row([.asleepDeep, .asleepCore, .asleepREM, .awake][$0.level], $0.start, $0.end) }
            // Versi lama malam yang sama hanya dihapus setelah versi barunya tersimpan, dan hanya milik Novaband.
            let old = HKSampleQueryDescriptor(predicates: [.categorySample(type: type, predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForObjects(from: .default()), predicate(n.start, n.end)]))], sortDescriptors: [])
            let previous = try await old.result(for: store)
            try await store.save(rows)
            if !previous.isEmpty { try await store.delete(previous) }
        }
    }

    private func allowed(_ id: HKQuantityTypeIdentifier) -> Bool { store.authorizationStatus(for: HKQuantityType(id)) == .sharingAuthorized }
    private func sample(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ v: Double, _ a: Date, _ b: Date) -> HKQuantitySample {
        HKQuantitySample(type: HKQuantityType(id), quantity: HKQuantity(unit: unit, doubleValue: v), start: a, end: b, device: Self.band, metadata: nil)
    }
}
