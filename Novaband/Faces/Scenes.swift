import SwiftUI

/// Acak yang selalu sama, supaya pratinjau dan jam menampilkan gambar yang sama.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: Int) { state = UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> UInt64 {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return state
    }
}

/// Latar pemandangan yang digambar kode.
enum Scenery: String, CaseIterable, Identifiable {
    case sunset = "Senja", mountain = "Gunung", ocean = "Laut", dunes = "Gurun", moon = "Bulan", forest = "Hutan", city = "Kota", sakura = "Sakura", aurora = "Langit Utara", rain = "Hujan"
    var id: String { rawValue }

    var view: some View { Canvas { ctx, s in draw(ctx, s) } }

    private func hex(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255) }

    private func draw(_ ctx: GraphicsContext, _ s: CGSize) {
        var rng = SeededRandom(rawValue.count * 77 + 5)
        func sky(_ c: [UInt32]) { ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: c.map(hex)), startPoint: .zero, endPoint: .init(x: 0, y: s.height))) }
        func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: UInt32, glow: CGFloat = 0) {
            if glow > 0 { ctx.fill(Path(ellipseIn: .init(x: x - glow, y: y - glow, width: glow * 2, height: glow * 2)), with: .radialGradient(Gradient(colors: [hex(c).opacity(0.5), .clear]), center: .init(x: x, y: y), startRadius: r * 0.8, endRadius: glow)) }
            ctx.fill(Path(ellipseIn: .init(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(hex(c)))
        }
        func stars(_ n: Int, _ to: CGFloat) {
            for _ in 0..<n {
                let r = CGFloat.random(in: 0.5...1.4, using: &rng)
                ctx.fill(Path(ellipseIn: .init(x: .random(in: 0...s.width, using: &rng), y: .random(in: 0...to, using: &rng), width: r * 2, height: r * 2)), with: .color(.white.opacity(.random(in: 0.3...0.95, using: &rng))))
            }
        }
        /// Punggung bukit halus dari beberapa gelombang.
        func ridge(_ y: CGFloat, _ h: CGFloat, _ f: CGFloat, _ ph: CGFloat, _ a: UInt32, _ b: UInt32) {
            var p = Path()
            p.move(to: .init(x: 0, y: s.height))
            for x in stride(from: CGFloat(0), through: s.width, by: 2) {
                let u = x / s.width * f + ph
                p.addLine(to: .init(x: x, y: y - h * (0.6 * sin(u) + 0.4 * sin(u * 2.3 + 1))))
            }
            p.addLine(to: .init(x: s.width, y: s.height)); p.closeSubpath()
            ctx.fill(p, with: .linearGradient(Gradient(colors: [hex(a), hex(b)]), startPoint: .init(x: 0, y: y - h), endPoint: .init(x: 0, y: y + 150)))
        }
        func peak(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ lit: UInt32, _ dark: UInt32, snow: Bool) {
            let top = CGPoint(x: x, y: y - h)
            ctx.fill(Path { $0.addLines([top, .init(x: x + w, y: y), .init(x: x - w, y: y)]); $0.closeSubpath() }, with: .color(hex(lit)))
            ctx.fill(Path { $0.addLines([top, .init(x: x + w, y: y), .init(x: x + w * 0.12, y: y), .init(x: x - w * 0.1, y: y - h * 0.5)]); $0.closeSubpath() }, with: .color(hex(dark)))
            if snow {
                let k: CGFloat = 0.3
                ctx.fill(Path { $0.addLines([top, .init(x: x + w * k, y: y - h * (1 - k)), .init(x: x + w * 0.12, y: y - h * 0.76), .init(x: x, y: y - h * 0.66), .init(x: x - w * 0.12, y: y - h * 0.76), .init(x: x - w * k, y: y - h * (1 - k))]); $0.closeSubpath() }, with: .color(.white.opacity(0.92)))
            }
        }
        func pine(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ c: UInt32) {
            for i in 0..<4 {
                let t = CGFloat(i) / 4, w = h * (0.13 + 0.09 * CGFloat(i))
                ctx.fill(Path { $0.addLines([.init(x: x, y: y - h * (1 - t * 0.8)), .init(x: x + w, y: y - h * (0.62 - t * 0.68)), .init(x: x - w, y: y - h * (0.62 - t * 0.68))]); $0.closeSubpath() }, with: .color(hex(c)))
            }
        }
        switch self {
        case .sunset:
            sky([0x1B1540, 0x6A2C70, 0xE5566D, 0xFFB26B]); stars(40, 160)
            disc(106, 338, 46, 0xFFE3A3, glow: 130)
            ridge(392, 14, 5, 0.4, 0x7A2F62, 0x40204E); ridge(430, 20, 4, 2.2, 0x44204F, 0x1D1233); ridge(474, 14, 6, 4, 0x1D1233, 0x0B0718)
        case .mountain:
            sky([0x0E2A47, 0x2F6690, 0x9CC5DB, 0xE8EEF0]); disc(156, 150, 18, 0xFFF3D0, glow: 60)
            peak(40, 420, 130, 150, 0x7C9DB5, 0x5B7F9A, snow: true); peak(150, 440, 140, 210, 0x5B7B93, 0x3B5870, snow: true)
            ridge(424, 14, 7, 1, 0x2B4C57, 0x17313A)
            for i in 0..<14 { pine(CGFloat(i) * 17 - 4, 500 + .random(in: -8...14, using: &rng), .random(in: 46...78, using: &rng), i % 2 == 0 ? 0x12292F : 0x0C1E24) }
        case .ocean:
            sky([0x0A3D62, 0x3C8DBC, 0xBFE6F2, 0xF9E9C8]); disc(106, 300, 30, 0xFFF6DC, glow: 110)
            for i in 0..<9 { ridge(322 + CGFloat(i) * 23, 4 + CGFloat(i), 8 - CGFloat(i) * 0.4, CGFloat(i) * 1.7, [0x5FB3CE, 0x3E9BBE, 0x2A82AB, 0x1D6C97, 0x155A84, 0x104A71, 0x0C3B5E, 0x092E4C, 0x06223B][i], 0x06223B) }
        case .dunes:
            sky([0x23395B, 0xB56576, 0xEAAC8B, 0xFFD6A5]); disc(62, 250, 22, 0xFFF0D4, glow: 80)
            ridge(338, 26, 3, 0.6, 0xE59866, 0xC46F43); ridge(392, 34, 2.6, 2.8, 0xC8703F, 0x8F4427); ridge(456, 26, 3.4, 5, 0x8B4024, 0x3F1A10)
        case .moon:
            sky([0x02030A, 0x0A1230, 0x1B2A55]); stars(120, 420)
            disc(106, 330, 78, 0xD9D7CC, glow: 170)
            for (x, y, r) in [(80.0, 300.0, 15.0), (126, 288, 9), (134, 342, 19), (92, 362, 11), (64, 338, 8), (112, 322, 6)] { ctx.fill(Path(ellipseIn: .init(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(hex(0xBDBAAC))) }
            ridge(486, 12, 6, 0.8, 0x0A1024, 0x02030A)
        case .forest:
            sky([0x0B2B26, 0x235347, 0x8EB69B, 0xDAF1DE]); disc(112, 250, 26, 0xF6FFE8, glow: 100)
            for (y, h, c) in [(400.0, 90.0, 0x5E8F7A), (446, 120, 0x34614F), (520, 160, 0x123B31)] as [(CGFloat, CGFloat, UInt32)] {
                ridge(y - 6, 6, 6, y, c, c)
                for i in 0..<9 { pine(CGFloat(i) * 27 + .random(in: -8...8, using: &rng), y, h * .random(in: 0.7...1.05, using: &rng), c) }
            }
        case .city:
            sky([0x0B1026, 0x2B2D5B, 0x8A4F7D, 0xF2A65A]); stars(30, 140); disc(150, 170, 15, 0xFFF1C9, glow: 50)
            for (base, c, n) in [(300.0, 0x4A3C66, 8), (350, 0x2C2748, 7), (404, 0x120F24, 6)] as [(CGFloat, UInt32, Int)] {
                let w = s.width / CGFloat(n)
                for i in 0..<n {
                    let top = base + .random(in: -46...40, using: &rng), x = CGFloat(i) * w
                    ctx.fill(Path(CGRect(x: x, y: top, width: w + 1, height: s.height - top)), with: .color(hex(c)))
                    if base > 320 {
                        for yy in stride(from: top + 8, to: s.height, by: 11) { for xx in stride(from: x + 4, to: x + w - 6, by: 9) where Double.random(in: 0...1, using: &rng) < 0.4 {
                            ctx.fill(Path(CGRect(x: xx, y: yy, width: 4, height: 5)), with: .color(hex(0xFFD98A).opacity(.random(in: 0.35...0.95, using: &rng))))
                        } }
                    }
                }
            }
        case .sakura:
            sky([0xF7C9D9, 0xFBE4EA, 0xDCEBF5]); peak(106, 440, 190, 150, 0x9DB4CE, 0x86A0BE, snow: true); ridge(446, 10, 5, 1, 0x7FA08A, 0x4F7260)
            for (ax, ay, bx, by, w) in [(-10.0, 150.0, 120.0, 40.0, 9.0), (50, 98, 170, 96, 5), (222, 420, 130, 330, 7)] {
                ctx.stroke(Path { $0.move(to: .init(x: ax, y: ay)); $0.addQuadCurve(to: .init(x: bx, y: by), control: .init(x: (ax + bx) / 2, y: min(ay, by) + 8)) }, with: .color(hex(0x5A3A3A)), style: .init(lineWidth: w, lineCap: .round))
                for _ in 0..<34 {
                    let t = CGFloat.random(in: 0.1...1, using: &rng), x = ax + (bx - ax) * t + .random(in: -22...22, using: &rng), y = ay + (by - ay) * t + .random(in: -24...18, using: &rng)
                    for k in 0..<5 { let a = Double(k) * 1.2566; ctx.fill(Path(ellipseIn: .init(x: x + 4 * cos(a) - 3.6, y: y + 4 * sin(a) - 3.6, width: 7.2, height: 7.2)), with: .color(hex([0xF48FB1, 0xF8BBD0, 0xFFD9E5][k % 3]))) }
                    ctx.fill(Path(ellipseIn: .init(x: x - 1.8, y: y - 1.8, width: 3.6, height: 3.6)), with: .color(hex(0xC2486F)))
                }
            }
        case .aurora:
            sky([0x020B1A, 0x07233B, 0x0E3B4F]); stars(110, 380)
            for (i, c) in [0x3DF5A6, 0x36D1DC, 0x8E6CF0].enumerated() {
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: 9))
                    for x in stride(from: CGFloat(-10), through: s.width + 10, by: 3) {
                        let y = 190 + CGFloat(i) * 46 + 36 * sin(x / 42 + CGFloat(i) * 1.9), h = 110 + 34 * sin(x / 17 + CGFloat(i))
                        l.fill(Path(CGRect(x: x, y: y - h, width: 3.4, height: h)), with: .linearGradient(Gradient(colors: [.clear, hex(UInt32(c)).opacity(0.6)]), startPoint: .init(x: 0, y: y - h), endPoint: .init(x: 0, y: y)))
                    }
                }
            }
            ridge(432, 26, 5, 2, 0x06202B, 0x020A12)
            for i in 0..<13 { pine(CGFloat(i) * 18, 512 + .random(in: -6...10, using: &rng), .random(in: 40...84, using: &rng), 0x020C12) }
        case .rain:
            sky([0x1C2833, 0x2E4053, 0x566573])
            for _ in 0..<26 { disc(.random(in: 0...212, using: &rng), .random(in: 220...520, using: &rng), .random(in: 10...30, using: &rng), [0xF5B041, 0xEC7063, 0x5DADE2, 0xF7DC6F].randomElement(using: &rng)!, glow: 34) }
            ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .color(hex(0x1C2833).opacity(0.45)))
            for _ in 0..<150 {
                let x = CGFloat.random(in: 0...s.width, using: &rng), y = CGFloat.random(in: 0...s.height, using: &rng), r = CGFloat.random(in: 1.2...4, using: &rng)
                ctx.fill(Path(ellipseIn: .init(x: x - r, y: y - r, width: r * 2, height: r * 2.4)), with: .linearGradient(Gradient(colors: [.black.opacity(0.35), .white.opacity(0.75)]), startPoint: .init(x: x, y: y - r), endPoint: .init(x: x, y: y + r)))
            }
        }
    }
}
