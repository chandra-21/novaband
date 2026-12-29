import SwiftUI

@main
struct NovabandApp: App {
    @State private var model = NavModel()
    @State private var places = PlaceStore()
    @State private var faces = FaceStore()
    @State private var bridge: BandBridge
    @State private var bandMap: BandMap

    init() {
        let b = BandBridge(health: HealthHub())
        _bridge = State(initialValue: b)
        _bandMap = State(initialValue: BandMap(bridge: b))
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model, places: places, faces: faces, bridge: bridge, bandMap: bandMap)
                .onAppear { model.bandMap = bandMap }
                #if DEBUG
                .task { await runTestRoute() }
                #endif
                #if os(macOS)
                .frame(minWidth: 400, idealWidth: 430, minHeight: 760, idealHeight: 880)
                #endif
        }
    }

    #if DEBUG
    /// Untuk uji otomatis: variabel lingkungan TEST_ROUTE="-6.2297,106.8295" (posisi dari GPS buatan simulator).
    private func runTestRoute() async {
        let env = ProcessInfo.processInfo.environment
        let c = (env["TEST_ROUTE"] ?? "").split(separator: ",").compactMap { Double($0) }
        guard c.count == 2 else { return }
        try? await Task.sleep(for: .seconds(4)) // beri waktu GPS terbaca
        await model.setDestination(.init(latitude: c[0], longitude: c[1]), name: "Tujuan uji")
        try? await Task.sleep(for: .seconds(4))
        await model.navigate()
    }
    #endif
}
