import CoreGraphics
import MapKit

/// Bidang peta band: utara di atas, dibagi petak 128 piksel. Satu piksel = 8 titik MKMapPoint, sekitar 1,2 meter di Indonesia.
enum MapGrid {
    static let cell = 128, unit = 8.0
    static func pixel(_ c: CLLocationCoordinate2D) -> CGPoint { let p = MKMapPoint(c); return .init(x: p.x / unit, y: p.y / unit) }
}

struct TileKey: Hashable {
    var c: Int, r: Int
    var text: String { "\(c):\(r)" }
    var center: CGPoint { .init(x: (Double(c) + 0.5) * Double(MapGrid.cell), y: (Double(r) + 0.5) * Double(MapGrid.cell)) }
    /// Potret Apple Maps diambil per 4 x 4 petak.
    var block: TileKey { .init(c: c >> 2, r: r >> 2) }
}

/// Potret Apple Maps hanya bisa diandalkan saat aplikasi terbuka, jadi peta sepanjang rute diambil di awal.
/// Petak yang potretnya belum ada tetap digambar: latar gelap dan garis rute, tanpa bantuan GPU.
actor MapTiles {
    private var route: [CGPoint] = []
    private var end: CGPoint?
    private var blocks: [TileKey: Data] = [:]
    private var order: [TileKey] = []
    private var open: (key: TileKey, image: CGImage)?
    private var fetching: Task<Void, Never>?

    func setRoute(_ coords: [CLLocationCoordinate2D]) {
        route = coords.map(MapGrid.pixel)
        end = route.last
        fetching?.cancel()
        let wanted = blocksAlongRoute()
        // Potret lama yang masih dilewati rute baru tetap dipakai.
        let keep = Set(wanted)
        blocks = blocks.filter { keep.contains($0.key) }
        fetching = Task { [weak self] in
            // Dua putaran, supaya yang gagal di putaran pertama dicoba sekali lagi.
            for _ in 0..<2 { for k in wanted {
                guard !Task.isCancelled, let self else { return }
                if await self.has(k) { continue }
                if let d = await Self.snapshot(k) { await self.put(k, d) }
            } }
        }
    }
    func stop() { fetching?.cancel(); fetching = nil; blocks = [:]; open = nil; route = []; end = nil }
    func has(_ block: TileKey) -> Bool { blocks[block] != nil }
    private func put(_ k: TileKey, _ d: Data) { if !Task.isCancelled { blocks[k] = d } }

    private func blocksAlongRoute() -> [TileKey] {
        var out: [TileKey] = [], seen = Set<TileKey>()
        let size = Double(MapGrid.cell * 4)
        guard var a = route.first else { return [] }
        for b in route {
            let n = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 100))
            for i in 0...n {
                let x = a.x + (b.x - a.x) * Double(i) / Double(n), y = a.y + (b.y - a.y) * Double(i) / Double(n)
                // Layar band 212 x 310 piksel di sekitar titik ini.
                for (dx, dy) in [(0.0, 0.0), (-110, -160), (110, -160), (-110, 160), (110, 160)] {
                    let k = TileKey(c: Int((x + dx) / size), r: Int((y + dy) / size))
                    if seen.insert(k).inserted { out.append(k) }
                }
            }
            a = b
            if out.count >= 160 { break } // sekitar 60-80 km; sisanya memakai garis rute saja
        }
        return out
    }

    private static func snapshot(_ k: TileKey) async -> Data? {
        let side = Double(MapGrid.cell * 4), o = MKMapSnapshotter.Options()
        // 256 titik pada kepadatan 2x = 512 piksel, supaya nama jalan tetap terbaca di band.
        o.size = CGSize(width: side / 2, height: side / 2)
        o.mapRect = MKMapRect(x: Double(k.c) * side * MapGrid.unit, y: Double(k.r) * side * MapGrid.unit, width: side * MapGrid.unit, height: side * MapGrid.unit)
        let config = MKStandardMapConfiguration(elevationStyle: .flat)
        config.pointOfInterestFilter = .excludingAll
        o.preferredConfiguration = config
        #if os(iOS)
        o.traitCollection = UITraitCollection { $0.userInterfaceStyle = .dark; $0.displayScale = 2 }
        guard let s = try? await MKMapSnapshotter(options: o).start() else { return nil }
        return s.image.jpegData(compressionQuality: 0.9)
        #else
        o.appearance = NSAppearance(named: .darkAqua)
        guard let s = try? await MKMapSnapshotter(options: o).start() else { return nil }
        return s.image.tiffRepresentation
        #endif
    }

    /// Petak PNG 16 warna, biasanya 1-4 KB.
    func png(_ k: TileKey) -> Data? {
        let n = MapGrid.cell
        var px = [UInt8](repeating: 0, count: n * n * 4)
        guard let ctx = CGContext(data: &px, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(srgbRed: 0.11, green: 0.12, blue: 0.135, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: n, height: n))
        if let base = image(k.block) {
            let x = k.c - k.block.c * 4, y = k.r - k.block.r * 4
            // CGContext menghitung y dari bawah.
            ctx.draw(base, in: CGRect(x: -x * n, y: n - (4 - y) * n, width: n * 4, height: n * 4))
        }
        ctx.flush()
        // Peta gelap Apple terlalu redup untuk layar kecil.
        for i in stride(from: 0, to: px.count, by: 4) { for j in 0..<3 { px[i + j] = UInt8(min(255, Int(px[i + j]) * 13 / 10)) } }

        ctx.translateBy(x: 0, y: CGFloat(n)); ctx.scaleBy(x: 1, y: -1)
        ctx.translateBy(x: -CGFloat(k.c * n), y: -CGFloat(k.r * n))
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        let box = CGRect(x: k.c * n, y: k.r * n, width: n, height: n).insetBy(dx: -14, dy: -14)
        let path = CGMutablePath()
        var last = -1
        for i in route.indices.dropFirst() {
            let a = route[i - 1], b = route[i]
            guard min(a.x, b.x) <= box.maxX, max(a.x, b.x) >= box.minX, min(a.y, b.y) <= box.maxY, max(a.y, b.y) >= box.minY else { continue }
            if last != i - 1 { path.move(to: a) }
            path.addLine(to: b); last = i
        }
        for (w, c) in [(13.0, Self.edge), (8.0, Self.line)] { ctx.addPath(path); ctx.setLineWidth(w); ctx.setStrokeColor(CGColor(srgbRed: Double(c.0) / 255, green: Double(c.1) / 255, blue: Double(c.2) / 255, alpha: 1)); ctx.strokePath() }
        if let end, box.contains(end) {
            for (r, c) in [(12.0, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)), (8.0, CGColor(srgbRed: 1, green: 0.27, blue: 0.23, alpha: 1))] {
                ctx.setFillColor(c); ctx.fillEllipse(in: CGRect(x: end.x - r, y: end.y - r, width: r * 2, height: r * 2))
            }
        }
        ctx.flush()
        return Self.encode(px, n)
    }

    private func image(_ k: TileKey) -> CGImage? {
        if let open, open.key == k { return open.image }
        guard let d = blocks[k], let src = CGImageSourceCreateWithData(d as CFData, nil), let i = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        open = (k, i)
        return i
    }

    // MARK: PNG berindeks

    private static let line = (51, 140, 255), edge = (235, 243, 255)

    private static func encode(_ px: [UInt8], _ n: Int) -> Data? {
        var count = [Int](repeating: 0, count: 32768)
        for i in stride(from: 0, to: px.count, by: 4) { count[Int(px[i] >> 3) << 10 | Int(px[i + 1] >> 3) << 5 | Int(px[i + 2] >> 3)] += 1 }
        func color(_ k: Int) -> (Int, Int, Int) { ((k >> 10 & 31) * 255 / 31, (k >> 5 & 31) * 255 / 31, (k & 31) * 255 / 31) }
        func gap(_ a: (Int, Int, Int), _ b: (Int, Int, Int)) -> Int { let x = a.0 - b.0, y = a.1 - b.1, z = a.2 - b.2; return x * x * 3 + y * y * 4 + z * z * 2 }
        // Warna rute selalu ada; sisanya warna terbanyak yang cukup berbeda satu sama lain.
        var palette = [line, edge]
        let common = count.indices.filter { count[$0] > 0 }.sorted { count[$0] > count[$1] }
        for limit in [2400, 700, 0] {
            for k in common where palette.count < 16 { let c = color(k); if palette.allSatisfy({ gap($0, c) > limit }) { palette.append(c) } }
        }
        while palette.count < 16 { palette.append((0, 0, 0)) }
        var nearest = [UInt8](repeating: 0, count: 32768)
        for k in common { let c = color(k); nearest[k] = UInt8(palette.indices.min { gap(palette[$0], c) < gap(palette[$1], c) }!) }

        var raw = Data(capacity: n * (n / 2 + 1))
        for y in 0..<n {
            raw.append(0)
            for x in stride(from: 0, to: n, by: 2) {
                func at(_ x: Int) -> UInt8 { let i = (y * n + x) * 4; return nearest[Int(px[i] >> 3) << 10 | Int(px[i + 1] >> 3) << 5 | Int(px[i + 2] >> 3)] }
                raw.append(at(x) << 4 | at(x + 1))
            }
        }
        guard let packed = try? (raw as NSData).compressed(using: .zlib) as Data else { return nil }
        var a: UInt32 = 1, b: UInt32 = 0
        for v in raw { a = (a + UInt32(v)) % 65521; b = (b + a) % 65521 }
        func be(_ v: UInt32) -> Data { Data([UInt8(v >> 24), UInt8(v >> 16 & 255), UInt8(v >> 8 & 255), UInt8(v & 255)]) }
        var out = Data([137, 80, 78, 71, 13, 10, 26, 10])
        func chunk(_ name: String, _ d: Data) { let body = Data(name.utf8) + d; out += be(UInt32(d.count)) + body + be(FaceCompiler.crc32(body)) }
        chunk("IHDR", be(UInt32(n)) + be(UInt32(n)) + Data([4, 3, 0, 0, 0]))
        chunk("PLTE", Data(palette.flatMap { [UInt8($0.0), UInt8($0.1), UInt8($0.2)] }))
        chunk("IDAT", Data([0x78, 0x9C]) + packed + be(b << 16 | a))
        chunk("IEND", Data())
        return out
    }
}
