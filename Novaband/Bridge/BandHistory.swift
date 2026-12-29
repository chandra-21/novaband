import Foundation

/// Berkas riwayat yang disimpan band: menit demi menit, tidur, pengukuran manual, dan ringkasan harian.
/// Tata letaknya mengikuti catatan protokol komunitas (Gadgetbridge dan lainnya); penguraiannya ditulis sendiri.
struct BandHistory {
    struct Minute { let date: Date; var steps = 0, kcal = 0, heart = 0, oxygen = 0 }
    struct Reading { let date: Date; let value: Double }
    struct Night { let start: Date, end: Date; let stages: [HealthSnapshot.Sleep] }

    var minutes: [Minute] = []
    var heart: [Reading] = []
    var oxygen: [Reading] = []
    var resting: Reading?
    var stress: Double?
    var nights: [Night] = []

    /// Tanda pengenal 7 bita di awal setiap berkas.
    struct ID: Hashable {
        let raw: Data
        init?(_ d: Data) { guard d.count >= 7 else { return nil }; raw = Data(d.prefix(7)) }
        var date: Date { Date(timeIntervalSince1970: TimeInterval((0..<4).reduce(UInt32(0)) { $0 | UInt32(raw[$1]) << UInt32($1 * 8) })) }
        var version: Int { Int(raw[5]) }
        /// Bit 7: olahraga. Bit 2-6: jenis. Bit 0-1: rincian (0) atau ringkasan (1).
        var sport: Bool { raw[6] & 0x80 != 0 }
        var kind: Int { Int(raw[6] & 0x7F) >> 2 }
        var detail: Int { Int(raw[6] & 3) }
        var key: String { raw.map { String(format: "%02x", $0) }.joined() }
        /// Jenis yang bisa dibaca Novaband.
        var readable: Bool { !sport && ((kind == 0 && detail < 2) || kind == 6 || kind == 8) }
    }

    /// nil bila berkas rusak atau susunannya tidak dikenal.
    init?(file: Data) {
        guard let id = ID(file), file.count > 12 else { return nil }
        let end = file.count - 4
        var tail = Reader(Data(file.suffix(4)))
        guard tail.u32() == FaceCompiler.crc32(Data(file.prefix(end))) else { return nil }
        var r = Reader(Data(file.prefix(end)))
        r.skip(7)
        guard r.u8() == 0 else { return nil }
        switch (id.kind, id.detail) {
        case (0, 0): guard readMinutes(&r, id) else { return nil }
        case (0, 1): guard readSummary(&r, id) else { return nil }
        case (6, _): guard readManual(&r, id) else { return nil }
        case (8, _): guard readSleep(&r, id) else { return nil }
        default: return nil
        }
    }

    // MARK: Per menit

    private mutating func readMinutes(_ r: inout Reader, _ id: ID) -> Bool {
        guard (1...4).contains(id.version) else { return false }
        let head = r.bytes([4, 4, 5, 6][id.version - 1])
        // Setiap setengah bita di kepala: 8 = kelompok ada, 4/2/1 = isi pertama/kedua/ketiga berlaku.
        let flags = head.flatMap { [Int($0 >> 4), Int($0 & 15)] }
        var time = id.date
        while r.left > 0, minutes.count < 2000 {
            let before = r.left
            var m = Minute(date: time), g = 0, extra = false
            func has(_ i: Int) -> Int { i < flags.count && flags[i] & 8 != 0 ? flags[i] : 0 }
            func group(_ size: Int) -> (flags: Int, value: Int) {
                let f = has(g); g += 1
                return f == 0 ? (0, 0) : (f, size == 1 ? Int(r.u8()) : Int(r.u16()))
            }
            let a = group(2)
            if a.flags & 2 != 0 { extra = a.value >> 14 & 1 == 1 }
            if a.flags & 1 != 0 { m.steps = a.value & 0x3FFF }
            let b = group(1); if b.flags & 2 != 0 { m.kcal = b.value & 0x3F }
            _ = group(1); _ = group(2)
            let h = group(1); if h.flags & 4 != 0, (30...240).contains(h.value) { m.heart = h.value }
            _ = group(1); _ = group(2)
            if id.version >= 3 {
                let o = group(1); if o.flags & 4 != 0, (60...100).contains(o.value) { m.oxygen = o.value }
                let s = group(1); if s.flags & 4 != 0, (1...100).contains(s.value) { stress = Double(s.value) }
            }
            if extra { r.skip(1) }
            if id.version >= 4 { _ = group(2); _ = group(2) }
            // Lebih dari 1000 langkah per menit mustahil: susunannya salah baca, jadi buang semuanya.
            guard m.steps <= 1000, !r.broken else { minutes = []; return false }
            minutes.append(m)
            time += 60
            if r.left == before { break }
        }
        return true
    }

    // MARK: Ringkasan harian

    private mutating func readSummary(_ r: inout Reader, _ id: ID) -> Bool {
        guard id.version == 3 || id.version == 5 else { return false }
        r.skip(id.version == 3 ? 3 : 4)
        r.skip(4 + 3)
        let rest = Double(r.u8())
        if (30...150).contains(rest) { resting = Reading(date: id.date, value: rest) }
        return !r.broken
    }

    // MARK: Pengukuran manual

    private mutating func readManual(_ r: inout Reader, _ id: ID) -> Bool {
        guard id.version == 2 else { return false }
        while r.left >= 6 {
            let t = Date(timeIntervalSince1970: TimeInterval(r.u32()))
            switch r.u8() {
            case 0x11: let v = Double(r.u8()); if (30...240).contains(v) { heart.append(.init(date: t, value: v)) }
            case 0x12: let v = Double(r.u8()); if (60...100).contains(v) { oxygen.append(.init(date: t, value: v)) }
            case 0x13: let v = Double(r.u8()); if (1...100).contains(v) { stress = v }
            case 0x44: r.skip(4)
            default: return true // panjang isi berikutnya tidak diketahui
            }
        }
        return true
    }

    // MARK: Tidur

    private mutating func readSleep(_ r: inout Reader, _ id: ID) -> Bool {
        let v = id.version
        guard (1...5).contains(v) else { return false }
        let head = r.bytes(v == 5 ? 2 : 1)
        func on(_ i: Int) -> Bool { i / 8 < head.count && head[i / 8] & (0x80 >> (i % 8)) != 0 }
        r.skip(1)
        let bed = Int(r.u32()), wake = Int(r.u32())
        var i = 3
        if v >= 4 { if on(i) { r.skip(1) }; i += 1 }
        if v >= 5 { r.skip(9 + 8); i += 4 }
        guard bed > 1_500_000_000, wake > bed, wake - bed < 86400, !r.broken else { return false }

        func series(_ ok: ClosedRange<Int>) -> [Reading] {
            let unit = Int(r.u16()), n = Int(r.u16())
            guard n > 0 else { return [] }
            var first = v >= 2 ? Int(r.u32()) : bed
            if first < 1_500_000_000 { first = bed }
            return (0..<n).compactMap { k in
                let x = Int(r.u8())
                return ok.contains(x) ? Reading(date: Date(timeIntervalSince1970: TimeInterval(first + unit * k)), value: Double(x)) : nil
            }
        }
        if on(i) { heart += series(30...240) }
        i += 1
        if on(i) { oxygen += series(60...100) }
        i += 1
        if v >= 3, on(i) { r.skip(2); let n = Int(r.u16()); if n > 0 { r.skip(4 + n * 4) } }
        guard !r.broken else { heart = []; oxygen = []; return false }

        // Paket tahap tidur. Band menilai ulang malam yang sama beberapa kali; yang terakhir yang berlaku.
        let a = Date(timeIntervalSince1970: TimeInterval(bed)), b = Date(timeIntervalSince1970: TimeInterval(wake))
        var scored: [Int: [HealthSnapshot.Sleep]] = [:]
        while r.find([0xFB, 0xFA, 0xFC, 0xFF]), r.left >= 13 {
            r.skip(1)
            let t = Int(r.u32()); r.skip(4 + 1)
            let type = r.u8(), size = Int(r.u8()) << 8 | Int(r.u8())
            if [2, 3, 9, 12, 13, 14, 15, 18].contains(type) { continue } // hanya penanda, tanpa isi
            guard size <= r.left else { break }
            let body = r.bytes(size)
            guard type == 17 else { continue }
            var at = Date(timeIntervalSince1970: TimeInterval(t)), list: [HealthSnapshot.Sleep] = []
            for k in stride(from: 0, to: body.count - 1, by: 2) {
                let w = Int(body[k]) << 8 | Int(body[k + 1]), end = at + TimeInterval((w & 0xFFF) * 60)
                // Kode band: 0 terjaga, 1 ringan, 2 nyenyak, 3 REM.
                if end > at, w >> 12 < 4 { list.append(.init(level: [3, 1, 0, 2][w >> 12], start: at, end: end)) }
                at = end
            }
            if !list.isEmpty { scored[t] = list }
        }
        var until = Date.distantPast
        let stages = scored.values.flatMap { $0 }.sorted { $0.start < $1.start }.compactMap { s -> HealthSnapshot.Sleep? in
            guard s.start > a - 6 * 3600, s.end < b + 6 * 3600, s.end > until else { return nil }
            defer { until = s.end }
            return .init(level: s.level, start: max(s.start, until), end: s.end)
        }
        // Malam yang belum selesai dinilai dilewati; berkasnya diminta lagi pada pengambilan berikutnya.
        if let x = stages.first, let y = stages.last { nights = [Night(start: min(a, x.start), end: max(b, y.end), stages: stages)] }
        return true
    }
}

/// Pembaca bita urutan kecil dulu; melewati batas menandai data rusak, bukan membuat aplikasi berhenti.
private struct Reader {
    private let d: Data
    private var p = 0
    private(set) var broken = false
    init(_ d: Data) { self.d = d }
    var left: Int { d.count - p }

    mutating func skip(_ n: Int) { if n > left { broken = true; p = d.count } else { p += n } }
    mutating func u8() -> UInt8 {
        guard p < d.count else { broken = true; return 0 }
        defer { p += 1 }
        return d[p]
    }
    mutating func u16() -> UInt16 { let a = u8(), b = u8(); return UInt16(a) | UInt16(b) << 8 }
    mutating func u32() -> UInt32 { let a = u16(), b = u16(); return UInt32(a) | UInt32(b) << 16 }
    mutating func bytes(_ n: Int) -> [UInt8] {
        guard n <= left else { broken = true; p = d.count; return [] }
        defer { p += n }
        return [UInt8](d[p..<(p + n)])
    }
    mutating func find(_ mark: [UInt8]) -> Bool {
        while left >= mark.count {
            if d[p..<(p + mark.count)].elementsEqual(mark) { p += mark.count; return true }
            p += 1
        }
        return false
    }
}
