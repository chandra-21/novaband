import CoreLocation
import Foundation
import Observation

/// Peta mini di band: membuka aplikasi Novaband di band, mengirim petak peta, lalu posisi tiap detik.
@MainActor @Observable
final class BandMap {
    enum State: Equatable { case off, opening, live, waiting, missing }
    private(set) var state = State.off
    private(set) var message: String?
    private(set) var installing = false

    static let package = "id.bandnav.band"
    private static let version = 1
    private static let file = Bundle.main.url(forResource: "bandnav", withExtension: "rpk")
    private static let versionKey = "bandAppVersion"

    /// Versi yang terakhir dipasang lewat iPhone ini.
    private(set) var installed = UserDefaults.standard.integer(forKey: versionKey)
    var needsInstall: Bool { installed < Self.version }

    @ObservationIgnored private let bridge: BandBridge
    @ObservationIgnored private let tiles = MapTiles()
    @ObservationIgnored private var track: RouteTrack?
    @ObservationIgnored private var navigating = false
    @ObservationIgnored private var identity: ThirdPartyAppIdentity?
    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private var lastOpen = Date.distantPast
    @ObservationIgnored private var opened = false
    @ObservationIgnored private var epoch = 0
    /// Petak yang ada di band; true = lengkap dengan peta, false = baru garis rute.
    @ObservationIgnored private var resident: [TileKey: Bool] = [:]
    @ObservationIgnored private var spot: (center: CGPoint, ahead: [CGPoint])?
    @ObservationIgnored private var nextView: [String: Any]?
    @ObservationIgnored private var buzz = 0
    @ObservationIgnored private var replies: [[String: Any]] = []
    /// Terakhir kali band menjawab, dan posisi pertama yang belum dijawab sejak itu.
    @ObservationIgnored private var unanswered: Date?

    init(bridge: BandBridge) {
        self.bridge = bridge
        bridge.onApp = { [weak self] in self?.receive($0) }
    }

    // MARK: Pemasangan

    func install() async {
        guard !installing else { return }
        installing = true
        defer { installing = false }
        do {
            guard let url = Self.file, let data = try? Data(contentsOf: url) else { message = "Berkas aplikasi band tidak ditemukan."; return }
            try await bridge.installApp(data, id: Self.package, version: Self.version)
            installed = Self.version
            UserDefaults.standard.set(installed, forKey: Self.versionKey)
            message = "Aplikasi Novaband sudah terpasang di band."
            if state == .missing { state = .waiting; opened = false }
        } catch { message = error.localizedDescription }
    }
    func clearMessage() { message = nil }

    // MARK: Dipanggil navigasi

    func setRoute(_ t: RouteTrack, _ coords: [CLLocationCoordinate2D]) {
        guard Settings.bandMap, bridge.state == .live else { track = t; pendingCoords = coords; return }
        track = t; pendingCoords = nil; coordsInUse = coords
        // Garis rute ada di dalam petak, jadi rute baru berarti petak baru.
        let redo = state == .live
        if redo { state = .opening }
        Task { await tiles.setRoute(coords); if redo { await restart() } }
    }
    @ObservationIgnored private var pendingCoords: [CLLocationCoordinate2D]?
    @ObservationIgnored private var coordsInUse: [CLLocationCoordinate2D]?

    func begin() {
        guard Settings.bandMap else { return }
        navigating = true; opened = false
        if let t = track, let c = pendingCoords { setRoute(t, c) }
        open()
    }

    func update(_ f: BandFrame, _ p: CLLocationCoordinate2D, _ heading: Double, along: Double) {
        guard navigating, let track else { return }
        // Setelah Bluetooth putus, petanya dibuka lagi begitu band tersambung.
        if bridge.state != .live { opened = false; if state == .live { lost() } }
        if !opened { open() }
        let here = MapGrid.pixel(p)
        spot = (here, stride(from: 100.0, through: 900, by: 100).map { MapGrid.pixel(track.point(at: min(along + $0, track.length))) })
        let order: [Maneuver] = [.straight, .slightLeft, .left, .slightRight, .right, .uTurn, .roundabout, .arrive]
        nextView = ["t": "v", "x": Int(here.x), "y": Int(here.y), "h": ((Int((heading / 22.5).rounded()) % 16) + 16) % 16,
                    "m": order.firstIndex(of: f.maneuver) ?? 0, "d": f.maneuver == .arrive && f.stage == .now ? "Tiba" : Fmt.text(f.distance),
                    "s": String(Fmt.street(f.street).prefix(34)), "e": "\(Fmt.clock(f.eta)) · \(Fmt.text(f.remaining))"]
    }

    /// Getar di band. Mengembalikan false bila petanya tidak tampil, supaya notifikasi biasa yang dipakai.
    func alert(strong: Bool) -> Bool {
        guard state == .live, bridge.state == .live, !silent else { return false }
        buzz = strong ? 2 : 1
        return true
    }

    func end() {
        guard navigating || state != .off else { return }
        navigating = false
        epoch += 1
        worker?.cancel(); worker = nil
        if state == .live { Task { await post(["t": "e"]) } }
        state = .off; bridge.quiet = false
        resident = [:]; spot = nil; nextView = nil; unanswered = nil
        // Rute yang sama bisa dimulai lagi.
        pendingCoords = pendingCoords ?? coordsInUse
        Task { await tiles.stop() }
    }

    // MARK: Sambungan dengan aplikasi di band

    private func open() {
        guard navigating, bridge.state == .live, Date().timeIntervalSince(lastOpen) > 15 else { return }
        if let t = track, let c = pendingCoords { setRoute(t, c) }
        lastOpen = Date()
        state = .opening
        Task {
            do {
                let apps = try await bridge.apps()
                guard let app = apps.first(where: { $0.packageName == Self.package }) else { state = .missing; opened = true; return }
                identity = app
                try await bridge.command(ThirdPartyAppCodec.launch(identity: app))
                opened = true
                // Bila band tidak membuka sendiri, pengguna bisa membukanya dari daftar aplikasi band.
                try? await Task.sleep(for: .seconds(5))
                // Aplikasi yang sudah terbuka tidak menyapa lagi, jadi iPhone yang menyapa.
                if navigating, state == .opening, worker == nil {
                    try? await bridge.command(ThirdPartyAppCodec.status(identity: app, connected: true))
                    await restart()
                }
            } catch { state = .waiting }
        }
    }

    private func receive(_ p: ThirdPartyAppPacket) {
        switch p {
        case .statusRequest(let id) where id.packageName == Self.package:
            identity = id
            Task {
                try? await bridge.command(ThirdPartyAppCodec.status(identity: id, connected: true))
                if navigating { await restart() }
            }
        case .wearMessage(let id, let content) where id.packageName == Self.package:
            if let m = try? JSONSerialization.jsonObject(with: content) as? [String: Any] { unanswered = nil; replies.append(m); if replies.count > 40 { replies.removeFirst() } }
        default: break
        }
    }

    private var silent: Bool { unanswered.map { Date().timeIntervalSince($0) > 5 } ?? false }
    private func lost() { epoch += 1; worker?.cancel(); worker = nil; state = .waiting; bridge.quiet = false; unanswered = nil }

    private func restart() async {
        epoch += 1
        let turn = epoch
        worker?.cancel()
        await worker?.value
        // Permintaan yang lebih baru menggantikan yang ini.
        guard navigating, turn == epoch else { return }
        resident = [:]; replies = []; unanswered = nil
        bridge.quiet = true
        let mine = epoch
        worker = Task { [weak self] in await self?.run(mine) }
    }

    private func run(_ mine: Int) async {
        var ok = false
        for _ in 0..<3 where !ok && !Task.isCancelled {
            await post(["t": "r", "e": mine])
            ok = await wait(3) { $0["r"] as? Int == mine } != nil
        }
        guard !Task.isCancelled, mine == epoch else { return }
        guard ok else { lost(); return }
        state = .live
        var misses = 0
        while !Task.isCancelled, mine == epoch {
            if silent { lost(); return }
            await flushView()
            guard let k = await nextTile() else { try? await Task.sleep(for: .milliseconds(120)); continue }
            let full = await tiles.has(k.block)
            guard let data = await tiles.png(k) else { resident[k] = full; continue }
            if await send(k, data) { resident[k] = full; misses = 0 } else { misses += 1 }
            // Aplikasi di band tertutup atau sinyal putus. Tersambung lagi begitu aplikasinya dibuka.
            if misses >= 3, !Task.isCancelled, mine == epoch { lost(); return }
        }
    }

    private func flushView() async {
        guard var v = nextView else { return }
        nextView = nil
        if buzz > 0 { v["b"] = buzz; buzz = 0 }
        if unanswered == nil { unanswered = Date() }
        await post(v)
    }

    /// Petak yang dibutuhkan, dari yang paling mendesak: layar sekarang, lalu jalur di depan.
    private func nextTile() async -> TileKey? {
        guard let spot else { return nil }
        var want: [TileKey] = [], seen = Set<TileKey>()
        for (i, p) in ([spot.center] + spot.ahead).enumerated() {
            // Jendela peta di band 212 x 310; layar sekarang diberi sedikit kelebihan.
            let mx = i == 0 ? 112.0 : 106, my = i == 0 ? 165.0 : 155, n = Double(MapGrid.cell)
            var part: [TileKey] = []
            for r in Int((p.y - my) / n)...Int((p.y + my) / n) { for c in Int((p.x - mx) / n)...Int((p.x + mx) / n) {
                let k = TileKey(c: c, r: r); if seen.insert(k).inserted { part.append(k) }
            } }
            want += part.sorted { far($0, p) < far($1, p) }
            if want.count >= 22 { break }
        }
        want = Array(want.prefix(22))
        var target = want.first { resident[$0] == nil }
        if target == nil { for k in want where resident[k] == false { if await tiles.has(k.block) { target = k; break } } }
        guard let target else { return nil }
        // Band menyimpan paling banyak 24 petak; yang terjauh dan tidak dibutuhkan dibuang dulu.
        if resident[target] == nil, resident.count >= 23 {
            let keep = Set(want), old = resident.keys.filter { !keep.contains($0) }.sorted { far($0, spot.center) > far($1, spot.center) }.prefix(4)
            old.forEach { resident[$0] = nil }
            if !old.isEmpty { await post(["t": "x", "k": old.map(\.text)]) }
        }
        return target
    }
    private func far(_ k: TileKey, _ p: CGPoint) -> Double { hypot(k.center.x - p.x, k.center.y - p.y) }

    private func send(_ k: TileKey, _ d: Data) async -> Bool {
        let size = 540, n = (d.count + size - 1) / size
        replies.removeAll { $0["k"] != nil }
        for i in 0..<n {
            guard !Task.isCancelled else { return false }
            await post(["t": "c", "k": k.text, "i": i, "n": n, "d": Data(d.dropFirst(i * size).prefix(size)).base64EncodedString()])
            guard (i + 1) % 4 == 0, i + 1 < n else { continue }
            guard await wait(4, { $0["k"] as? String == k.text && $0["i"] as? Int == i + 1 }) != nil else { return false }
            await flushView() // posisi terbaru tidak perlu menunggu petak selesai
        }
        return await wait(5) { $0["k"] as? String == k.text && $0["ok"] != nil }?["ok"] as? Int == 1
    }

    private func wait(_ seconds: Double, _ match: ([String: Any]) -> Bool) async -> [String: Any]? {
        let end = Date() + seconds
        while Date() < end, !Task.isCancelled {
            if let i = replies.firstIndex(where: match) { return replies.remove(at: i) }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return nil
    }

    private func post(_ m: [String: Any]) async {
        guard let identity, let d = try? JSONSerialization.data(withJSONObject: m, options: .withoutEscapingSlashes) else { return }
        try? await bridge.command(ThirdPartyAppCodec.phoneMessage(identity: identity, content: d))
    }
}
