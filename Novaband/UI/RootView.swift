import SwiftUI

struct RootView: View {
    let model: NavModel
    let places: PlaceStore
    let faces: FaceStore
    let bridge: BandBridge
    let bandMap: BandMap

    var body: some View {
        TabView {
            ContentView(model: model, places: places).tabItem { Label("Navigasi", systemImage: "location.north.fill") }
            HealthView(bridge: bridge, health: bridge.health).tabItem { Label("Kesehatan", systemImage: "heart.fill") }
            FacesView(store: faces, bridge: bridge).tabItem { Label("Wajah Jam", systemImage: "applewatch") }
            FeaturesView(model: model, places: places, bridge: bridge, bandMap: bandMap).tabItem { Label("Fitur", systemImage: "slider.horizontal.3") }
        }
        .task {
            bridge.resume()
            await bridge.health.refresh()
        }
        .alert("Perhatian", isPresented: .init(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") {}
        } message: { Text(model.error ?? "") }
    }
}
