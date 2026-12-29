import SwiftUI

/// Alat gambar kecil dan gambar-gambar untuk tema galeri. Semuanya digambar kode, tanpa berkas gambar.
enum Pen {
    static let rainbow: [Color] = [0xE2455A, 0xF28C4B, 0xFBDD5C, 0x93E58D, 0x3F7FB8, 0x7F47AC].map { rgb($0) }

    static func text(_ ctx: GraphicsContext, _ s: String, _ look: Look, _ at: CGPoint, angle: Double = 0) {
        let (p, w) = Look.outline(s, look.font), cap = look.capHeight
        let t = CGAffineTransform(translationX: at.x, y: at.y).rotated(by: angle).translatedBy(x: -w / 2, y: cap / 2).scaledBy(x: 1, y: look.stretch)
        ctx.fill(p.applying(t), with: .color(look.colors[0]))
    }
    static func dot(_ ctx: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: Color) {
        ctx.fill(Path(ellipseIn: .init(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c))
    }
    static func oval(_ ctx: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Color, _ deg: Double = 0) {
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .degrees(deg))
        g.fill(Path(ellipseIn: .init(x: -w / 2, y: -h / 2, width: w, height: h)), with: .color(c))
    }
    static func poly(_ ctx: GraphicsContext, _ p: [(CGFloat, CGFloat)], _ c: Color) {
        ctx.fill(Path { q in q.addLines(p.map { .init(x: $0.0, y: $0.1) }); q.closeSubpath() }, with: .color(c))
    }
    static func ticks(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ n: Int, _ len: CGFloat, _ w: CGFloat, _ col: Color, skip: Int = 0) {
        for i in 0..<n where skip == 0 || i % skip != 0 {
            let a = Double(i) / Double(n) * 2 * .pi
            ctx.stroke(Path { $0.move(to: .init(x: c.x + r * sin(a), y: c.y - r * cos(a))); $0.addLine(to: .init(x: c.x + (r - len) * sin(a), y: c.y - (r - len) * cos(a))) }, with: .color(col), style: .init(lineWidth: w, lineCap: .round))
        }
    }

    // MARK: Langit

    static func stars(_ ctx: GraphicsContext, _ s: CGSize, _ n: Int) {
        var g = SeededRandom(9)
        for _ in 0..<n { dot(ctx, .random(in: 0...s.width, using: &g), .random(in: 0...s.height, using: &g), .random(in: 0.4...1.4, using: &g), .white.opacity(.random(in: 0.25...0.9, using: &g))) }
    }
    static func planet(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ light: UInt32, _ dark: UInt32) {
        ctx.fill(Path(ellipseIn: .init(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .radialGradient(Gradient(colors: [rgb(light), rgb(dark), .black]), center: .init(x: c.x - r * 0.4, y: c.y - r * 0.5), startRadius: 0, endRadius: r * 1.75))
    }
    static var earth: some View {
        Canvas { ctx, s in
            stars(ctx, s, 90)
            let c = CGPoint(x: 106, y: 372), r: CGFloat = 150
            ctx.fill(Path(ellipseIn: .init(x: c.x - r - 26, y: c.y - r - 26, width: (r + 26) * 2, height: (r + 26) * 2)), with: .radialGradient(Gradient(colors: [rgb(0x59B7FF).opacity(0.75), .clear]), center: c, startRadius: r - 4, endRadius: r + 26))
            ctx.drawLayer { l in
                l.clip(to: Path(ellipseIn: .init(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)))
                l.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: [rgb(0x2F86D6), rgb(0x0B2F6B)]), startPoint: .init(x: 0, y: 220), endPoint: .init(x: 212, y: 520)))
                var g = SeededRandom(31)
                for (x, y, k) in [(62.0, 292.0, 46.0), (150, 330, 54), (88, 420, 40), (190, 440, 34), (20, 380, 26)] {
                    for _ in 0..<26 { oval(l, x + .random(in: -k...k, using: &g), y + .random(in: (-k * 0.6)...(k * 0.6), using: &g), .random(in: 14...34, using: &g), .random(in: 10...24, using: &g), rgb([0x4E8F4A, 0x6FA355, 0xA79A5C, 0x3B7A45].randomElement(using: &g)!), .random(in: 0...180, using: &g)) }
                }
                l.addFilter(.blur(radius: 3))
                for _ in 0..<34 { oval(l, .random(in: 0...212, using: &g), .random(in: 230...510, using: &g), .random(in: 24...80, using: &g), .random(in: 4...12, using: &g), .white.opacity(.random(in: 0.25...0.7, using: &g)), .random(in: -28...4, using: &g)) }
            }
            ctx.fill(Path(ellipseIn: .init(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .linearGradient(Gradient(colors: [.clear, .black.opacity(0.85)]), startPoint: .init(x: 70, y: 290), endPoint: .init(x: 210, y: 480)))
        }
    }
    static var saturn: some View {
        Canvas { ctx, s in
            stars(ctx, s, 130)
            let c = CGPoint(x: 106, y: 332), r: CGFloat = 56
            func rings(_ front: Bool) {
                ctx.drawLayer { l in
                    l.translateBy(x: c.x, y: c.y); l.rotate(by: .degrees(-18))
                    l.clip(to: Path(CGRect(x: -200, y: front ? 0 : -200, width: 400, height: 200)))
                    for (k, col, w) in [(74.0, 0xB79F78, 5.0), (83, 0xE2CDA4, 9), (95, 0xCBB188, 7), (103, 0x8F7C5E, 3)] as [(CGFloat, UInt32, CGFloat)] {
                        l.stroke(Path(ellipseIn: .init(x: -k, y: -k * 0.3, width: k * 2, height: k * 0.6)), with: .color(rgb(col)), lineWidth: w)
                    }
                }
            }
            rings(false); planet(ctx, c, r, 0xF6E3B5, 0xB98E55); rings(true)
        }
    }
    static var system: some View {
        Canvas { ctx, s in
            stars(ctx, s, 110)
            let c = CGPoint(x: 106, y: 330)
            ctx.fill(Path(ellipseIn: .init(x: c.x - 46, y: c.y - 46, width: 92, height: 92)), with: .radialGradient(Gradient(colors: [rgb(0xFFF3B8), rgb(0xFFA62B).opacity(0.6), .clear]), center: c, startRadius: 6, endRadius: 46))
            for (i, p) in ([(0xB9A58A, 3.0), (0xE9C27A, 5), (0x4DA3FF, 5.5), (0xE0603A, 4), (0xD9A878, 10), (0xEBD49A, 8)] as [(UInt32, CGFloat)]).enumerated() {
                let rx = 26 + CGFloat(i) * 15, ry = rx * 1.35, a = Double(i) * 2.3 + 0.7
                ctx.stroke(Path(ellipseIn: .init(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2)), with: .color(.white.opacity(0.22)), lineWidth: 1)
                planet(ctx, .init(x: c.x + rx * cos(a), y: c.y + ry * sin(a)), p.1, p.0, p.0)
            }
        }
    }
    static func moon(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat) {
        planet(ctx, c, r, 0xF3F1E8, 0x9C998E)
        var g = SeededRandom(4)
        for _ in 0..<26 {
            let a = Double.random(in: 0...6.28, using: &g), d = r * CGFloat.random(in: 0...0.8, using: &g)
            dot(ctx, c.x + d * cos(a), c.y + d * sin(a), r * .random(in: 0.04...0.17, using: &g), .black.opacity(.random(in: 0.06...0.17, using: &g)))
        }
    }

    // MARK: Alam

    static func breathe(_ s: Style) -> some View {
        Canvas { ctx, _ in
            ctx.addFilter(.shadow(color: s.main.opacity(0.6), radius: 9))
            for k in 0..<7 {
                let d = CGFloat(88 - k * 13), n = 24 - k * 3, r = CGFloat(17 - k * 2)
                for i in 0..<max(n, 5) {
                    let a = Double(i) / Double(max(n, 5)) * 2 * .pi + Double(k) * 0.2
                    dot(ctx, 106 + d * cos(a), 260 + d * sin(a), r, (k % 2 == 0 ? s.main : s.second).opacity(0.22 + Double(k) * 0.09))
                }
            }
        }
    }
    static var jellyfish: some View {
        Canvas { ctx, s in
            ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: [rgb(0x020A1C), rgb(0x062A55)]), startPoint: .zero, endPoint: .init(x: 0, y: 520)))
            ctx.addFilter(.shadow(color: rgb(0x5CC8FF).opacity(0.8), radius: 8))
            for i in 0..<13 {
                let x = 46 + CGFloat(i) * 10
                ctx.stroke(Path { p in p.move(to: .init(x: x, y: 290)); for y in stride(from: CGFloat(290), to: 480 - abs(CGFloat(i) - 6) * 12, by: 4) { p.addLine(to: .init(x: x + 9 * sin(y / 22 + CGFloat(i) * 0.8) * (y - 290) / 120, y: y)) } }, with: .color(rgb(0x9FE3FF).opacity(0.5)), lineWidth: i % 3 == 0 ? 4 : 1.6)
            }
            let bell = Path { p in p.move(to: .init(x: 26, y: 300)); p.addCurve(to: .init(x: 186, y: 300), control1: .init(x: 26, y: 178), control2: .init(x: 186, y: 178)); p.addQuadCurve(to: .init(x: 26, y: 300), control: .init(x: 106, y: 270)) }
            ctx.fill(bell, with: .linearGradient(Gradient(colors: [rgb(0xBDEBFF), rgb(0x2F8FE0).opacity(0.75)]), startPoint: .init(x: 80, y: 206), endPoint: .init(x: 130, y: 304)))
            for i in 0..<7 { ctx.stroke(Path { $0.move(to: .init(x: 106, y: 212)); $0.addQuadCurve(to: .init(x: 40 + CGFloat(i) * 22, y: 290), control: .init(x: 66 + CGFloat(i) * 13, y: 230)) }, with: .color(.white.opacity(0.3)), lineWidth: 1.4) }
        }
    }
    static func butterfly(_ s: Style) -> some View {
        Canvas { ctx, _ in
            for side in [CGFloat(-1), 1] {
                func x(_ v: CGFloat) -> CGFloat { 106 + side * v }
                func wing(_ k: CGFloat, _ c: Color) {
                    func q(_ a: CGFloat, _ b: CGFloat, _ cy: CGFloat) -> CGPoint { .init(x: x(4 + a * k), y: cy + (b - cy) * k) }
                    ctx.fill(Path { p in p.move(to: q(0, 330, 322)); p.addCurve(to: q(84, 252, 322), control1: q(14, 270, 322), control2: q(56, 226, 322)); p.addCurve(to: q(0, 334, 322), control1: q(104, 296, 322), control2: q(50, 338, 322)) }, with: .color(c))
                    ctx.fill(Path { p in p.move(to: q(0, 336, 340)); p.addCurve(to: q(62, 408, 340), control1: q(48, 334, 340), control2: q(84, 368, 340)); p.addCurve(to: q(0, 344, 340), control1: q(38, 428, 340), control2: q(10, 384, 340)) }, with: .color(c))
                }
                wing(1, rgb(0x15161A)); wing(0.86, s.main); wing(0.58, s.second); wing(0.3, .white.opacity(0.7))
                for i in 0..<5 { dot(ctx, x(80 - CGFloat(i) * 2), 262 + CGFloat(i) * 11, 2.4, .white) }
                ctx.stroke(Path { $0.move(to: .init(x: 106, y: 304)); $0.addQuadCurve(to: .init(x: x(24), y: 258), control: .init(x: x(3), y: 270)) }, with: .color(.white.opacity(0.8)), lineWidth: 1.6)
            }
            oval(ctx, 106, 338, 9, 74, rgb(0x2B2D33)); dot(ctx, 106, 302, 6, rgb(0x2B2D33))
        }
    }
    static func flower(_ s: Style, _ c: CGPoint, _ r: CGFloat, petals n: Int = 12, flat: Bool = false) -> some View {
        Canvas { ctx, _ in
            for k in 0..<(flat ? 1 : 3) { for i in 0..<n {
                var g = ctx
                let len = r * (1 - CGFloat(k) * 0.24), w = len * (flat ? 0.4 : 0.36)
                g.translateBy(x: c.x, y: c.y); g.rotate(by: .degrees(Double(i) / Double(n) * 360 + Double(k) * 180 / Double(n)))
                let p = Path { p in p.move(to: .zero); p.addCurve(to: .init(x: 0, y: -len), control1: .init(x: -w, y: -len * 0.4), control2: .init(x: -w * 0.8, y: -len)); p.addCurve(to: .zero, control1: .init(x: w * 0.8, y: -len), control2: .init(x: w, y: -len * 0.4)) }
                g.fill(p, with: flat ? .color(s.main) : .linearGradient(Gradient(colors: [s.second, s.main]), startPoint: .zero, endPoint: .init(x: 0, y: -len)))
                if !flat { g.stroke(p, with: .color(.black.opacity(0.18)), lineWidth: 1) }
            } }
            dot(ctx, c.x, c.y, r * 0.15, flat ? s.second : rgb(0xF5B82E))
        }
    }

    // MARK: Pola

    static func kaleidoscope(_ colors: [UInt32]) -> some View {
        Canvas { ctx, s in
            ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .color(rgb(colors[0])))
            for i in 0..<12 {
                var g = ctx
                g.translateBy(x: 106, y: 260); g.rotate(by: .degrees(Double(i) * 30))
                if i % 2 == 1 { g.scaleBy(x: -1, y: 1) }
                var r = SeededRandom(17)
                for k in 0..<22 {
                    let d = CGFloat(280 - k * 12), w = d * 0.27
                    let a = CGPoint(x: .random(in: 0...w, using: &r), y: -d), b = CGPoint(x: .random(in: 0...w, using: &r), y: -d + .random(in: 16...60, using: &r)), c = CGPoint(x: .random(in: (-w * 0.2)...w, using: &r), y: -d + .random(in: 20...80, using: &r))
                    poly(g, [(a.x, a.y), (b.x, b.y), (c.x, c.y)], rgb(colors[k % colors.count]).opacity(0.85))
                    g.stroke(Path { $0.move(to: a); $0.addLine(to: c) }, with: .color(.white.opacity(0.25)), lineWidth: 0.8)
                }
                g.fill(Path(ellipseIn: .init(x: -13, y: -84, width: 26, height: 52)), with: .linearGradient(Gradient(colors: [rgb(colors[1]), rgb(colors[2])]), startPoint: .init(x: 0, y: -84), endPoint: .init(x: 0, y: -32)))
            }
        }
    }
    static func rays(_ s: Style) -> some View {
        Canvas { ctx, z in
            ctx.fill(Path(CGRect(origin: .zero, size: z)), with: .color(rgb(0x0B0D12)))
            for i in 0..<120 {
                let a = Double(i) * .pi / 60, b = a + .pi / 130, l = 0.5 + 0.5 * sin(a * 2 + 0.8)
                poly(ctx, [(106, 260), (106 + 300 * cos(a), 260 + 300 * sin(a)), (106 + 300 * cos(b), 260 + 300 * sin(b))], (i % 2 == 0 ? s.main : s.second).opacity(0.22 + 0.7 * l))
            }
            ctx.fill(Path(CGRect(origin: .zero, size: z)), with: .radialGradient(Gradient(colors: [.black.opacity(0.75), .clear]), center: .init(x: 106, y: 260), startRadius: 0, endRadius: 150))
        }
    }
    static var fan: some View {
        Canvas { ctx, _ in
            let c: [UInt32] = [0xF7C6D9, 0xF0527A, 0xFF8A5C, 0xF9E45B, 0xB8F56A, 0x57D9A3, 0x6FC3FF, 0x3A63E0, 0x5B2E91, 0xE8E3F5, 0x6B4632, 0xB9D8F2]
            for i in 0..<12 {
                let a = Double(i) * 30 - 90
                let p = Path { p in p.move(to: .init(x: 106, y: 260)); p.addArc(center: .init(x: 106, y: 260), radius: 300, startAngle: .degrees(a), endAngle: .degrees(a + 30.4), clockwise: false); p.closeSubpath() }
                ctx.fill(p, with: .conicGradient(Gradient(stops: [.init(color: rgb(c[i]), location: 0), .init(color: .white, location: 0.045), .init(color: rgb(c[(i + 1) % 12]), location: 0.085), .init(color: rgb(c[i]), location: 1)]), center: .init(x: 106, y: 260), angle: .degrees(a)))
            }
        }
    }
    static var threads: some View {
        Canvas { ctx, z in
            ctx.fill(Path(CGRect(origin: .zero, size: z)), with: .color(rgb(0xFAFAF7)))
            let c: [UInt32] = [0xE0483E, 0x6B4632, 0x241B1B, 0x4A2A7A, 0x3B7ACB, 0xA9CBF2, 0x74CFA5, 0xF6D44A, 0xF4B3B5, 0xEDAA3C, 0xDD4A3B, 0x6B4632, 0x2B1F1F, 0x4A2A7A, 0x3B7ACB]
            for (i, v) in c.enumerated() {
                let x = 10 + CGFloat(i) * 13.7
                let w = { (y: CGFloat) -> CGFloat in 0.8 + 5.4 * pow(max(0, sin(y / 38 + CGFloat(i) * 1.7) * sin(y / 91 + CGFloat(i) * 0.6 + 1)), 0.7) }
                ctx.fill(Path { p in
                    p.move(to: .init(x: x, y: 0))
                    for y in stride(from: CGFloat(0), through: 520, by: 4) { p.addLine(to: .init(x: x + w(y), y: y)) }
                    for y in stride(from: CGFloat(520), through: 0, by: -4) { p.addLine(to: .init(x: x - w(y), y: y)) }
                }, with: .color(rgb(v)))
            }
        }
    }
    static var woven: some View {
        Canvas { ctx, _ in
            let c: [UInt32] = [0xE0483E, 0xF08A4B, 0xF6CF45, 0x63C295, 0x3B72C4, 0x45236F, 0x241818, 0x6B4632, 0xA9C6F5, 0xF6CDD0, 0xFFFFFF]
            for i in 0..<40 {
                let y = -190 + CGFloat(i) * 21
                ctx.stroke(Path { $0.move(to: .init(x: -10, y: y + 170)); $0.addCurve(to: .init(x: 222, y: y), control1: .init(x: 60, y: y + 150), control2: .init(x: 140, y: y + 40)) }, with: .color(rgb(c[i % 11])), lineWidth: 19)
            }
        }
    }
    static var confetti: some View {
        Canvas { ctx, z in
            ctx.fill(Path(CGRect(origin: .zero, size: z)), with: .color(.white))
            var g = SeededRandom(12)
            for i in 0..<120 {
                let a = Double(i) / 120 * 2 * .pi, e = Dial(shape: .pill).edge(a, .init(x: 106, y: 260), 106, .random(in: 4...34, using: &g))
                var l = ctx
                l.translateBy(x: e.x, y: e.y); l.rotate(by: .degrees(.random(in: 0...180, using: &g)))
                l.fill(Path(roundedRect: .init(x: -14, y: -4.5, width: 28, height: 9), cornerRadius: 4.5), with: .color(rainbow[i / 20]))
            }
        }
    }
    static func patches(_ colors: [UInt32], seed: Int) -> some View {
        Canvas { ctx, _ in
            var g = SeededRandom(seed)
            for y in 0..<8 { for x in 0..<4 {
                let r = CGRect(x: CGFloat(x) * 53, y: CGFloat(y) * 65, width: 53.5, height: 65.5)
                let a = rgb(colors.randomElement(using: &g)!), b = rgb(colors.randomElement(using: &g)!)
                ctx.fill(Path(r), with: .color(a))
                switch Int.random(in: 0..<4, using: &g) {
                case 0: poly(ctx, [(r.minX, r.minY), (r.maxX, r.minY), (r.minX, r.maxY)], b)
                case 1: poly(ctx, [(r.maxX, r.maxY), (r.maxX, r.minY), (r.minX, r.maxY)], b)
                case 2: ctx.fill(Path { $0.move(to: .init(x: r.minX, y: r.maxY)); $0.addArc(center: .init(x: r.minX, y: r.maxY), radius: 53, startAngle: .degrees(-90), endAngle: .zero, clockwise: false); $0.closeSubpath() }, with: .color(b))
                default: break
                }
            } }
        }
    }
    static func ribbons(_ colors: [UInt32]) -> some View {
        Canvas { ctx, _ in
            for i in 0..<22 {
                let k = CGFloat(i) * 4.2
                ctx.stroke(Path { p in p.move(to: .init(x: -20 + k, y: 520)); p.addCurve(to: .init(x: 120 + k * 0.5, y: 120), control1: .init(x: 50 + k, y: 380), control2: .init(x: 60 + k, y: 150)); p.addCurve(to: .init(x: 90 + k * 0.4, y: 440 - k), control1: .init(x: 230 + k * 0.4, y: 70 + k), control2: .init(x: 220 - k * 0.3, y: 470)); p.addCurve(to: .init(x: 230, y: 20 + k), control1: .init(x: 0, y: 380), control2: .init(x: 90, y: 60 + k)) }, with: .color(rgb(colors[i % colors.count])), lineWidth: 2.6)
            }
        }
    }
    static func liquid(_ s: Style) -> some View {
        Canvas { ctx, z in
            ctx.fill(Path(CGRect(origin: .zero, size: z)), with: .linearGradient(Gradient(colors: [s.main, s.second]), startPoint: .zero, endPoint: .init(x: 212, y: 520)))
            ctx.addFilter(.blur(radius: 26))
            var g = SeededRandom(44)
            for i in 0..<9 { oval(ctx, .random(in: 0...212, using: &g), CGFloat(i) * 62, .random(in: 90...190, using: &g), .random(in: 60...130, using: &g), [Color.white.opacity(0.45), s.second, s.main, .black.opacity(0.25)][i % 4], .random(in: 0...90, using: &g)) }
        }
    }
    static func globe(_ c: Color) -> some View {
        Canvas { ctx, _ in
            for i in 0..<13 {
                let k = 100 * cos(Double(i) * .pi / 12)
                ctx.stroke(Path(ellipseIn: .init(x: 106 - abs(k), y: 160, width: abs(k) * 2, height: 200)), with: .color(c), lineWidth: 0.8)
                let y = 260 - 100 * cos(Double(i) * .pi / 12), w = 100 * sin(Double(i) * .pi / 12)
                ctx.stroke(Path(ellipseIn: .init(x: 106 - w, y: y - w * 0.16, width: w * 2, height: w * 0.32)), with: .color(c), lineWidth: 0.8)
            }
        }
    }
    static var party: some View {
        Canvas { ctx, _ in
            var g = SeededRandom(8)
            for i in 0..<70 {
                let x = CGFloat.random(in: 4...208, using: &g), y = CGFloat.random(in: 16...504, using: &g), c = rgb([0xFF5A4F, 0x4D63F0, 0xF7B733, 0x6FE36B, 0xE05CC0][i % 5]), t = Double.random(in: 0...90, using: &g)
                var l = ctx
                l.translateBy(x: x, y: y); l.rotate(by: .degrees(t))
                switch i % 4 {
                case 0: l.fill(Path(CGRect(x: -5, y: -5, width: 10, height: 10)), with: .color(c))
                case 1: l.fill(Path(ellipseIn: .init(x: -5, y: -5, width: 10, height: 10)), with: .color(c))
                case 2: poly(l, [(0, -7), (6, 5), (-6, 5)], c)
                default: l.stroke(Path { p in p.move(to: .init(x: -10, y: 0)); p.addCurve(to: .init(x: 10, y: 0), control1: .init(x: -3, y: -14), control2: .init(x: 3, y: 14)) }, with: .color(c), style: .init(lineWidth: 3.4, lineCap: .round))
                }
            }
        }
    }

    // MARK: Tokoh buatan sendiri

    static var portrait: some View {
        Canvas { ctx, z in
            ctx.fill(Path(CGRect(origin: .zero, size: z)), with: .color(rgb(0x4F7A78)))
            oval(ctx, 106, 540, 250, 200, rgb(0xC8553D))
            ctx.fill(Path(roundedRect: .init(x: 78, y: 360, width: 56, height: 110), cornerRadius: 24), with: .color(rgb(0xD99A74)))
            ctx.fill(Path(roundedRect: .init(x: 34, y: 150, width: 150, height: 250), cornerRadius: 72), with: .color(rgb(0xEDB48C)))
            ctx.fill(Path { p in p.move(to: .init(x: 24, y: 300)); p.addCurve(to: .init(x: 120, y: 122), control1: .init(x: 6, y: 170), control2: .init(x: 60, y: 118)); p.addCurve(to: .init(x: 196, y: 214), control1: .init(x: 190, y: 126), control2: .init(x: 206, y: 170)); p.addCurve(to: .init(x: 58, y: 220), control1: .init(x: 150, y: 188), control2: .init(x: 96, y: 236)); p.addCurve(to: .init(x: 24, y: 300), control1: .init(x: 52, y: 260), control2: .init(x: 50, y: 300)) }, with: .color(rgb(0x2E2A3A)))
            ctx.stroke(Path { $0.move(to: .init(x: 92, y: 346)); $0.addQuadCurve(to: .init(x: 134, y: 342), control: .init(x: 114, y: 360)) }, with: .color(rgb(0x6A3B2B)), style: .init(lineWidth: 4, lineCap: .round))
            ctx.stroke(Path { $0.move(to: .init(x: 116, y: 282)); $0.addLine(to: .init(x: 122, y: 316)); $0.addLine(to: .init(x: 108, y: 318)) }, with: .color(rgb(0xB9744F)), style: .init(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
        }
    }
    enum Pet { case cat, panda, dog, unicorn, fox }
    static func pet(_ p: Pet) -> some View {
        Canvas { ctx, z in
            let (bg, fur, inner): (UInt32, UInt32, UInt32) = switch p { case .cat: (0x3B2A6B, 0xF2A65A, 0xFFD9B0); case .panda: (0x1F5C4A, 0xF7F7F5, 0x1C1D20); case .dog: (0x245A8D, 0xC98B55, 0x7A4A28); case .unicorn: (0x5A3FB8, 0xF8F6FF, 0xF7A8D0); case .fox: (0x17414A, 0xE8702F, 0xFFF3E2) }
            ctx.fill(Path(CGRect(origin: .zero, size: z)), with: .radialGradient(Gradient(colors: [rgb(bg), .black]), center: .init(x: 106, y: 360), startRadius: 20, endRadius: 250))
            let f = rgb(fur), n = rgb(inner), ink = rgb(0x1C1D20)
            for s in [CGFloat(-1), 1] {
                switch p {
                case .cat, .fox, .unicorn:
                    poly(ctx, [(106 + s * 70, 252), (106 + s * 74, 336), (106 + s * 18, 296)], f); poly(ctx, [(106 + s * 62, 272), (106 + s * 64, 318), (106 + s * 34, 298)], n)
                case .panda: dot(ctx, 106 + s * 58, 296, 25, ink)
                case .dog: oval(ctx, 106 + s * 74, 354, 40, 96, n, Double(s) * 10)
                }
            }
            oval(ctx, 106, 362, 156, 140, f)
            if p == .fox { oval(ctx, 66, 392, 64, 66, n); oval(ctx, 146, 392, 64, 66, n) }
            for s in [CGFloat(-1), 1] {
                if p == .panda { oval(ctx, 106 + s * 34, 352, 38, 46, ink, Double(s) * 24) }
                dot(ctx, 106 + s * 33, 352, 11, p == .panda ? .white : ink); dot(ctx, 106 + s * 33 + 3, 348, 4, p == .panda ? ink : .white)
                if p != .fox { oval(ctx, 106 + s * 54, 386, 22, 12, rgb(0xFF7F8F).opacity(0.45)) }
                if p == .cat { for k in -1...1 { ctx.stroke(Path { $0.move(to: .init(x: 106 + s * 38, y: 388 + CGFloat(k) * 6)); $0.addLine(to: .init(x: 106 + s * 86, y: 384 + CGFloat(k) * 12)) }, with: .color(.white.opacity(0.8)), lineWidth: 1.6) } }
            }
            if p == .dog { oval(ctx, 106, 394, 66, 48, rgb(0xF6E2C8)) }
            if p == .unicorn {
                oval(ctx, 106, 404, 78, 50, n)
                poly(ctx, [(106, 214), (120, 300), (92, 300)], rgb(0xFFD25E)); for k in 0..<4 { ctx.stroke(Path { $0.move(to: .init(x: 96 + CGFloat(3 - k), y: 288 - CGFloat(k) * 17)); $0.addLine(to: .init(x: 116 - CGFloat(k) * 2, y: 280 - CGFloat(k) * 17)) }, with: .color(rgb(0xE9559B)), lineWidth: 3) }
                for (i, c) in [0xFF6FA8, 0xA66BFF, 0x5CC8FF].enumerated() { oval(ctx, 62 - CGFloat(i) * 9, 306 + CGFloat(i) * 22, 26, 54, rgb(UInt32(c)), 34) }
            }
            oval(ctx, 106, 382, 20, 13, p == .cat ? rgb(0xE9657B) : ink)
            ctx.stroke(Path { $0.move(to: .init(x: 90, y: 398)); $0.addQuadCurve(to: .init(x: 106, y: 398), control: .init(x: 98, y: 409)); $0.addQuadCurve(to: .init(x: 122, y: 398), control: .init(x: 114, y: 409)) }, with: .color(ink), style: .init(lineWidth: 3, lineCap: .round))
        }
    }
}
