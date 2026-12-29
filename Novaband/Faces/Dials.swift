import SwiftUI

/// Resep satu jam analog.
struct Dial {
    enum Shape { case round, pill }
    enum Marks { case baton, slim, dots, rail, diver, minutes, none }
    enum Numerals { case none, roman, arabic, quarters, romanQuarters, field, california }
    enum Hand { case baton, sword, dauphine, leaf, sport, pencil, thin }
    enum Info { case date, stats, minimal, chrono, bare }

    var shape = Shape.round
    /// Latar seluruh layar dan piringan, dari tengah ke tepi.
    var back: [Color] = [.black, .black]
    var plate: [Color] = [Color(white: 0.12), .black]
    var ring: Color?
    var ink = Color.white
    var marks = Marks.baton
    var numerals = Numerals.none
    var font = Look.Face.system
    var numberSize: CGFloat = 22
    var hand = Hand.baton
    var hands = Color.white
    var second: Color?
    var info = Info.date
    /// Warna tulisan di luar piringan.
    var text = Color.white
    /// Angka diputar mengikuti lingkaran.
    var turned = false
    /// Cincin luar berwarna dengan tulisan berjarak sama, mulai dari atas.
    var bezel: [Color] = []
    var bezelText: [String] = []
    var bezelInk = Color.white
    /// Isi tambahan di antara piringan dan jarum.
    var inside: ((inout FaceBuilder, Style) -> Void)?

    func draw(_ b: inout FaceBuilder, _ s: Style) {
        let c = Band.middle, r: CGFloat = shape == .pill ? 104 : bezel.isEmpty ? 99 : 78
        let ink = s.custom ? .white : ink, hands = s.custom ? .white : hands, text = s.custom ? .white : text
        b.back(RadialGradient(colors: back, center: .center, startRadius: 0, endRadius: 280))
        if shape == .round {
            b.put(Circle().fill(s.custom ? AnyShapeStyle(.black.opacity(0.4)) : AnyShapeStyle(RadialGradient(colors: plate, center: .center, startRadius: 0, endRadius: r)))
                .overlay { if let ring { Circle().strokeBorder(LinearGradient(colors: [ring, ring.opacity(0.45), ring], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 5) } }
                .frame(width: r * 2, height: r * 2), c.x, c.y)
        }
        if !bezel.isEmpty {
            b.art(Canvas { ctx, _ in
                let k = 360.0 / Double(bezel.count)
                for (i, col) in bezel.enumerated() {
                    // Bagian pertama berpusat di atas.
                    let p = Path { $0.addArc(center: c, radius: 89, startAngle: .degrees(-90 - k / 2 + Double(i) * k - 0.3), endAngle: .degrees(-90 + k / 2 + Double(i) * k + 0.3), clockwise: false) }
                    ctx.stroke(p, with: .color(col), lineWidth: 20)
                }
                for (i, t) in bezelText.enumerated() {
                    let a = Double(i) / Double(bezelText.count) * 2 * .pi, e = CGPoint(x: c.x + 89 * sin(a), y: c.y - 89 * cos(a))
                    if t == "v" {
                        ctx.fill(Path { $0.addLines([.init(x: e.x - 8, y: e.y - 6), .init(x: e.x + 8, y: e.y - 6), .init(x: e.x, y: e.y + 7)]); $0.closeSubpath() }, with: .color(bezelInk))
                    } else if t == "|" {
                        ctx.stroke(Path { $0.move(to: .init(x: c.x + 84 * sin(a), y: c.y - 84 * cos(a))); $0.addLine(to: .init(x: c.x + 94 * sin(a), y: c.y - 94 * cos(a))) }, with: .color(bezelInk), lineWidth: 2)
                    } else { Pen.text(ctx, t, Look(11, bezelInk, .rounded, .bold), e, angle: a) }
                }
            })
        }
        b.art(Canvas { ctx, _ in self.scale(ctx, c, ring == nil ? r : r - 6, ink, s) })
        inside?(&b, s)
        extras(&b, s, ink, text)
        let k: CGFloat = 200, m: CGFloat = bezel.isEmpty ? 1 : 0.8
        b.hand(.hour, c, k, HandArt(style: hand, kind: .hour, color: hands, lume: s.main, reach: (numerals == .none ? 56 : 50) * m))
        b.hand(.minute, c, k, HandArt(style: hand, kind: .minute, color: hands, lume: s.main, reach: 84 * m))
        if let second { b.hand(.second, c, k, HandArt(style: hand, kind: .second, color: s.custom ? s.main : second, lume: s.main, reach: 90 * m)) }
    }

    private func extras(_ b: inout FaceBuilder, _ s: Style, _ ink: Color, _ text: Color) {
        let small = Look(19, text, .rounded, .semibold)
        switch (shape, info) {
        case (_, .bare): break
        case (.round, .minimal): b.date(Look(20, text, font == .system ? .rounded : font, .semibold), 100, 398, s.main)
        case (.round, .date):
            b.date(Look(24, text, .rounded, .bold), 98, 96, s.main)
            b.stat(.steps, "figure.walk", s.main, 392, small)
            b.stat(.heart, "heart.fill", s.main, 424, small)
        case (.round, .stats):
            b.num(.day, Look(52, text, font, .bold), 2, 106, 62)
            b.names(.weekday, FaceBuilder.longDays, from: 0, Look(18, s.main, .system, .semibold), 106, 114)
            b.stack(.steps, "figure.walk", s.main, 68, 386, Look(17, text, .rounded, .semibold))
            b.stack(.heart, "heart.fill", s.main, 144, 386, Look(17, text, .rounded, .semibold))
            b.stat(.battery, "bolt.fill", s.main, 440, Look(17, text, .rounded, .semibold), digits: 3)
        case (.round, .chrono):
            // Dua meteran kecil di dalam piringan.
            for (src, icon, x, lo, hi) in [(Source.heart, "heart.fill", CGFloat(62), 40.0, 180.0), (.stepGoal, "figure.walk", 150, 0, 100)] {
                b.gauge(src, lo, hi, steps: 30, x, 260, 56, 56) { SubDial(value: $0, ink: ink, tint: s.main) }
                b.icon(icon, x, 250, 10, s.main)
            }
            b.num(.heart, Look(13, ink, .rounded, .bold), 3, 62, 262)
            b.num(.steps, Look(12, ink, .rounded, .bold), 5, 150, 262)
            b.date(Look(24, text, .rounded, .bold), 98, 96, s.main)
            b.stat(.kcal, "flame.fill", s.main, 392, small)
            b.stat(.battery, "bolt.fill", s.main, 424, small, digits: 3)
        case (.pill, .minimal): b.date(Look(17, ink, font == .system ? .rounded : font, .semibold), 100, 372, s.main)
        case (.pill, _):
            b.date(Look(18, ink, .rounded, .semibold), 100, 138, s.main)
            b.stat(.steps, "figure.walk", s.main, 366, Look(18, ink, .rounded, .semibold))
            b.stat(.heart, "heart.fill", s.main, 394, Look(18, ink, .rounded, .semibold))
        }
    }

    /// Titik di tepi piringan pada sudut tertentu (0 = atas).
    func edge(_ a: Double, _ c: CGPoint, _ r: CGFloat, _ inset: CGFloat) -> CGPoint {
        let sx = CGFloat(sin(a)), sy = CGFloat(-cos(a)), q = r - inset
        if shape == .round { return .init(x: c.x + sx * q, y: c.y + sy * q) }
        let half: CGFloat = 154 // jarak pusat ke pusat lengkungan kapsul
        if abs(sx) > 0.0001, abs(sy / sx) * q <= half { let t = q / abs(sx); return .init(x: c.x + sx * t, y: c.y + sy * t) }
        // Perpotongan sinar dengan lingkaran ujung kapsul.
        let m = abs(sy) * half, t = m + (m * m - half * half + q * q).squareRoot()
        return .init(x: c.x + sx * t, y: c.y + sy * t)
    }

    private func scale(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ ink: Color, _ s: Style) {
        func tick(_ i: Int, _ from: CGFloat, _ to: CGFloat, _ w: CGFloat, _ color: Color, cap: CGLineCap = .butt) {
            let a = Double(i) * .pi / 30
            ctx.stroke(Path { $0.move(to: edge(a, c, r, from)); $0.addLine(to: edge(a, c, r, to)) }, with: .color(color), style: .init(lineWidth: w, lineCap: cap))
        }
        let wide = numerals == .none
        switch marks {
        case .baton: for i in 0..<60 { i % 5 == 0 ? tick(i, 4, wide ? 20 : 11, i % 15 == 0 ? 5 : 3.5, ink) : tick(i, 4, 8, 1.2, ink.opacity(0.55)) }
        case .slim: for i in stride(from: 0, to: 60, by: 5) { tick(i, 5, wide ? 19 : 11, 1.6, ink) }
        case .minutes: for i in 0..<60 { tick(i, 3, i % 5 == 0 ? 13 : 9, i % 5 == 0 ? 3 : 1.4, ink.opacity(i % 5 == 0 ? 1 : 0.7)) }
        case .rail:
            for q in [CGFloat(4), 11] {
                var p = Path()
                for i in 0...240 { let e = edge(Double(i) * .pi / 120, c, r, q); i == 0 ? p.move(to: e) : p.addLine(to: e) }
                ctx.stroke(p, with: .color(ink), lineWidth: 1.1)
            }
            for i in 0..<60 { tick(i, 4, 11, i % 5 == 0 ? 3 : 1, ink) }
        case .dots:
            for i in 0..<60 {
                let e = edge(Double(i) * .pi / 30, c, r, 9), d: CGFloat = i % 5 == 0 ? 7 : 2
                ctx.fill(Path(ellipseIn: .init(x: e.x - d / 2, y: e.y - d / 2, width: d, height: d)), with: .color(i % 15 == 0 ? s.main : ink.opacity(i % 5 == 0 ? 1 : 0.5)))
            }
        case .diver:
            for i in 0..<60 where i % 5 != 0 { tick(i, 3, 7, 1.4, ink.opacity(0.7)) }
            for i in stride(from: 0, to: 60, by: 5) {
                let e = edge(Double(i) * .pi / 30, c, r, 17)
                if i == 0 {
                    let p = Path { $0.addLines([.init(x: e.x - 9, y: e.y - 8), .init(x: e.x + 9, y: e.y - 8), .init(x: e.x, y: e.y + 10)]); $0.closeSubpath() }
                    ctx.fill(p, with: .color(ink))
                } else if i % 15 == 0 { tick(i, 8, 27, 7, ink) }
                else { ctx.fill(Path(ellipseIn: .init(x: e.x - 6.5, y: e.y - 6.5, width: 13, height: 13)), with: .color(ink)) }
            }
        case .none: break
        }
        let roman = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
        for h in 0..<12 {
            let t: String
            switch numerals {
            case .none: continue
            case .roman: t = roman[h]
            case .romanQuarters: if h % 3 != 0 { continue }; t = roman[h]
            case .quarters: if h % 3 != 0 { continue }; t = h == 0 ? "12" : "\(h)"
            case .arabic, .field: t = h == 0 ? "12" : "\(h)"
            case .california:
                // Atas Romawi, bawah Arab; penanda di 12, 3, 6, dan 9.
                if h % 3 == 0 {
                    let e = edge(Double(h) * .pi / 6, c, r, 26)
                    if h == 0 { ctx.fill(Path { $0.addLines([.init(x: e.x - 11, y: e.y - 10), .init(x: e.x + 11, y: e.y - 10), .init(x: e.x, y: e.y + 12)]); $0.closeSubpath() }, with: .color(ink)) }
                    else { ctx.fill(Path(roundedRect: .init(x: e.x - 11, y: e.y - 3, width: 22, height: 6), cornerRadius: 3), with: .color(ink)) }
                    continue
                }
                t = (4...8).contains(h) ? "\(h)" : roman[h]
            }
            let look = Look(numberSize, ink, font, .semibold), f = look.font, a = Double(h) * .pi / 6
            let (p, w) = Look.outline(t, f), cap = look.capHeight
            let e = edge(a, c, r, (marks == .none ? 8 : 15) + cap * 0.8 + 2)
            if turned { Pen.text(ctx, t, look, e, angle: a) } else { ctx.fill(p.offsetBy(dx: e.x - w / 2, dy: e.y + cap / 2), with: .color(ink)) }
            if numerals == .field {
                let l = Look(9, ink, font, .medium), (q, qw) = Look.outline("\(h + 12)", l.font), i = edge(a, c, r, 44)
                ctx.fill(q.offsetBy(dx: i.x - qw / 2, dy: i.y + 3), with: .color(s.main))
            }
        }
    }
}

struct SubDial: View {
    let value: Double
    let ink: Color, tint: Color

    var body: some View {
        ZStack {
            Circle().fill(ink.opacity(0.08))
            Circle().stroke(ink.opacity(0.25), lineWidth: 3).padding(2)
            Circle().trim(from: 0, to: max(value, 0.001)).stroke(tint, style: .init(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)).padding(2)
        }
    }
}

/// Jarum menghadap ke atas pada kanvas persegi; pusat putar di tengah.
struct HandArt: View {
    let style: Dial.Hand
    let kind: HandKind
    let color: Color, lume: Color
    let reach: CGFloat

    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height / 2), top = c.y - reach
            func shape(_ pts: [(CGFloat, CGFloat)]) -> Path {
                Path { p in p.addLines(pts.map { .init(x: c.x + $0.0, y: $0.1) }); p.closeSubpath() }
            }
            func bar(_ w: CGFloat, _ from: CGFloat, _ to: CGFloat) -> Path { Path(roundedRect: .init(x: c.x - w / 2, y: to, width: w, height: from - to), cornerRadius: w / 2) }
            func dot(_ r: CGFloat, _ col: Color) { ctx.fill(Path(ellipseIn: .init(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(col)) }
            if kind == .second {
                ctx.fill(bar(2, c.y + 22, top), with: .color(color))
                ctx.fill(bar(5, c.y + 24, c.y + 10), with: .color(color))
                dot(4.5, color); dot(1.6, .black.opacity(0.6))
                return
            }
            let hour = kind == .hour
            let body: Path
            switch style {
            case .baton: body = bar(hour ? 8 : 6, c.y + 10, top)
            case .thin: body = bar(hour ? 4 : 3, c.y + 12, top)
            case .pencil: body = shape([(-4, c.y + 8), (-4, top + 14), (0, top), (4, top + 14), (4, c.y + 8)].map { (hour ? $0.0 * 1.3 : $0.0, $0.1) })
            case .sword: body = shape([(-2.5, c.y + 8), (-(hour ? 7 : 5), top + 20), (0, top), (hour ? 7 : 5, top + 20), (2.5, c.y + 8)])
            case .dauphine: body = shape([(0, c.y + 16), (hour ? 8 : 6, c.y), (0, top), (-(hour ? 8 : 6), c.y)])
            case .leaf:
                let w: CGFloat = hour ? 9 : 7, mid = c.y - reach * 0.5
                body = Path { p in
                    p.move(to: .init(x: c.x, y: c.y + 10))
                    p.addQuadCurve(to: .init(x: c.x, y: top), control: .init(x: c.x + w, y: mid))
                    p.addQuadCurve(to: .init(x: c.x, y: c.y + 10), control: .init(x: c.x - w, y: mid))
                }
            case .sport:
                var p = bar(3.5, c.y + 4, c.y - 20); p.addPath(bar(hour ? 11 : 9, c.y - 14, top)); body = p
            }
            ctx.drawLayer { l in l.addFilter(.shadow(color: .black.opacity(0.45), radius: 2, y: 1)); l.fill(body, with: .color(color)) }
            switch style {
            case .sport: ctx.fill(bar(hour ? 5 : 4, c.y - 18, top + 4), with: .color(lume.opacity(0.9)))
            case .dauphine, .sword: ctx.fill(body.intersection(Path(CGRect(x: c.x, y: 0, width: 40, height: s.height))), with: .color(.black.opacity(0.22)))
            default: break
            }
            dot(hour ? 7 : 6, color)
            if !hour { dot(2.5, lume) }
        }
    }
}
