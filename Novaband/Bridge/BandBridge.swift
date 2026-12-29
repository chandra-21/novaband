import Foundation
import Observation

/// Jembatan: band -> Bluetooth -> Novaband -> Apple Health.
@MainActor @Observable
final class BandBridge {
    enum State: Equatable { case off, searching, authenticating, live, failed(String) }

    private(set) var state = State.off
    private(set) var hasKey = KeyStore.load() != nil
    private(set) var steps: Double?
    private(set) var kcal: Double?
    private(set) var heart: Double?
    private(set) var battery: Int?
    private(set) var updated: Date?
    private(set) var stress: Double?
    /// Hasil pengambilan riwayat terakhir, untuk ditampilkan.
    private(set) var historyNote: String?
    private(set) var syncing = false
    /// Kemajuan pengiriman wajah jam, 0-1; nil bila tidak ada.
    private(set) var uploading: Double?
    /// Pesan dari aplikasi di band.
    @ObservationIgnored var onApp: ((ThirdPartyAppPacket) -> Void)?
    /// Riwayat ditunda selama peta mini berjalan supaya jalurnya tidak penuh.
    @ObservationIgnored var quiet = false
    @ObservationIgnored private var appList: [ThirdPartyAppIdentity] = []

    let health: HealthHub
    @ObservationIgnored private let cipher = CommonCryptoAESBlockCipher()
    @ObservationIgnored private var session: Task<Void, Never>?
    @ObservationIgnored private var keepAlive: Task<Void, Never>?
    private typealias Reply = CheckedContinuation<[ProtoField], Error>
    @ObservationIgnored private var send: ((BandCommand) async throws -> Void)?
    @ObservationIgnored private var sendFile: ((Data) async throws -> Void)?
    @ObservationIgnored private var waiting: [String: (token: UUID, reply: Reply)] = [:]
    @ObservationIgnored private var incoming: (id: BandHistory.ID, data: Data, last: Date, done: Bool)?
    #if os(iOS)
    @ObservationIgnored private var bluetooth: BandBluetooth?
    #endif

    init(health: HealthHub) { self.health = health }

    /// Data band bila sedang tersambung, sisanya dari Apple Health.
    var snapshot: HealthSnapshot {
        var s = health.stored
        if state == .live {
            s.steps = steps ?? s.steps; s.kcal = kcal ?? s.kcal; s.heart = heart ?? s.heart
        }
        s.battery = battery
        s.stress = stress
        return s
    }
    var hasData: Bool { health.connected || state == .live }

    // MARK: Kunci

    func setKey(_ key: AuthKey) -> Bool {
        stop()
        hasKey = KeyStore.save(key)
        UserDefaults.standard.removeObject(forKey: "bandID")
        return hasKey
    }
    func forgetKey() {
        stop(); KeyStore.delete(); hasKey = false
        UserDefaults.standard.removeObject(forKey: "bandID")
    }

    // MARK: Sambungan

    /// Dipanggil saat aplikasi dibuka: lanjutkan bila sebelumnya menyala.
    func resume() { if UserDefaults.standard.bool(forKey: "bridgeOn"), state == .off { start() } }

    func start() {
        guard hasKey else { return }
        UserDefaults.standard.set(true, forKey: "bridgeOn")
        #if os(iOS)
        bluetooth?.stop()
        let b = BandBluetooth()
        b.rememberedID = UserDefaults.standard.string(forKey: "bandID").flatMap(UUID.init)
        b.onStatus = { [weak self] s in
            switch s {
            case .searching: self?.state = .searching
            case .connected: self?.state = .authenticating
            case .failed(let why): self?.state = .failed(why)
            }
        }
        b.onLost = { [weak self] in self?.endSession() }
        b.onLink = { [weak self] id, link in self?.run(id, link) }
        bluetooth = b
        b.start()
        #else
        state = .failed("Hanya tersedia di iPhone")
        #endif
    }

    func stop() {
        UserDefaults.standard.set(false, forKey: "bridgeOn")
        disconnect()
        state = .off
    }

    private func disconnect() {
        #if os(iOS)
        let b = bluetooth
        bluetooth = nil
        b?.stop()
        #endif
        endSession()
    }

    private func endSession() {
        session?.cancel(); session = nil
        keepAlive?.cancel(); keepAlive = nil
        heart = nil
        send = nil; sendFile = nil; incoming = nil
        let open = waiting.values
        waiting = [:]
        for w in open { w.reply.resume(throwing: Trouble.offline) }
    }

    private func run(_ id: UUID, _ link: any BandLink) {
        guard let key = KeyStore.load() else { stop(); return }
        session?.cancel()
        session = Task { [weak self, cipher] in
            let transport = BandTransport(link: link)
            do {
                let keys = try await BandAuthenticator(cipher: cipher).authenticate(authKey: key, transport: transport).keys
                guard let self, !Task.isCancelled else { return }
                UserDefaults.standard.set(id.uuidString, forKey: "bandID")
                self.state = .live
                @Sendable func send(_ c: BandCommand) async throws {
                    try await transport.send(channel: 1, opcode: 2, body: SessionCrypto.cryptCTR(c.encode(), key: keys.encryptKey, cipher: cipher))
                }
                // Band menghentikan siaran sendiri setelah sekitar 30-60 detik, jadi diminta ulang.
                self.send = send
                // Berkas dikirim di saluran 2 tanpa enkripsi; isinya dijaga MD5 dan CRC-32.
                self.sendFile = { try await transport.send(channel: 2, opcode: 1, body: $0) }
                self.keepAlive = Task { [weak self] in
                    var round = 0
                    while !Task.isCancelled {
                        if round % 24 == 0 { try? await send(BandCommand(type: 2, subtype: 1)) } // baterai, tiap 10 menit
                        try? await send(BandCommand(type: 8, subtype: 45))
                        if round % 36 == 0 { Task { await self?.syncHistory() } } // riwayat, tiap 15 menit
                        round += 1
                        try? await Task.sleep(for: .seconds(25))
                    }
                }
                for try await m in await transport.incoming() {
                    guard let plain = m.opcode == 2 ? try? SessionCrypto.cryptCTR(m.body, key: keys.decryptKey, cipher: cipher) : m.body else { continue }
                    if m.channel == 5 { self.collect(plain) }
                    else if m.channel == 1, let command = try? BandCommand.decode(plain) { self.handle(command) }
                }
                self.retry("Sambungan terputus")
            } catch let e as BandAuthenticationError where Self.isKeyProblem(e) {
                guard let self, !Task.isCancelled else { return }
                // Mencoba lagi dengan kunci yang sama tidak ada gunanya.
                self.disconnect()
                self.state = .failed("Kunci ditolak band. Kunci berubah setiap kali band dipasangkan ulang.")
            } catch {
                self?.retry("Band tidak menyelesaikan sambungan. Tutup Mi Fitness lalu coba lagi")
            }
        }
    }

    private static func isKeyProblem(_ e: BandAuthenticationError) -> Bool {
        switch e { case .hmacMismatch, .rejected: true; default: false }
    }

    private func retry(_ why: String) {
        guard !Task.isCancelled else { return }
        #if os(iOS)
        bluetooth?.reconnect(reason: why)
        #endif
    }

    // MARK: Data masuk

    private func handle(_ c: BandCommand) {
        let fields = c.body.flatMap { try? ProtoReader(data: $0).allFields() } ?? []
        if c.type == 20, let p = try? ThirdPartyAppCodec.decode(c) {
            if case .appList(let list) = p { appList = list } else { onApp?(p) }
        }
        if let w = waiting.removeValue(forKey: "\(c.type).\(c.subtype)") { w.reply.resume(returning: fields) }
        switch (c.type, c.subtype) {
        case (8, 47):
            guard let s = fields.inside(39) else { return }
            if let v = s.firstVarint(field: 1) { steps = Double(v) }
            if let v = s.firstVarint(field: 2) { kcal = Double(v) }
            // 0 berarti sensor belum mendapat denyut.
            heart = s.firstVarint(field: 4).map(Double.init).flatMap { (30...240).contains($0) ? $0 : nil }
            updated = Date()
            if let heart { health.writeLive(heart: heart) }
        case (2, 1):
            if let v = fields.inside(2)?.inside(1)?.firstVarint(field: 1), v <= 100 { battery = Int(v) }
        default: break
        }
    }

    enum Trouble: LocalizedError {
        case offline, silent, refused, notShown, appRefused, appMissing
        var errorDescription: String? {
            switch self {
            case .offline: "Band tidak tersambung. Nyalakan jembatan di tab Kesehatan dulu."
            case .silent: "Band tidak menjawab. Dekatkan band lalu coba lagi."
            case .refused: "Band menolak wajah jam ini. Mungkin penyimpanannya penuh; hapus satu wajah jam di band lalu coba lagi."
            case .appRefused: "Band menolak aplikasi ini. Mungkin penyimpanannya penuh, atau versi band ini tidak menerima aplikasi tambahan."
            case .appMissing: "Aplikasi sudah terkirim, tetapi tidak muncul di band. Versi band ini mungkin tidak menerima aplikasi tambahan."
            case .notShown: "Berkas sudah terkirim, tetapi wajah jam tidak muncul di daftar band. Firmware ini mungkin tidak menerima wajah jam buatan sendiri."
            }
        }
    }

    /// Mengirim perintah lalu menunggu jawaban dengan jenis yang sama.
    private func ask(_ c: BandCommand, seconds: Double = 12) async throws -> [ProtoField] {
        guard let send else { throw Trouble.offline }
        let key = "\(c.type).\(c.subtype)", token = UUID()
        waiting.removeValue(forKey: key)?.reply.resume(throwing: Trouble.silent)
        return try await withCheckedThrowingContinuation { reply in
            waiting[key] = (token, reply)
            Task {
                do { try await send(c); try await Task.sleep(for: .seconds(seconds)) } catch {}
                if waiting[key]?.token == token { waiting.removeValue(forKey: key)?.reply.resume(throwing: Trouble.silent) }
            }
        }
    }

    // MARK: Riwayat: tidur, oksigen, langkah per menit

    /// Berkas di band sengaja tidak ditandai "sudah diambil", jadi Mi Fitness tetap bisa mengambilnya juga.
    func syncHistory() async {
        guard state == .live, health.connected, !syncing, uploading == nil, !quiet else { return }
        syncing = true
        defer { syncing = false }
        let store = UserDefaults.standard
        var done = store.dictionary(forKey: "historyDone") as? [String: Int] ?? [:]
        var minutes = 0, nights = 0, unknown = 0, failed = 0
        do {
            let today = proto { $0.putBytes(field: 5, value: proto { $0.putVarint(field: 1, value: 0) }) }
            var ids = Self.ids(try await ask(BandCommand(type: 8, subtype: 1, bodyField: 10, body: today)))
            if let past = try? await ask(BandCommand(type: 8, subtype: 2)) { ids += Self.ids(past) }
            var seen = Set<BandHistory.ID>()
            for id in ids where seen.insert(id).inserted {
                // Berkas masih bertambah selama harinya berjalan; dianggap tuntas hanya bila diambil setelah 36 jam.
                let old = id.date < Date() - 36 * 3600, final = id.key + "-tuntas"
                if done[final] != nil { continue }
                guard id.readable else { unknown += 1; continue }
                let before = done[id.key] ?? 0
                guard let file = try await fetch(id), let h = BandHistory(file: file) else { failed += 1; continue }
                // Mis. iPhone terkunci: berkas ini tidak ditandai selesai dan dicoba lagi nanti.
                do { try await health.write(h, skipping: max(before - 2, 0)) } catch { failed += 1; continue }
                done[id.key] = h.minutes.count
                if old { done[final] = 1 }
                minutes += max(h.minutes.count - before, 0); nights += h.nights.count
                if let v = h.stress { stress = v }
            }
            // Buang catatan yang lebih lama dari 60 hari; tanggalnya ada di 4 bita pertama kunci.
            let limit = Date().timeIntervalSince1970 - 60 * 86400
            done = done.filter { k, _ in (UInt32(k.prefix(8), radix: 16).map { TimeInterval($0.byteSwapped) } ?? 0) > limit }
            var note = "Riwayat diambil \(Fmt.clock(Date())): \(minutes) menit aktivitas, \(nights) data tidur"
            if failed > 0 { note += ", \(failed) berkas belum tersimpan" }
            if unknown > 0 { note += ", \(unknown) jenis lain dilewati" }
            historyNote = note
        } catch { historyNote = "Riwayat belum lengkap: \(error.localizedDescription)" }
        store.set(done, forKey: "historyDone")
        await health.refresh()
    }

    private static func ids(_ f: [ProtoField]) -> [BandHistory.ID] {
        let d = f.firstBytes(field: 2) ?? Data()
        return stride(from: 0, to: d.count - 6, by: 7).compactMap { BandHistory.ID(Data(d.dropFirst($0))) }
    }

    /// Satu berkas datang dalam potongan [jumlah][nomor][isi] di saluran 5.
    private func fetch(_ id: BandHistory.ID) async throws -> Data? {
        guard let send else { throw Trouble.offline }
        incoming = (id, Data(), Date(), false)
        defer { incoming = nil }
        try await send(BandCommand(type: 8, subtype: 3, bodyField: 10, body: proto { $0.putBytes(field: 2, value: id.raw) }))
        while let f = incoming {
            if f.done { return f.data.prefix(7) == id.raw ? f.data : nil }
            if Date().timeIntervalSince(f.last) > 10 { return nil }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw Trouble.offline
    }

    private func collect(_ d: Data) {
        guard incoming != nil, d.count >= 4 else { return }
        let b = [UInt8](d.prefix(4)), total = Int(b[0]) | Int(b[1]) << 8, n = Int(b[2]) | Int(b[3]) << 8
        if n == 1 { incoming?.data = Data() } else if incoming?.data.isEmpty == true { return } // sisa berkas sebelumnya
        incoming?.data.append(d.dropFirst(4))
        incoming?.last = Date()
        if n >= total { incoming?.done = true }
    }

    // MARK: Aplikasi di band

    func command(_ c: BandCommand) async throws {
        guard let send else { throw Trouble.offline }
        try await send(c)
    }
    func apps() async throws -> [ThirdPartyAppIdentity] {
        appList = []
        _ = try await ask(ThirdPartyAppCodec.listRequest())
        return appList
    }

    func installApp(_ file: Data, id: String, version: Int) async throws {
        guard state == .live else { throw Trouble.offline }
        guard uploading == nil else { return }
        uploading = 0
        defer { uploading = nil }
        while syncing { try await Task.sleep(for: .milliseconds(200)) }
        let start = proto { $0.putBytes(field: 2, value: proto { $0.putString(field: 1, value: id); $0.putVarint(field: 2, value: UInt64(version)); $0.putVarint(field: 3, value: UInt64(file.count)) }) }
        let reply = try await ask(BandCommand(type: 20, subtype: 1, bodyField: 22, body: start), seconds: 15)
        guard (reply.inside(3)?.firstVarint(field: 1) ?? 0) == 0 else { throw Trouble.appRefused }
        try await upload(file, type: 64, refused: .appRefused)
        // Pemasangan berjalan di band; daftar aplikasinya yang jadi bukti.
        for _ in 0..<8 {
            try await Task.sleep(for: .seconds(2))
            if let list = try? await apps(), list.contains(where: { $0.packageName == id }) { return }
        }
        throw Trouble.appMissing
    }

    /// Unggahan berkas umum, dipakai wajah jam (16) dan aplikasi (64).
    private func upload(_ file: Data, type: UInt8, refused: Trouble) async throws {
        guard let sendFile else { throw Trouble.offline }
        let request = proto { $0.putBytes(field: 1, value: proto {
            $0.putVarint(field: 1, value: UInt64(type)); $0.putBytes(field: 2, value: FaceCompiler.md5(file)); $0.putVarint(field: 3, value: UInt64(file.count))
        }) }
        guard let ack = try await ask(BandCommand(type: 22, subtype: 0, bodyField: 24, body: request)).inside(2), (ack.firstVarint(field: 2) ?? 0) == 0 else { throw refused }
        let from = Int(ack.firstVarint(field: 4) ?? 0), size = max(Int(ack.firstVarint(field: 5) ?? 2048), 64) - 4
        guard from <= file.count else { throw refused }
        let load = FaceCompiler.envelope(file, type: type, from: from), parts = (load.count + size - 1) / size
        guard parts <= 0xFFFF else { throw refused }
        for i in 0..<parts {
            var d = Data()
            d.le16(parts); d.le16(i + 1); d.append(load.dropFirst(i * size).prefix(size))
            try await sendFile(d)
            uploading = Double(i + 1) / Double(parts)
        }
    }

    // MARK: Wajah jam

    func install(_ file: Data, id: String, replacing old: String?) async throws {
        guard state == .live else { throw Trouble.offline }
        guard uploading == nil else { return }
        uploading = 0
        defer { uploading = nil }
        while syncing { try await Task.sleep(for: .milliseconds(200)) }

        func face(_ subtype: UInt32, _ body: Data) -> BandCommand { BandCommand(type: 4, subtype: subtype, bodyField: 6, body: body) }
        let start = proto { $0.putBytes(field: 6, value: proto { $0.putString(field: 1, value: id); $0.putVarint(field: 2, value: UInt64(file.count)) }) }
        guard (try await ask(face(4, start)).firstVarint(field: 5) ?? 0) == 0 else { throw Trouble.refused }

        try await upload(file, type: 16, refused: .refused)

        try await Task.sleep(for: .seconds(2)) // beri waktu band memeriksa berkas
        let pick = proto { $0.putString(field: 2, value: id) }
        _ = try? await ask(face(1, pick))
        // Berhasil hanya bila band sendiri mencantumkan wajah jam ini.
        let list = try await ask(BandCommand(type: 4, subtype: 0)).inside(1) ?? []
        let there = list.contains { f in
            guard case .bytes(1, let d) = f, let x = try? ProtoReader(data: d).allFields() else { return false }
            return x.firstBytes(field: 1) == Data(id.utf8)
        }
        guard there else { throw Trouble.notShown }
        if let old, old != id { _ = try? await ask(face(2, proto { $0.putString(field: 2, value: old) }), seconds: 5) }
    }
}

private func proto(_ build: (inout ProtoWriter) -> Void) -> Data { var w = ProtoWriter(); build(&w); return w.data }
private extension Array where Element == ProtoField {
    func inside(_ n: Int) -> [ProtoField]? { firstBytes(field: n).flatMap { try? ProtoReader(data: $0).allFields() } }
}
