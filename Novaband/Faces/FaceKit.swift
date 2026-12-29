import CoreText
import SwiftUI
#if canImport(UIKit)
import UIKit
typealias PFont = UIFont
typealias PFontDescriptor = UIFontDescriptor
#else
import AppKit
typealias PFont = NSFont
typealias PFontDescriptor = NSFontDescriptor
#endif

/// Layar Xiaomi Smart Band 10.
enum Band {
    static let size = CGSize(width: 212, height: 520)
    static let corner: CGFloat = 106
    static let middle = CGPoint(x: 106, y: 260)
}

// MARK: Huruf

/// Huruf digambar dari garis luarnya, jadi `y` selalu berarti puncak angka dan hasil di jam sama dengan pratinjau.
struct Look {
    enum Kind: Equatable { case plain, outline(CGFloat), segment, card(Color), glow }
    enum Face: Equatable { case system, rounded, serif, mono, condensed, wide, named(String) }

    var size: CGFloat
    var face = Face.system
    var weight = PFont.Weight.bold
    var colors: [Color] = [.white]
    var kind = Kind.plain
    var gap = 0
    /// Huruf ditarik ke atas; 1 = bentuk asli.
    var stretch: CGFloat = 1

    init(_ size: CGFloat, _ color: Color = .white, _ face: Face = .system, _ weight: PFont.Weight = .bold, kind: Kind = .plain, gap: Int = 0) {
        self.size = size; self.face = face; self.weight = weight; colors = [color]; self.kind = kind; self.gap = gap
    }
    func fill(_ c: Color...) -> Look { var l = self; l.colors = c; return l }
    func tall(_ k: CGFloat) -> Look { var l = self; l.stretch = k; return l }

    /// Ukuran huruf dicari supaya sejumlah angka pas selebar `width`.
    func fit(_ digits: Int, width: CGFloat) -> Look {
        var l = self
        let w = CGFloat(digits) * cell.width + CGFloat((digits - 1) * gap)
        l.size = size * width / w
        while CGFloat(digits) * l.cell.width + CGFloat((digits - 1) * gap) > width { l.size -= 0.5 }
        return l
    }

    var font: CTFont {
        let base: PFont
        switch face {
        case .system: base = .systemFont(ofSize: size, weight: weight)
        case .condensed: base = .systemFont(ofSize: size, weight: weight, width: .condensed)
        case .wide: base = .systemFont(ofSize: size, weight: weight, width: .expanded)
        case .rounded: base = designed(.rounded)
        case .serif: base = designed(.serif)
        case .mono: base = designed(.monospaced)
        case .named(let n): return CTFontCreateWithName(n as CFString, size, nil)
        }
        return base as CTFont
    }
    private func designed(_ d: PFontDescriptor.SystemDesign) -> PFont {
        let f = PFont.systemFont(ofSize: size, weight: weight)
        guard let x = f.fontDescriptor.withDesign(d) else { return f }
        #if canImport(UIKit)
        return PFont(descriptor: x, size: size)
        #else
        return PFont(descriptor: x, size: size) ?? f
        #endif
    }

    /// Ruang kosong di sekeliling angka supaya tepi, pendar, dan garis luar tidak terpotong.
    var pad: CGFloat {
        switch kind {
        case .plain: max(1, size * 0.03)
        case .outline(let w): w + 1
        case .segment: 1
        case .card: size * 0.16
        case .glow: size * 0.14
        }
    }
    var capHeight: CGFloat { kind == .segment ? size * 0.9 : CTFontGetCapHeight(font) * stretch }
    var cell: CGSize {
        if kind == .segment { return CGSize(width: (size * 0.52).rounded(.up), height: (size * 0.9 + 2).rounded(.up)) }
        let f = font
        let w = "0123456789".map { Self.outline(String($0), f).width }.max() ?? size
        let extra: CGFloat = switch kind { case .card: size * 0.12; case .outline(let o): o; default: 0 }
        return CGSize(width: (w + extra).rounded(.up), height: (capHeight + pad * 2).rounded(.up))
    }

    static func outline(_ s: String, _ font: CTFont) -> (path: Path, width: CGFloat) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
        let out = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let n = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: n), pos = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
            let attr = CTRunGetAttributes(run) as NSDictionary
            let f = attr[kCTFontAttributeName as String] as! CTFont
            for i in 0..<n {
                if let p = CTFontCreatePathForGlyph(f, glyphs[i], nil) {
                    out.addPath(p, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: pos[i].x, ty: -pos[i].y))
                }
            }
        }
        return (Path(out), CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
    }
}

/// Teks atau satu angka di dalam kotak berukuran tetap.
struct Glyphs: View {
    let text: String
    let look: Look
    let box: CGSize
    var align = HorizontalAlignment.center

    var body: some View {
        Canvas { ctx, s in
            let pad = look.pad, cap = look.capHeight
            let paint = GraphicsContext.Shading.linearGradient(Gradient(colors: look.colors.count > 1 ? look.colors : [look.colors[0], look.colors[0]]),
                                                               startPoint: .init(x: 0, y: pad), endPoint: .init(x: 0, y: pad + cap))
            if look.kind == .segment {
                let (on, off) = Self.segments(text, in: CGRect(x: 1, y: 1, width: s.width - 2, height: s.height - 2))
                ctx.fill(off, with: .color(look.colors[0].opacity(0.09)))
                ctx.fill(on, with: paint)
                return
            }
            let (raw, w) = Look.outline(text, look.font)
            let x = align == .leading ? pad : align == .trailing ? s.width - w - pad : (s.width - w) / 2
            let p = raw.applying(.init(scaleX: 1, y: look.stretch)).offsetBy(dx: x, dy: pad + cap)
            switch look.kind {
            case .card(let c):
                let r = CGRect(origin: .zero, size: s).insetBy(dx: 1, dy: 0)
                ctx.fill(Path(roundedRect: r, cornerRadius: look.size * 0.1), with: .linearGradient(Gradient(colors: [c, c.opacity(0.78)]), startPoint: .zero, endPoint: .init(x: 0, y: s.height)))
                ctx.fill(p, with: paint)
                ctx.fill(Path(CGRect(x: 0, y: s.height / 2 - 1, width: s.width, height: 2)), with: .color(.black.opacity(0.55)))
            case .outline(let lw):
                ctx.stroke(p, with: paint, style: .init(lineWidth: lw, lineJoin: .round))
            case .glow:
                ctx.drawLayer { l in l.addFilter(.blur(radius: look.size * 0.07)); l.fill(p, with: .color(look.colors[0].opacity(0.8))) }
                ctx.fill(p, with: paint)
            default:
                ctx.fill(p, with: paint)
            }
        }
        .frame(width: box.width, height: box.height)
    }

    /// Angka tujuh ruas seperti jam LCD.
    private static func segments(_ t: String, in r: CGRect) -> (Path, Path) {
        let map: [Character: String] = ["0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g"]
        let k = r.width * 0.19, g = k * 0.12, m = r.midY
        func h(_ y: CGFloat) -> Path {
            Path { p in p.addLines([.init(x: r.minX + g + k / 2, y: y), .init(x: r.minX + k, y: y - k / 2), .init(x: r.maxX - k, y: y - k / 2), .init(x: r.maxX - g - k / 2, y: y), .init(x: r.maxX - k, y: y + k / 2), .init(x: r.minX + k, y: y + k / 2)]); p.closeSubpath() }
        }
        func v(_ x: CGFloat, _ a: CGFloat, _ b: CGFloat) -> Path {
            Path { p in p.addLines([.init(x: x, y: a + g + k / 2), .init(x: x + k / 2, y: a + k), .init(x: x + k / 2, y: b - k), .init(x: x, y: b - g - k / 2), .init(x: x - k / 2, y: b - k), .init(x: x - k / 2, y: a + k)]); p.closeSubpath() }
        }
        let top = r.minY + k / 2, low = r.maxY - k / 2, l = r.minX + k / 2, e = r.maxX - k / 2
        let all: [Character: Path] = ["a": h(top), "g": h(m), "d": h(low), "f": v(l, top, m), "b": v(e, top, m), "e": v(l, m, low), "c": v(e, m, low)]
        let lit = map[t.first ?? "8"] ?? ""
        var on = Path(), off = Path()
        for (c, p) in all { if lit.contains(c) { on.addPath(p) } else { off.addPath(p) } }
        return (on, off)
    }
}

// MARK: Data yang bisa ditampilkan jam

enum Source: String, CaseIterable {
    case hour, minute, second, day, month, weekday, battery, heart, steps, stepGoal, kcal, kcalGoal, stress, oxygen, sleepHours, sleepMinutes, sleepGoal

    /// Kode data bawaan firmware; nil = hanya bisa lewat skrip.
    var native: [UInt8]? {
        switch self {
        case .hour: [0x08, 0x11]
        case .minute: [0x10, 0x11]
        case .second: [0x18, 0x11]
        case .day: [0x18, 0x12]
        case .month: [0x10, 0x12]
        case .weekday: [0x20, 0x12]
        case .battery: [0x08, 0x41]
        case .heart: [0x08, 0x22]
        case .steps: [0x08, 0x21]
        case .stepGoal: [0x10, 0x21]
        case .kcal: [0x08, 0x23]
        case .kcalGoal: [0x10, 0x23]
        case .stress: [0x08, 0x26]
        case .oxygen, .sleepHours, .sleepMinutes, .sleepGoal: nil
        }
    }
    /// Nama data di skrip jam. Tidur dihitung sendiri oleh skrip.
    var script: String {
        switch self {
        case .hour: "timeHour"
        case .minute: "timeMinute"
        case .second: "timeSecond"
        case .day: "dateDay"
        case .month: "dateMonth"
        case .weekday: "dateWeek"
        case .battery: "systemStatusBattery"
        case .heart: "healthHeartRate"
        case .steps: "healthStepCount"
        case .stepGoal: "healthStepProgress"
        case .kcal: "healthCalorie"
        case .kcalGoal: "healthCalorieProgress"
        case .stress: "healthPressureIndex"
        case .oxygen: "healthOxygenSpO2"
        case .sleepHours: "sleepH"
        case .sleepMinutes: "sleepM"
        case .sleepGoal: "sleepP"
        }
    }

    func value(_ d: HealthSnapshot, _ now: Date) -> Double? {
        let c = Calendar.current.dateComponents([.hour, .minute, .second, .day, .month, .weekday], from: now)
        switch self {
        case .hour: return Double(c.hour ?? 0)
        case .minute: return Double(c.minute ?? 0)
        case .second: return Double(c.second ?? 0)
        case .day: return Double(c.day ?? 1)
        case .month: return Double(c.month ?? 1)
        case .weekday: return Double((c.weekday ?? 1) - 1)
        case .battery: return d.battery.map(Double.init)
        case .heart: return d.heart
        case .steps: return d.steps
        case .stepGoal: return d.steps.map { min($0 / 80, 100) }
        case .kcal: return d.kcal
        case .kcalGoal: return d.kcal.map { min($0 / 4, 100) }
        case .stress: return d.stress
        case .oxygen: return d.oxygen
        case .sleepHours: return d.sleepHours.map { Double(Int(($0 * 60).rounded()) / 60) }
        case .sleepMinutes: return d.sleepHours.map { Double(Int(($0 * 60).rounded()) % 60) }
        case .sleepGoal: return d.sleepHours.map { min($0 / 8 * 100, 100) }
        }
    }
}

// MARK: Lapisan

enum Side: Int { case right = 0, left = 1, center = 2 }
enum HandKind: String { case hour = "h", minute = "m", second = "s" }

struct Layer {
    enum Kind {
        /// Gambar diam selayar penuh.
        case art(AnyView)
        case number(Source, Look, digits: Int, pad: Bool, Side)
        case list(Source, [(value: Int, view: AnyView)], CGSize)
        /// Gambar yang berubah bertahap mengikuti nilai dari `low` sampai `high`.
        case gauge(Source, low: Double, high: Double, steps: Int, CGSize, (Double) -> AnyView)
        /// Jarum menghadap ke atas, berputar di tengah gambarnya.
        case hand(HandKind, CGFloat, AnyView)
    }
    let kind: Kind
    var x: CGFloat = 0, y: CGFloat = 0

    var needsScript: Bool {
        switch kind {
        case .art: false
        case .number(let s, _, _, _, _), .list(let s, _, _): s.native == nil
        case .gauge, .hand: true
        }
    }
}

/// Pratinjau yang memakai lapisan sama dengan berkas untuk jam.
struct FacePreview: View {
    let layers: [Layer]
    let data: HealthSnapshot
    let now: Date

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            ForEach(layers.indices, id: \.self) { i in draw(layers[i]) }
        }
        .frame(width: Band.size.width, height: Band.size.height).clipped()
    }

    @ViewBuilder private func draw(_ l: Layer) -> some View {
        switch l.kind {
        case .art(let v): v.frame(width: Band.size.width, height: Band.size.height)
        case .number(let s, let look, let digits, let pad, let side):
            let t = Self.text(s.value(data, now), digits, pad), c = look.cell
            let w = CGFloat(t.count) * c.width + CGFloat((t.count - 1) * look.gap)
            HStack(spacing: CGFloat(look.gap)) {
                ForEach(Array(t.enumerated()), id: \.offset) { Glyphs(text: String($0.element), look: look, box: c) }
            }.fixedSize().offset(x: l.x - (side == .left ? 0 : side == .center ? (w / 2).rounded() : w), y: l.y)
        case .list(let s, let items, _):
            if let v = s.value(data, now), let hit = items.last(where: { Double($0.value) <= v }) ?? items.first { hit.view.offset(x: l.x, y: l.y) }
        case .gauge(let s, let lo, let hi, let n, let size, let make):
            let f = min(max(((s.value(data, now) ?? lo) - lo) / (hi - lo), 0), 1)
            make((f * Double(n)).rounded() / Double(n)).frame(width: size.width, height: size.height).offset(x: l.x, y: l.y)
        case .hand(let k, let size, let v):
            v.frame(width: size, height: size).rotationEffect(.degrees(Double(Self.step(k, now)) * 6)).offset(x: l.x, y: l.y)
        }
    }

    static func text(_ v: Double?, _ digits: Int, _ pad: Bool) -> String {
        guard let v else { return "--" }
        let t = String(Int(v.rounded()))
        return pad ? String(repeating: "0", count: max(digits - t.count, 0)) + t : String(t.suffix(digits))
    }
    /// Semua jarum bergerak dalam 60 langkah; jarum jam maju tiap 12 menit.
    static func step(_ k: HandKind, _ now: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: now)
        return switch k {
        case .hour: (c.hour! % 12) * 5 + c.minute! / 12
        case .minute: c.minute!
        case .second: c.second!
        }
    }
}

// MARK: Penyusun

struct Style {
    let main: Color, second: Color
    /// Pengguna memakai foto atau latar sendiri.
    let custom: Bool
}

struct FaceBuilder {
    static let days = ["MIN", "SEN", "SEL", "RAB", "KAM", "JUM", "SAB"]
    static let longDays = ["Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu"]
    static let months = ["JAN", "FEB", "MAR", "APR", "MEI", "JUN", "JUL", "AGU", "SEP", "OKT", "NOV", "DES"]
    private(set) var layers: [Layer] = []
    private(set) var background: AnyView?

    mutating func back(_ v: some View) { background = AnyView(v) }
    mutating func art(_ v: some View) { layers.append(Layer(kind: .art(AnyView(v)))) }
    /// Gambar selayar penuh yang berganti mengikuti nilai 0, 1, 2, ...
    mutating func choose(_ s: Source, _ n: Int, _ make: (Int) -> some View) {
        layers.append(Layer(kind: .list(s, (0..<n).map { (value: $0, view: AnyView(make($0).frame(width: Band.size.width, height: Band.size.height))) }, Band.size)))
    }
    /// Gambar kecil dengan pusat di titik tertentu.
    mutating func put(_ v: some View, _ x: CGFloat, _ y: CGFloat) { art(v.position(x: x, y: y)) }
    mutating func icon(_ n: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ c: Color) {
        put(Image(systemName: n).font(.system(size: size, weight: .semibold)).foregroundStyle(c), x, y)
    }
    /// `y` = puncak huruf.
    mutating func label(_ s: String, _ look: Look, _ x: CGFloat, _ y: CGFloat) {
        let w = (Look.outline(s, look.font).width + look.pad * 2 + 4).rounded(.up), h = (look.capHeight * 1.4 + look.pad * 2).rounded(.up)
        put(Glyphs(text: s, look: look, box: .init(width: w, height: h)), x, y - look.pad + h / 2)
    }
    mutating func num(_ s: Source, _ look: Look, _ digits: Int, _ x: CGFloat, _ y: CGFloat, _ side: Side = .center, pad: Bool = false) {
        layers.append(Layer(kind: .number(s, look, digits: digits, pad: pad, side), x: x.rounded(), y: (y - look.pad).rounded()))
    }
    mutating func names(_ s: Source, _ list: [String], from: Int, _ look: Look, _ x: CGFloat, _ y: CGFloat, _ side: Side = .center) {
        let w = ((list.map { Look.outline($0, look.font).width }.max() ?? 0) + look.pad * 2 + 2).rounded(.up)
        let box = CGSize(width: w, height: (look.capHeight * 1.35 + look.pad * 2).rounded(.up))
        let a: HorizontalAlignment = side == .left ? .leading : side == .right ? .trailing : .center
        let items = list.enumerated().map { (value: $0.offset + from, view: AnyView(Glyphs(text: $0.element, look: look, box: box, align: a))) }
        layers.append(Layer(kind: .list(s, items, box), x: (x - (side == .left ? 0 : side == .center ? w / 2 : w)).rounded(), y: (y - look.pad).rounded()))
    }
    mutating func gauge(_ s: Source, _ lo: Double = 0, _ hi: Double = 100, steps: Int = 24, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ make: @escaping (Double) -> some View) {
        layers.append(Layer(kind: .gauge(s, low: lo, high: hi, steps: steps, .init(width: w, height: h), { AnyView(make($0)) }), x: (x - w / 2).rounded(), y: (y - h / 2).rounded()))
    }
    mutating func hand(_ k: HandKind, _ c: CGPoint, _ size: CGFloat, _ v: some View) {
        layers.append(Layer(kind: .hand(k, size, AnyView(v)), x: c.x - size / 2, y: c.y - size / 2))
    }

    // Susunan yang sering dipakai

    /// "SEN 28", di tengah.
    mutating func date(_ look: Look, _ x: CGFloat, _ y: CGFloat, _ dayColor: Color? = nil) {
        names(.weekday, Self.days, from: 0, look, x + look.size * 0.36, y, .right)
        num(.day, dayColor.map { look.fill($0) } ?? look, 2, x + look.size * 0.6, y, .left)
    }
    mutating func time(_ look: Look, _ y: CGFloat, second: Look? = nil, step: CGFloat? = nil, x: CGFloat = 106) {
        num(.hour, look, 2, x, y, pad: true)
        num(.minute, second ?? look, 2, x, y + (step ?? look.capHeight * 1.2), pad: true)
    }
    /// "10:09" dalam satu baris.
    mutating func line(_ look: Look, _ y: CGFloat, x: CGFloat = 106, colon: Color? = nil) {
        let d = max(3, look.size * 0.09), g = d * 1.5
        num(.hour, look, 2, x - g, y, .right, pad: true)
        num(.minute, look, 2, x + g, y, .left, pad: true)
        let c = colon ?? look.colors[0], h = look.capHeight
        put(Circle().fill(c).frame(width: d, height: d), x, y + h * 0.28)
        put(Circle().fill(c).frame(width: d, height: d), x, y + h * 0.72)
    }
    /// Ikon di kiri, angka di kanannya; sejajar di tengah layar.
    mutating func stat(_ s: Source, _ icon: String, _ tint: Color, _ y: CGFloat, _ look: Look, digits: Int = 5, x: CGFloat = 106) {
        self.icon(icon, x - look.size * 1.35, y + look.capHeight / 2, look.size * 0.92, tint)
        num(s, look, digits, x - look.size * 0.6, y, .left)
    }
    /// Ikon di atas angka.
    mutating func stack(_ s: Source, _ icon: String, _ tint: Color, _ x: CGFloat, _ y: CGFloat, _ look: Look, digits: Int = 5) {
        self.icon(icon, x, y, look.size * 0.9, tint)
        num(s, look, digits, x, y + look.size * 0.75)
    }
}
