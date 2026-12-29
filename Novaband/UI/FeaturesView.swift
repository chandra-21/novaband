import SwiftUI

struct FeaturesView: View {
    let model: NavModel
    let places: PlaceStore
    let bridge: BandBridge
    let bandMap: BandMap
    @AppStorage("bandStyle") private var style = BandStyle.combined
    @AppStorage(Settings.notifyKey) private var notify = true
    @AppStorage(Settings.voiceKey) private var voice = true
    @AppStorage(Settings.prepareKey) private var prepare = 200
    @AppStorage(Settings.speedLimitKey) private var speedLimit = 0
    @AppStorage(Settings.bandMapKey) private var mapOn = true
    @AppStorage(Settings.keepAwakeKey) private var keepAwake = true
    @State private var testSent = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Gaya layar navigasi", selection: $style) { ForEach(BandStyle.allCases) { Text($0.rawValue).tag($0) } }
                    Toggle("Kirim petunjuk ke jam", isOn: $notify)
                    Button(testSent ? "Terkirim. Kunci iPhone sekarang" : "Kirim notifikasi uji (5 detik lagi)") {
                        testSent = true
                        Task {
                            await model.sendTestNotification()
                            try? await Task.sleep(for: .seconds(8))
                            testSent = false
                        }
                    }.disabled(testSent)
                } header: { Text("Smart Band 10") } footer: {
                    Text("Petunjuk dikirim sebagai notifikasi. Aktifkan notifikasi Novaband di Mi Fitness. Selama peta mini tampil di band, belokan ditandai dengan getar.")
                }
                Section {
                    Toggle("Tampilkan peta di band", isOn: $mapOn)
                    Button { Task { await bandMap.install() } } label: {
                        Label(bandMap.installing ? "Memasang…" : bandMap.needsInstall ? "Pasang aplikasi peta ke band" : "Pasang ulang aplikasi peta", systemImage: "square.and.arrow.down")
                    }.disabled(bandMap.installing || bridge.state != .live)
                    if bandMap.installing, let p = bridge.uploading { ProgressView(value: p) }
                    if let status { Text(status).foregroundStyle(.secondary) }
                } header: { Text("Peta mini di band") } footer: {
                    Text("Pasang sekali saja, setelah band tersambung di tab Kesehatan. Saat navigasi dimulai, petanya terbuka sendiri di band dan bergerak mengikuti posisi Anda. Utara selalu di atas.")
                }
                Section("Panduan") {
                    Toggle("Panduan suara", isOn: $voice)
                    Picker("Ingatkan sebelum belok", selection: $prepare) {
                        ForEach([100, 200, 300, 500], id: \.self) { Text("\($0) m").tag($0) }
                    }
                    Picker("Peringatan kecepatan", selection: $speedLimit) {
                        Text("Mati").tag(0)
                        ForEach([40, 50, 60, 80, 100], id: \.self) { Text("\($0) km/j").tag($0) }
                    }
                    Toggle("Layar tetap menyala saat navigasi", isOn: $keepAwake)
                }
                Section {
                    Button("Simpan lokasi parkir di sini", systemImage: "parkingsign") {
                        if let c = model.currentLocation { places.save(.parking, name: "Parkir", at: c) }
                        else { model.reportNoLocation() }
                    }
                    ForEach(places.sorted) { p in
                        Label {
                            VStack(alignment: .leading) {
                                Text(p.title)
                                if p.title != p.name { Text(p.name).font(.caption).foregroundStyle(.secondary) }
                            }
                        } icon: { Image(systemName: p.kind.symbol) }
                        .swipeActions { Button("Hapus", role: .destructive) { places.remove(p) } }
                    }
                } header: { Text("Tempat tersimpan") } footer: {
                    Text("Simpan Rumah, Kantor, atau Favorit setelah memilih tujuan di tab Navigasi. Geser ke kiri untuk menghapus.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Fitur")
        }
        .alert("Peta di band", isPresented: .init(get: { bandMap.message != nil }, set: { if !$0 { bandMap.clearMessage() } })) {
            Button("OK") {}
        } message: { Text(bandMap.message ?? "") }
    }

    private var status: String? {
        if bridge.state != .live { return "Band belum tersambung" }
        return switch bandMap.state {
        case .off: nil
        case .opening: "Membuka peta di band…"
        case .live: "Peta sedang tampil di band"
        case .waiting: "Buka aplikasi Novaband di band"
        case .missing: "Aplikasi peta belum terpasang di band"
        }
    }
}
