import SwiftUI

struct HealthView: View {
    @Bindable var bridge: BandBridge
    @Bindable var health: HealthHub
    @State private var hex = ""
    @State private var picking = false
    @State private var found: [MiFitnessKeyLoader.Device] = []
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    connection
                    metrics
                    if !health.connected {
                        Button { Task { await health.connect() } } label: {
                            Label("Hubungkan Apple Health", systemImage: "heart.fill").frame(maxWidth: .infinity)
                        }.buttonStyle(.borderedProminent).tint(.pink).controlSize(.large)
                    }
                    keyCard
                }.padding()
            }
            .navigationTitle("Kesehatan")
            .refreshable { await health.refresh() }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { r in
            do {
                let list = try MiFitnessKeyLoader.load(from: r.get())
                if list.count == 1 { use(list[0].key) } else { found = list }
            } catch { problem = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription }
        }
        .confirmationDialog("Pilih jam", isPresented: .init(get: { !found.isEmpty }, set: { if !$0 { found = [] } }), titleVisibility: .visible) {
            ForEach(found.indices, id: \.self) { i in Button("\(found[i].name) (…\(found[i].keySuffix))") { use(found[i].key) } }
        }
        .alert("Kesehatan", isPresented: .init(get: { problem != nil || health.message != nil }, set: { if !$0 { problem = nil; health.message = nil } })) {
            Button("OK") {}
        } message: { Text(problem ?? health.message ?? "") }
    }

    private var status: (String, String, Color) {
        switch bridge.state {
        case .off: (bridge.hasKey ? "Jembatan mati" : "Belum ada jam", "applewatch.slash", .secondary)
        case .searching: ("Mencari band…", "antenna.radiowaves.left.and.right", .orange)
        case .authenticating: ("Membuka sambungan…", "lock.open", .orange)
        case .live: ("Tersambung langsung", "applewatch.radiowaves.left.and.right", .green)
        case .failed(let why): (why, "exclamationmark.triangle.fill", .red)
        }
    }

    private var connection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: status.1).font(.title2).foregroundStyle(status.2)
                VStack(alignment: .leading) {
                    Text("Xiaomi Smart Band 10").font(.headline)
                    Text(status.0).font(.subheadline).foregroundStyle(status.2)
                }
                Spacer()
                if let b = bridge.battery { Label("\(b)%", systemImage: "battery.75percent").font(.subheadline) }
                Toggle("Jembatan", isOn: .init(get: { bridge.state != .off }, set: { on in
                    if !on { bridge.stop(); return }
                    bridge.start()
                    Task { await health.connect() }
                })).labelsHidden().disabled(!bridge.hasKey)
            }
            HStack {
                ForEach(["Band", "Novaband", "Apple Health"], id: \.self) { n in
                    Text(n).font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 5)
                        .background((bridge.state == .live && (n != "Apple Health" || health.connected) ? Color.green : .gray).opacity(0.2), in: .capsule)
                    if n != "Apple Health" { Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary) }
                }
            }
            if bridge.state == .live {
                Text("Selama tersambung, sensor band terus menyala sehingga baterainya lebih cepat habis.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial, in: .rect(cornerRadius: 18))
    }

    private var metrics: some View {
        let s = bridge.snapshot, c = FaceColors.vivid
        return VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Label("Detak jantung", systemImage: "heart.fill").foregroundStyle(c.heart)
                    Spacer()
                    Text(Fmt.number(s.heart)).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                    Text("bpm").foregroundStyle(.secondary)
                }
                HeartCurve(beats: s.beats, color: c.heart).frame(height: 90)
            }.padding().background(.regularMaterial, in: .rect(cornerRadius: 18))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                tile("Langkah", "figure.walk", Fmt.number(s.steps), "", c.steps)
                tile("Kalori aktif", "flame.fill", Fmt.number(s.kcal), "kkal", c.energy)
                tile("Tidur", "moon.fill", Fmt.sleep(s.sleepHours), "", c.sleep)
                tile("Oksigen darah", "drop.fill", Fmt.number(s.oxygen), "%", c.oxygen)
                tile("Jantung istirahat", "heart.circle.fill", Fmt.number(s.resting), "bpm", c.heart)
                tile("Stres", "brain.head.profile", Fmt.number(s.stress), "", c.oxygen)
            }
            if bridge.state == .live {
                Button { Task { await bridge.syncHistory() } } label: {
                    Label(bridge.syncing ? "Mengambil riwayat…" : "Ambil riwayat dari band", systemImage: "arrow.triangle.2.circlepath").frame(maxWidth: .infinity)
                }.buttonStyle(.bordered).controlSize(.large).disabled(bridge.syncing || !health.connected)
            }
            Text(bridge.historyNote ?? "Tidur, oksigen darah, dan aktivitas per menit diambil dari band saat tersambung, lalu setiap 15 menit.")
                .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func tile(_ name: String, _ icon: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(name, systemImage: icon).font(.subheadline).foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                Text(unit).foregroundStyle(.secondary)
            }
        }.padding().frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial, in: .rect(cornerRadius: 18))
    }

    private var keyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Kunci band").font(.headline)
            if bridge.hasKey {
                Label("Kunci tersimpan aman di iPhone ini", systemImage: "key.fill").foregroundStyle(.green)
                Button("Hapus kunci", role: .destructive) { bridge.forgetKey() }
            } else {
                Text("Pasangkan band dengan Mi Fitness dulu. Lalu pilih folder Mi Fitness di Di iPhone Saya, dan Novaband mengambil kuncinya sendiri. Setelah itu tutup Mi Fitness, tetapi jangan lepas pasangannya.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button { picking = true } label: { Label("Pilih folder Mi Fitness", systemImage: "folder").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                HStack {
                    SecureField("Atau tempel kunci (32 karakter)", text: $hex).textFieldStyle(.roundedBorder).autocorrectionDisabled()
                    Button("Simpan") {
                        if let k = try? AuthKey(hex: hex) { use(k) } else { problem = "Kunci harus 32 karakter, hanya angka 0-9 dan huruf a-f." }
                    }.disabled(hex.isEmpty)
                }
            }
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial, in: .rect(cornerRadius: 18))
    }

    private func use(_ key: AuthKey) {
        hex = ""
        if !bridge.setKey(key) { problem = "Kunci tidak bisa disimpan di Keychain." }
    }
}
