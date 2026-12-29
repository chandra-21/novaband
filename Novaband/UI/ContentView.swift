import MapKit
import SwiftUI

struct ContentView: View {
    @Bindable var model: NavModel
    let places: PlaceStore
    @AppStorage("bandStyle") private var style = BandStyle.combined
    @AppStorage(Settings.speedLimitKey) private var speedLimit = 0
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var showBand = false
    @Environment(\.openURL) private var openURL
    @FocusState private var searching: Bool

    var body: some View {
        Map(position: $camera) {
            if !active { UserAnnotation() } // saat navigasi cukup satu titik: posisi di rute
            if let route = model.route {
                MapPolyline(route.polyline).stroke(BandScreen.blue, lineWidth: 7)
            }
            if let d = model.destination { Marker(model.destinationName, coordinate: d) }
            if active, let p = model.position {
                Annotation("", coordinate: p) {
                    Circle().fill(BandScreen.blue).stroke(.white, lineWidth: 3).frame(width: 20, height: 20)
                }
            }
        }
        .safeAreaInset(edge: .top) { top.padding(.horizontal) }
        .safeAreaInset(edge: .bottom) { bottom.padding() }
        .overlay(alignment: .trailing) {
            if active, !showBand {
                Button { showBand = true } label: { BandMockup(screen: screen, scale: 0.46) }
                    .buttonStyle(.plain).padding(.trailing, 12)
            }
        }
        .sheet(isPresented: $showBand) { BandSheet(model: model, style: $style) }
        .mapControls { MapUserLocationButton(); MapCompass() }
        .onChange(of: model.located) { _, _ in if model.phase == .idle { showUser() } }
        .onChange(of: model.phase) { _, phase in
            if phase == .preview { fitRoute() }
            if phase == .idle { showUser() }
        }
        .onChange(of: model.route) { _, _ in if model.phase == .preview { fitRoute() } }
        .onChange(of: model.position?.latitude) { _, _ in
            guard model.phase == .navigating, let p = model.position else { return }
            camera = .camera(.init(centerCoordinate: p, distance: 900, heading: model.heading, pitch: 45))
        }
        .onAppear {
            model.onSearchChosen = { places.save(.recent, name: $0, at: $1) }
            model.start()
        }
    }

    private var active: Bool { model.phase == .navigating || model.phase == .arrived }
    private var screen: BandScreen { BandScreen(frame: model.frame ?? .sample, style: style, map: model.miniMap) }

    private func save(_ kind: Place.Kind) {
        guard let c = model.destination else { return }
        places.save(kind, name: model.destinationName, at: c)
    }

    private func showUser() {
        guard let c = model.currentLocation else { camera = .userLocation(fallback: .automatic); return }
        let here = MapCameraPosition.region(.init(center: c, latitudinalMeters: 1500, longitudinalMeters: 1500))
        withAnimation { camera = .userLocation(fallback: here) }
    }

    private func fitRoute() {
        guard let r = model.route?.polyline.boundingMapRect else { return }
        camera = .rect(r.insetBy(dx: -r.width * 0.2 - 500, dy: -r.height * 0.25 - 500))
    }

    @ViewBuilder private var top: some View {
        if active, let f = model.frame {
            HStack(spacing: 14) {
                Image(systemName: f.maneuver.symbol).font(.system(size: 34, weight: .bold)).frame(width: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.phase == .arrived ? "Anda sudah tiba" : Fmt.text(f.distance)).font(.title.bold()).monospacedDigit()
                    Text(f.street.isEmpty ? f.maneuver.label : "\(f.maneuver.label) ke \(Fmt.street(f.street))").font(.subheadline)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white).padding()
            .background(Color(red: 0.05, green: 0.3, blue: 0.7), in: .rect(cornerRadius: 18))
        } else {
            VStack(spacing: 0) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Cari tujuan", text: $model.query).textFieldStyle(.plain).focused($searching).autocorrectionDisabled()
                    if model.busy { ProgressView().controlSize(.small) }
                    if !model.query.isEmpty {
                        Button("Hapus", systemImage: "xmark.circle.fill") { model.query = "" }
                            .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }.padding(14)
                if !model.results.isEmpty {
                    Divider()
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(model.results, id: \.self) { r in
                                Button {
                                    searching = false
                                    Task { await model.choose(r) }
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(r.title)
                                        if !r.subtitle.isEmpty { Text(r.subtitle).font(.caption).foregroundStyle(.secondary) }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 14).padding(.vertical, 9).contentShape(.rect)
                                }.buttonStyle(.plain)
                            }
                        }
                    }.frame(maxHeight: 300)
                }
            }
            .background(.regularMaterial, in: .rect(cornerRadius: 18))
        }
    }

    @ViewBuilder private var bottom: some View {
        switch model.phase {
        case .idle:
            if let problem = model.locationProblem {
                HStack {
                    Label(problem, systemImage: "location.slash.fill").font(.subheadline)
                    Spacer()
                    Button("Pengaturan") { openURL(URL(string: "app-settings:")!) }.buttonStyle(.borderedProminent)
                }
                .padding().background(.regularMaterial, in: .rect(cornerRadius: 18))
            }
            if !places.sorted.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(places.sorted) { p in
                            Button {
                                Task { await model.setDestination(p.coordinate, name: p.title) }
                            } label: {
                                Label(p.title, systemImage: p.kind.symbol).lineLimit(1)
                                    .padding(.horizontal, 14).padding(.vertical, 10)
                                    .background(.regularMaterial, in: .capsule)
                            }.buttonStyle(.plain)
                        }
                    }
                }.disabled(model.busy)
            }
        case .preview:
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(model.destinationName).font(.headline).lineLimit(1)
                        if let r = model.route {
                            Text("\(Fmt.duration(r.expectedTravelTime)) · \(Fmt.text(r.distance))").foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Menu("Simpan tempat", systemImage: "star") {
                        Button("Rumah", systemImage: Place.Kind.home.symbol) { save(.home) }
                        Button("Kantor", systemImage: Place.Kind.work.symbol) { save(.work) }
                        Button("Favorit", systemImage: Place.Kind.favorite.symbol) { save(.favorite) }
                    }.labelStyle(.iconOnly).buttonStyle(.bordered)
                    Button("Batal", systemImage: "xmark") { model.stop() }.labelStyle(.iconOnly).buttonStyle(.bordered)
                }
                Toggle("Hindari tol (wajib untuk motor)", isOn: $model.avoidTolls)
                if model.avoidTolls, model.routeHasTolls {
                    Label("Rute ini tetap melewati tol.", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                Button { Task { await model.navigate() } } label: { Text("Mulai").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).controlSize(.large).disabled(model.busy)
            }
            .padding().background(.regularMaterial, in: .rect(cornerRadius: 18))
        case .navigating, .arrived:
            VStack(spacing: 10) {
                HStack {
                    if let f = model.frame {
                        VStack(alignment: .leading) {
                            Text("Tiba \(Fmt.clock(f.eta))").font(.headline).monospacedDigit()
                            Text("Sisa \(Fmt.text(f.remaining))").foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if let v = model.speed, model.phase == .navigating {
                        VStack(spacing: 0) {
                            Text("\(Int(v))").font(.title2.bold()).monospacedDigit()
                            Text("km/j").font(.caption2)
                        }
                        .foregroundStyle(speedLimit > 0 && v > Double(speedLimit) ? .red : .primary)
                        .padding(.trailing, 8)
                    }
                    Button(model.phase == .arrived ? "Selesai" : "Akhiri") { model.stop() }
                        .buttonStyle(.borderedProminent).tint(model.phase == .arrived ? .blue : .red)
                }
            }
            .padding().background(.regularMaterial, in: .rect(cornerRadius: 18))
        }
    }
}

struct BandSheet: View {
    @Bindable var model: NavModel
    @Binding var style: BandStyle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Text("Layar jam").font(.title2.bold())
                    Spacer()
                    Button("Tutup") { dismiss() }
                }
                Picker("Gaya", selection: $style) {
                    ForEach(BandStyle.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                BandMockup(screen: BandScreen(frame: model.frame ?? .sample, style: style, map: model.miniMap),
                           scale: 0.95)
                Text(model.frame == nil ? "Contoh. Pilih tujuan untuk melihat data dan peta sebenarnya."
                                        : "Data langsung dari rute Anda.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding()
        }
        #if os(macOS)
        .frame(width: 400, height: 760)
        #endif
    }
}
