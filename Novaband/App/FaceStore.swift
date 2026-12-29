import ImageIO
import Observation
import SwiftUI
import UniformTypeIdentifiers

struct FaceDesign: Codable, Equatable {
    enum Background: Codable, Equatable { case original, photo, scene(String), color(Int) }
    var face = "Klasik Hitam"
    /// Nomor aksen; nil = warna asli tema.
    var accent: Int?
    var background = Background.original
    var zoom = 1.0
    /// Geseran foto, dalam pecahan ukuran layar.
    var shiftX = 0.0, shiftY = 0.0
    /// Foto digelapkan supaya angka tetap terbaca.
    var dim = 0.25
}

@MainActor @Observable
final class FaceStore {
    var design: FaceDesign {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(design), forKey: "faceDesign") }
    }
    private(set) var photo: CGImage?
    var message: String?
    private(set) var building = false

    private let file = URL.documentsDirectory.appending(path: "wallpaper.jpg")

    init() {
        design = UserDefaults.standard.data(forKey: "faceDesign")
            .flatMap { try? JSONDecoder().decode(FaceDesign.self, from: $0) } ?? .init()
        if let data = try? Data(contentsOf: file) { photo = Self.decode(data) }
    }

    /// Diperkecil saat dibaca: foto 48 MP tidak perlu dimuat penuh untuk layar sekecil ini.
    private static func decode(_ data: Data) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(src, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2000,
        ] as CFDictionary)
    }

    private static func encode(_ image: CGImage, as type: UTType) -> Data? {
        let out = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(out, type.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dst, image, nil)
        return CGImageDestinationFinalize(dst) ? out as Data : nil
    }

    func setPhoto(_ data: Data?) {
        guard let data, let image = Self.decode(data) else { message = "Foto tidak bisa dibaca."; return }
        photo = image
        try? Self.encode(image, as: .jpeg)?.write(to: file, options: .atomic)
        design.background = .photo
        if Face.named(design.face).group != .photo { design.face = "Foto Bawah" }
        design.zoom = 1; design.shiftX = 0; design.shiftY = 0
    }

    /// Tema foto selalu memakai foto; tema lain memakai latar pilihan.
    var usesPhoto: Bool { design.background == .photo || (design.background == .original && Face.named(design.face).group == .photo) }

    private var background: AnyView? {
        let size = Band.size
        if usesPhoto {
            guard let photo else { return Face.named(design.face).group == .photo ? AnyView(Scenery.dunes.view) : nil }
            return AnyView(ZStack {
                Image(decorative: photo, scale: 1).resizable().scaledToFill()
                    .frame(width: size.width, height: size.height).scaleEffect(design.zoom)
                    .offset(x: design.shiftX * size.width, y: design.shiftY * size.height)
                Color.black.opacity(design.dim)
            }.frame(width: size.width, height: size.height).clipped())
        }
        switch design.background {
        case .scene(let n): return Scenery(rawValue: n).map { s in AnyView(ZStack { s.view; Color.black.opacity(design.dim) }) }
        case .color(let i):
            let c = Accent.all[i % Accent.all.count]
            return AnyView(LinearGradient(colors: [c.second.opacity(0.75), c.main.opacity(0.35), .black], startPoint: .topLeading, endPoint: .bottomTrailing))
        default: return nil
        }
    }
    var accent: Accent? { design.accent.map { Accent.all[$0 % Accent.all.count] } }
    var layers: [Layer] { Face.named(design.face).layers(accent: accent, background: background) }

    /// Membuat berkas lalu mengirimnya ke band.
    func install(on bridge: BandBridge) async {
        building = true
        defer { building = false }
        let face = Face.named(design.face), layers = layers, d = UserDefaults.standard
        // Nomor 9 angka: tema + revisi, supaya versi baru tidak bentrok dengan yang sedang dipakai band.
        let index = Face.all.firstIndex { $0.id == face.id } ?? 0, key = "faceRevision.\(face.id)"
        let last = d.object(forKey: key) as? Int, next = ((last ?? -1) + 1) % 100
        func number(_ r: Int) -> String { String(format: "4660%03d%02d", index, r) }
        do {
            guard bridge.state == .live else { throw BandBridge.Trouble.offline }
            let preview = FacePreview(layers: layers, data: .sample, now: Calendar.current.date(bySettingHour: 10, minute: 9, second: 36, of: Date())!)
                .clipShape(.rect(cornerRadius: Band.corner))
            let file = try await FaceCompiler.build(layers: layers, sleeping: Face.sleeping(accent: accent?.main ?? face.main), preview: preview, id: number(next), name: face.name)
            try await bridge.install(file, id: number(next), replacing: last.map(number))
            d.set(next, forKey: key)
            message = "\(face.name) sudah terpasang di band."
        } catch { message = error.localizedDescription }
    }
}
