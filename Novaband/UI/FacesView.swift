import PhotosUI
import SwiftUI

struct FacesView: View {
    private enum Panel: String, CaseIterable, Identifiable {
        case theme = "Tema", color = "Warna", back = "Latar"
        var id: String { rawValue }
    }

    @Bindable var store: FaceStore
    let bridge: BandBridge
    @State private var panel = Panel.theme
    @State private var group = Face.Group.apple
    @State private var picked: PhotosPickerItem?
    @State private var dragStart: CGSize?
    @State private var zoomStart: Double?

    private let scale: CGFloat = 0.66
    private var photoOn: Bool { store.usesPhoto && store.photo != nil }
    private var data: HealthSnapshot { bridge.hasData ? bridge.snapshot : .sample }
    private var busy: Bool { store.building || bridge.uploading != nil }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 20) {
                preview
                info
            }.padding(.horizontal).padding(.top, 8)
            Picker("Bagian", selection: $panel) { ForEach(Panel.allCases) { Text($0.rawValue).tag($0) } }
                .pickerStyle(.segmented).labelsHidden().padding(.horizontal)
            switch panel {
            case .theme: themes
            case .color: ScrollView { colors.padding(.horizontal).padding(.bottom, 20) }
            case .back: ScrollView { backs.padding(.horizontal).padding(.bottom, 20) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(LinearGradient(colors: [Color(white: 0.13), .black], startPoint: .top, endPoint: .center).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
        .onAppear { group = Face.named(store.design.face).group }
        .task { await bridge.health.refresh() }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { store.setPhoto(try? await item.loadTransferable(type: Data.self)); picked = nil }
        }
        .alert("Wajah jam", isPresented: .init(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
            Button("OK") {}
        } message: { Text(store.message ?? "") }
    }

    private var preview: some View {
        let layers = store.layers
        return TimelineView(.periodic(from: .now, by: 1)) { t in
            WatchShell(scale: scale) { FacePreview(layers: layers, data: data, now: t.date) }
        }
        .contentShape(.rect)
        .gesture(drag, including: photoOn ? .all : .none)
        .simultaneousGesture(zoom, including: photoOn ? .all : .none)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pratinjau tema \(store.design.face)")
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.design.face).font(.title2.bold())
            Text(bridge.state == .live ? "Data langsung" : bridge.hasData ? "Data Apple Health" : "Data contoh")
                .font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 5)
                .background((bridge.state == .live ? Color.green : .white).opacity(0.18), in: .capsule)
            Button { Task { await store.install(on: bridge) } } label: {
                Label(busy ? "Mengirim…" : "Kirim ke band", systemImage: "applewatch.radiowaves.left.and.right").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large).disabled(busy || bridge.state != .live)
            if let p = bridge.uploading { ProgressView(value: p).tint(.white) }
            else if store.building { Text("Menyiapkan gambar…").font(.caption).foregroundStyle(.secondary) }
            else if bridge.state != .live { Text("Aktif setelah band tersambung di tab Kesehatan.").font(.caption).foregroundStyle(.secondary) }
            PhotosPicker(selection: $picked, matching: .images) { Label("Foto sendiri", systemImage: "photo").frame(maxWidth: .infinity) }
                .buttonStyle(.bordered).controlSize(.large)
            if photoOn { Text("Geser atau cubit pratinjau untuk mengatur foto.").font(.caption).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Tema

    private var themes: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Face.Group.allCases) { g in
                        Button(g.rawValue) { group = g }
                            .font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 8)
                            .background(group == g ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.14)), in: .capsule)
                            .foregroundStyle(group == g ? .black : .white).buttonStyle(.plain)
                    }
                }.padding(.horizontal)
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
                    ForEach(Face.all.filter { $0.group == group }) { f in
                        Button { store.design.face = f.id; store.design.accent = nil; if store.design.background != .photo { store.design.background = .original } } label: {
                            VStack(spacing: 5) {
                                FaceThumb(face: f, photo: f.group == .photo ? store.photo : nil).equatable()
                                    .overlay { RoundedRectangle(cornerRadius: 34).strokeBorder(.white, lineWidth: store.design.face == f.id ? 3 : 0) }
                                Text(f.name).font(.caption2).lineLimit(1).minimumScaleFactor(0.7).opacity(store.design.face == f.id ? 1 : 0.7)
                            }
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal).padding(.bottom, 20)
            }.id(group)
        }
    }

    // MARK: Warna dan latar

    private func swatch(_ colors: [Color], _ name: String, on: Bool, _ pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            VStack(spacing: 5) {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing).frame(height: 42).clipShape(.rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white, lineWidth: on ? 3 : 0))
                Text(name).font(.caption2).lineLimit(1)
            }
        }.buttonStyle(.plain)
    }
    private let four = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    private var colors: some View {
        let f = Face.named(store.design.face)
        return LazyVGrid(columns: four, spacing: 14) {
            swatch([f.main, f.second], "Asli", on: store.design.accent == nil) { store.design.accent = nil }
            ForEach(Accent.all) { a in swatch([a.main, a.second], a.name, on: store.design.accent == a.id) { store.design.accent = a.id } }
        }
    }

    private var backs: some View {
        VStack(alignment: .leading, spacing: 16) {
            LazyVGrid(columns: four, spacing: 14) {
                swatch([Color(white: 0.3), .black], "Asli", on: store.design.background == .original) { store.design.background = .original }
                if store.photo != nil { swatch([.pink, .orange, .cyan], "Foto saya", on: store.design.background == .photo) { store.design.background = .photo } }
            }
            Text("Pemandangan").font(.subheadline.weight(.semibold))
            LazyVGrid(columns: four, spacing: 14) {
                ForEach(Scenery.allCases) { s in
                    let on = store.design.background == .scene(s.rawValue)
                    Button { store.design.background = .scene(s.rawValue) } label: {
                        VStack(spacing: 5) {
                            s.view.frame(width: Band.size.width, height: Band.size.height).scaleEffect(0.36)
                                .frame(width: Band.size.width * 0.36, height: 90).clipShape(.rect(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white, lineWidth: on ? 3 : 0))
                            Text(s.rawValue).font(.caption2).lineLimit(1)
                        }
                    }.buttonStyle(.plain)
                }
            }
            Text("Gradasi").font(.subheadline.weight(.semibold))
            LazyVGrid(columns: four, spacing: 14) {
                ForEach(Accent.all) { a in swatch([a.second, a.main.opacity(0.5), .black], a.name, on: store.design.background == .color(a.id)) { store.design.background = .color(a.id) } }
            }
            Text("Gelapkan foto dan pemandangan").font(.subheadline)
            Slider(value: $store.design.dim, in: 0...0.8).accessibilityLabel("Gelapkan latar")
        }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { g in
                let s = dragStart ?? CGSize(width: store.design.shiftX, height: store.design.shiftY)
                dragStart = s
                store.design.shiftX = min(max(s.width + g.translation.width / (Band.size.width * scale), -1), 1)
                store.design.shiftY = min(max(s.height + g.translation.height / (Band.size.height * scale), -1), 1)
            }
            .onEnded { _ in dragStart = nil }
    }
    private var zoom: some Gesture {
        MagnifyGesture()
            .onChanged { g in
                let z = zoomStart ?? store.design.zoom
                zoomStart = z
                store.design.zoom = min(max(z * g.magnification, 1), 4)
            }
            .onEnded { _ in zoomStart = nil }
    }
}

/// Gambar kecil tema dengan data contoh pukul 10.09; hanya digambar ulang bila tema atau fotonya berganti.
private struct FaceThumb: View, @MainActor Equatable {
    let face: Face
    let photo: CGImage?
    private static let moment = Calendar.current.date(bySettingHour: 10, minute: 9, second: 36, of: Date()) ?? Date()

    static func == (a: Self, b: Self) -> Bool { a.face.id == b.face.id && a.photo === b.photo }

    var body: some View {
        let k: CGFloat = 0.36
        let back: AnyView? = face.group != .photo ? nil : photo.map { p in
            AnyView(Image(decorative: p, scale: 1).resizable().scaledToFill().frame(width: Band.size.width, height: Band.size.height).clipped().overlay(.black.opacity(0.25)))
        } ?? AnyView(Scenery.dunes.view)
        FacePreview(layers: face.layers(accent: nil, background: back), data: .sample, now: Self.moment)
            .clipShape(.rect(cornerRadius: Band.corner)).drawingGroup()
            .scaleEffect(k).frame(width: Band.size.width * k, height: Band.size.height * k)
    }
}
