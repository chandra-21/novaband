import SwiftUI

func rgb(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255) }

struct Accent: Identifiable {
    let id: Int
    let name: String
    let main: Color, second: Color

    static let all: [Accent] = ([
        ("Putih", 0xFFFFFF, 0xA9B4C2), ("Merah", 0xFF453A, 0xFF9F0A), ("Oranye", 0xFF9F0A, 0xFFD60A), ("Kuning", 0xFFD60A, 0xFF9F0A),
        ("Lime", 0xA8F03C, 0x30D158), ("Hijau", 0x30D158, 0x63E6E2), ("Toska", 0x40E0D0, 0x0A84FF), ("Biru Muda", 0x64D2FF, 0x5E8BFF),
        ("Biru", 0x3D8BFF, 0x64D2FF), ("Ungu", 0xBF7AFF, 0xFF6FB5), ("Pink", 0xFF6FA8, 0xFFB3C7), ("Emas", 0xE3C07A, 0xB08D4C),
        ("Rose Gold", 0xE8B4A0, 0xC98474), ("Krem", 0xEFE3C8, 0xC9B48A),
    ] as [(String, UInt32, UInt32)]).enumerated().map { .init(id: $0.offset, name: $0.element.0, main: rgb($0.element.1), second: rgb($0.element.2)) }
}

struct Face: Identifiable {
    enum Group: String, CaseIterable, Identifiable {
        case apple = "Gaya Apple Watch", analog = "Analog", digital = "Digital", modern = "Modern", health = "Kesehatan", sport = "Olahraga", retro = "Retro", scene = "Pemandangan", photo = "Foto"
        var id: String { rawValue }
    }
    let id: String
    let group: Group
    let main: Color, second: Color
    let make: (inout FaceBuilder, Style) -> Void
    var name: String { id }

    init(_ id: String, _ group: Group, _ main: UInt32 = 0xFFFFFF, _ second: UInt32 = 0xA9B4C2, make: @escaping (inout FaceBuilder, Style) -> Void) {
        self.id = id; self.group = group; self.main = rgb(main); self.second = rgb(second); self.make = make
    }
    init(_ id: String, _ main: UInt32, _ dial: Dial) { self.init(id, .analog, main) { dial.draw(&$0, $1) } }
    init(_ scene: Scenery, _ make: @escaping (inout FaceBuilder, Style) -> Void) {
        self.init(scene.rawValue, .scene) { b, s in b.back(scene.view); make(&b, s) }
    }

    /// Gambar diam selalu di bawah, sama seperti di berkas untuk jam.
    func layers(accent: Accent?, background: AnyView?) -> [Layer] {
        var b = FaceBuilder()
        make(&b, Style(main: accent?.main ?? main, second: accent?.second ?? second, custom: background != nil))
        let base = Layer(kind: .art(AnyView(ZStack { Color.black; if let v = background ?? b.background { v } })))
        func still(_ l: Layer) -> Bool { if case .art = l.kind { true } else { false } }
        return [base] + b.layers.filter(still) + b.layers.filter { !still($0) }
    }

    /// Layar selalu menyala: hanya jam dan tanggal redup supaya hemat baterai.
    static func sleeping(accent: Color) -> [Layer] {
        var b = FaceBuilder()
        b.time(Look(100, Color(white: 0.62), .rounded, .medium).fit(2, width: 138), 158)
        b.date(Look(20, accent.opacity(0.6), .rounded, .semibold), 100, 372)
        return [Layer(kind: .art(AnyView(Color.black)))] + b.layers
    }

    static func named(_ id: String) -> Face { all.first { $0.id == id } ?? all[0] }

    static let all: [Face] = analog + digital + modern + health + sport + retro + scenes + photos + gallery // tema baru selalu di akhir: nomor urut dipakai sebagai nomor pemasangan

    // MARK: Analog

    private static let analog: [Face] = [
        Face("Klasik Putih", 0x1F4E9E, Dial(back: [rgb(0x2A2D34), rgb(0x0E0F12)], plate: [.white, rgb(0xE9EAEC)], ring: rgb(0xC9CDD3), ink: rgb(0x14161A), marks: .rail, numerals: .roman, font: .named("TimesNewRomanPS-BoldMT"), numberSize: 21, hand: .leaf, hands: rgb(0x1F4E9E), info: .minimal)),
        Face("Klasik Hitam", 0xE3C07A, Dial(plate: [rgb(0x24262B), rgb(0x08090A)], ring: rgb(0xE3C07A), ink: rgb(0xF1E3C2), marks: .slim, numerals: .romanQuarters, font: .named("Didot-Bold"), numberSize: 24, hand: .dauphine, hands: rgb(0xEBD39B), info: .minimal)),
        Face("Dress Krem", 0x9C6B3F, Dial(back: [rgb(0x4A382A), rgb(0x1B130D)], plate: [rgb(0xFBF5E6), rgb(0xEBDDBF)], ring: rgb(0xD9B77E), ink: rgb(0x5A4127), marks: .slim, hand: .thin, hands: rgb(0x5A4127), info: .minimal, text: rgb(0xF3E4C8))),
        Face("Penyelam", 0xFF9F0A, Dial(back: [rgb(0x08305E), rgb(0x020A18)], plate: [rgb(0x0F4C8F), rgb(0x05203F)], ring: rgb(0x9FB6CC), ink: rgb(0xEFFFF6), marks: .diver, hand: .sport, hands: .white, second: rgb(0xFF9F0A))),
        Face("Pilot", 0xFFD60A, Dial(back: [rgb(0x1A1C1F), .black], plate: [rgb(0x17191C), rgb(0x0A0B0C)], ring: rgb(0x6D737A), marks: .minutes, numerals: .arabic, font: .named("DINAlternate-Bold"), numberSize: 25, hand: .sword, hands: .white, second: rgb(0xFFD60A))),
        Face("Kronograf Panda", 0xD0312D, Dial(back: [rgb(0x202226), rgb(0x08090A)], plate: [.white, rgb(0xE6E7E9)], ring: rgb(0x2B2D31), ink: rgb(0x17181B), marks: .baton, hand: .baton, hands: rgb(0x17181B), second: rgb(0xD0312D), info: .chrono)),
        Face("Kronograf Malam", 0x64D2FF, Dial(back: [rgb(0x0B1D33), rgb(0x03070E)], plate: [rgb(0x15304F), rgb(0x081627)], ring: rgb(0x8FA9C4), marks: .baton, hand: .baton, second: rgb(0x64D2FF), info: .chrono)),
        Face("Balap", 0xFF453A, Dial(back: [rgb(0x3A0D0B), rgb(0x0B0202)], plate: [rgb(0x26282B), rgb(0x0C0D0E)], ring: rgb(0xFF453A), marks: .minutes, numerals: .quarters, font: .named("AvenirNext-HeavyItalic"), numberSize: 28, hand: .sport, second: rgb(0xFF453A), info: .stats)),
        Face("Bauhaus", 0xE4572E, Dial(back: [rgb(0xE8E2D2), rgb(0xD8D0BC)], plate: [rgb(0xF8F4E9), rgb(0xF1EBDB)], ink: rgb(0x25262A), marks: .slim, numerals: .arabic, font: .named("Futura-Medium"), numberSize: 17, hand: .thin, hands: rgb(0x25262A), second: rgb(0xE4572E), info: .minimal, text: rgb(0x25262A))),
        Face("Lapangan", 0xD9A441, Dial(back: [rgb(0x3C4230), rgb(0x14170F)], plate: [rgb(0x4A5139), rgb(0x2B301F)], ring: rgb(0x8B8F78), ink: rgb(0xF2E9CF), marks: .minutes, numerals: .field, font: .named("DINCondensed-Bold"), numberSize: 24, hand: .pencil, hands: rgb(0xF2E9CF), second: rgb(0xD9A441))),
        Face("Zamrud", 0xE3C07A, Dial(back: [rgb(0x0B4634), rgb(0x03140F)], plate: [rgb(0x14785A), rgb(0x06382A)], ring: rgb(0xE3C07A), ink: rgb(0xF3DFAE), marks: .baton, hand: .dauphine, hands: rgb(0xF3DFAE), info: .minimal)),
        Face("Biru Sunray", 0xDDE6F0, Dial(back: [rgb(0x0F2B57), rgb(0x040B18)], plate: [rgb(0x3370C4), rgb(0x0C2A57)], ring: rgb(0xD5DDE6), marks: .baton, hand: .baton, second: .white, info: .stats)),
        Face("Rose Gold", 0xE8B4A0, Dial(back: [rgb(0x3A2422), rgb(0x120A09)], plate: [rgb(0xFFF6F2), rgb(0xF3DED6)], ring: rgb(0xE8B4A0), ink: rgb(0x8A4B3C), marks: .dots, hand: .leaf, hands: rgb(0xB56A55), info: .minimal, text: rgb(0xF6D9CE))),
        Face("Merah Marun", 0xF0D9A8, Dial(back: [rgb(0x4B0F1A), rgb(0x150306)], plate: [rgb(0x8E1F33), rgb(0x3F0913)], ring: rgb(0xD8B56A), ink: rgb(0xF6E5BE), marks: .slim, numerals: .roman, font: .named("Baskerville-Bold"), numberSize: 19, hand: .leaf, hands: rgb(0xF6E5BE), info: .minimal)),
        Face("Stasiun", 0xE5322D, Dial(back: [rgb(0xF2F3F4), rgb(0xD5D8DB)], plate: [.white, .white], ring: rgb(0x33363A), ink: rgb(0x111214), marks: .baton, hand: .pencil, hands: rgb(0x111214), second: rgb(0xE5322D), info: .minimal, text: rgb(0x111214))),
        Face("Kapsul Hitam", 0xFF9F0A, Dial(shape: .pill, back: [rgb(0x1B1D20), .black], marks: .baton, numerals: .quarters, font: .rounded, numberSize: 30, hand: .baton, second: rgb(0xFF9F0A))),
        Face("Kapsul Putih", 0xD0312D, Dial(shape: .pill, back: [.white, rgb(0xDFE2E6)], ink: rgb(0x17181B), marks: .minutes, numerals: .arabic, font: .named("AvenirNext-DemiBold"), numberSize: 22, hand: .baton, hands: rgb(0x17181B), second: rgb(0xD0312D), info: .minimal)),
        Face("Art Deco", 0xE3C07A, Dial(shape: .pill, back: [rgb(0x1D2A2A), rgb(0x070C0C)], ink: rgb(0xEBD39B), marks: .rail, numerals: .roman, font: .named("Copperplate-Bold"), numberSize: 19, hand: .dauphine, hands: rgb(0xEBD39B), info: .minimal)),
        Face("Kapsul Krem", 0x7A4E2D, Dial(shape: .pill, back: [rgb(0xFBF3DF), rgb(0xE2D0AA)], ink: rgb(0x4B3522), marks: .rail, numerals: .roman, font: .named("Baskerville-Bold"), numberSize: 19, hand: .leaf, hands: rgb(0x234A7C), info: .minimal)),
        Face("Kapsul Laut", 0x7FE7DC, Dial(shape: .pill, back: [rgb(0x0E6A73), rgb(0x04262B)], marks: .dots, hand: .sport, second: rgb(0x7FE7DC))),
    ]

    // MARK: Digital

    private static let digital: [Face] = [
        Face("Tumpuk", .digital, 0xFFFFFF, 0xFF9F0A) { b, s in
            b.time(Look(100, s.main, .rounded, .heavy).fit(2, width: 176), 112, second: Look(100, s.second, .rounded, .heavy).fit(2, width: 176))
            b.date(Look(24, .white, .rounded, .semibold), 98, 404, s.second)
        },
        Face("Raksasa", .digital, 0xFFFFFF, 0xFF453A) { b, s in
            let l = Look(100, s.main, .condensed, .black).fit(2, width: 188)
            b.time(l, 72, second: l.fill(s.second), step: l.capHeight + 14)
        },
        Face("Garis Luar", .digital, 0x64D2FF, 0xFFFFFF) { b, s in
            let l = Look(100, s.main, .rounded, .black).fit(2, width: 176)
            var o = l; o.kind = .outline(3); o = o.fit(2, width: 176)
            b.time(l, 108, second: o)
            b.date(Look(23, .white, .rounded, .semibold), 98, 408, s.main)
        },
        Face("Tipis", .digital, 0xFFFFFF, 0xA9B4C2) { b, s in
            let l = Look(100, s.main, .system, .ultraLight).fit(2, width: 164)
            b.time(l, 128, step: l.capHeight + 26)
            b.put(Rectangle().fill(s.second.opacity(0.7)).frame(width: 40, height: 1.5), 106, 392)
            b.date(Look(18, s.second, .system, .regular), 100, 410)
        },
        Face("Gradasi", .digital, 0xFF6FA8, 0xFF9F0A) { b, s in
            let l = Look(100, .white, .rounded, .black).fit(2, width: 180)
            b.time(l.fill(s.main, s.second), 104, second: l.fill(s.second, s.main))
            b.stat(.steps, "figure.walk", s.main, 404, Look(24, .white, .rounded, .bold))
        },
        Face("Serif Besar", .digital, 0xF5EBDD, 0xC9A66B) { b, s in
            b.back(rgb(0x14110E))
            let l = Look(100, s.main, .named("Didot-Bold")).fit(2, width: 172)
            b.names(.weekday, FaceBuilder.longDays, from: 0, Look(20, s.second, .named("Didot-Italic")), 106, 74)
            b.time(l, 122, step: l.capHeight + 26)
            b.num(.day, Look(26, s.second, .named("Didot-Bold")), 2, 106, 416)
        },
        Face("Poster", .digital, 0xFF453A, 0x0F1012) { b, s in
            b.back(VStack(spacing: 0) { s.main; Color.black })
            let l = Look(100, .black, .named("Futura-CondensedExtraBold")).fit(2, width: 172)
            b.num(.hour, s.custom ? l.fill(s.main) : l, 2, 106, 260 - l.capHeight - 14, pad: true)
            b.num(.minute, l.fill(s.custom ? .white : s.main), 2, 106, 274, pad: true)
            b.date(Look(20, s.custom ? .white : .black, .system, .bold), 100, 62)
        },
        Face("Satu Baris", .digital, 0xFFFFFF, 0x64D2FF) { b, s in
            b.names(.weekday, FaceBuilder.longDays, from: 0, Look(26, s.second, .rounded, .bold), 106, 164)
            b.line(Look(62, s.main, .rounded, .bold), 208, colon: s.second)
            b.num(.day, Look(24, .white, .rounded, .semibold), 2, 88, 280, .right)
            b.names(.month, FaceBuilder.months, from: 1, Look(24, .white, .rounded, .semibold), 96, 280, .left)
        },
        Face("Samping", .digital, 0xFFFFFF, 0x30D158) { b, s in
            b.put(RoundedRectangle(cornerRadius: 4).fill(s.second).frame(width: 7, height: 214), 36, 246)
            let l = Look(100, s.main, .system, .heavy).fit(2, width: 128)
            b.time(l, 142, x: 120)
            b.date(Look(20, s.main, .system, .semibold), 112, 342, s.second)
        },
        Face("Mesin Tik", .digital, 0x2C2A26, 0xA33A2C) { b, s in
            b.back(LinearGradient(colors: [rgb(0xF6EFDD), rgb(0xE3D7BA)], startPoint: .top, endPoint: .bottom))
            let l = Look(100, s.custom ? .white : s.main, .named("AmericanTypewriter-Bold")).fit(2, width: 164)
            b.time(l, 128, second: l.fill(s.second), step: l.capHeight + 26)
            b.date(Look(20, s.custom ? .white : s.main, .named("AmericanTypewriter")), 98, 400, s.second)
        },
        Face("Lebar", .digital, 0xFFFFFF, 0xBF7AFF) { b, s in
            let l = Look(60, s.main, .wide, .black).fit(2, width: 180)
            b.time(l, 170, second: l.fill(s.second), step: l.capHeight + 14)
            b.date(Look(17, .white, .wide, .semibold), 98, 132, s.second)
            b.stat(.heart, "heart.fill", s.second, 354, Look(24, .white, .rounded, .bold))
        },
        Face("Kalender", .digital, 0xFF453A, 0xFFFFFF) { b, s in
            b.put(RoundedRectangle(cornerRadius: 26).fill(.white).overlay(alignment: .top) { s.main.frame(height: 46) }.clipShape(.rect(cornerRadius: 26)).frame(width: 164, height: 184), 106, 190)
            b.names(.month, FaceBuilder.months, from: 1, Look(24, .white, .rounded, .heavy), 106, 114)
            b.num(.day, Look(100, rgb(0x17181B), .rounded, .bold).fit(2, width: 118), 2, 106, 162)
            b.names(.weekday, FaceBuilder.longDays, from: 0, Look(20, rgb(0x6D737A), .rounded, .semibold), 106, 256)
            b.line(Look(54, .white, .rounded, .bold), 318, colon: s.main)
            b.stat(.battery, "bolt.fill", s.main, 384, Look(20, .white, .rounded, .semibold), digits: 3)
        },
    ]

    // MARK: Modern (kartu data, seperti jam pintar masa kini)

    static func card(_ b: inout FaceBuilder, _ y: CGFloat, _ h: CGFloat, _ c: Color, _ s: Style, _ w: CGFloat = 188, _ x: CGFloat = 106) {
        b.put(RoundedRectangle(cornerRadius: 22).fill(s.custom ? AnyShapeStyle(.black.opacity(0.5)) : AnyShapeStyle(c.opacity(0.22))).frame(width: w, height: h), x, y + h / 2)
    }

    private static let modern: [Face] = [
        Face("Modular", .modern, 0xFFFFFF, 0x64D2FF) { b, s in
            b.date(Look(19, s.second, .rounded, .semibold), 100, 56)
            b.line(Look(62, s.main, .rounded, .semibold), 86)
            card(&b, 148, 84, FaceColors.vivid.heart, s)
            b.icon("heart.fill", 42, 190, 26, FaceColors.vivid.heart)
            b.num(.heart, Look(48, .white, .rounded, .bold), 3, 68, 173, .left)
            card(&b, 240, 84, FaceColors.vivid.steps, s)
            b.icon("figure.walk", 42, 266, 24, FaceColors.vivid.steps)
            b.num(.steps, Look(32, .white, .rounded, .bold), 5, 64, 254, .left)
            bar(&b, .stepGoal, FaceColors.vivid.steps, 306, 160)
            card(&b, 332, 62, FaceColors.vivid.energy, s, 91, 57); card(&b, 332, 62, FaceColors.vivid.oxygen, s, 91, 155)
            b.stack(.kcal, "flame.fill", FaceColors.vivid.energy, 57, 350, Look(20, .white, .rounded, .bold), digits: 4)
            b.stack(.battery, "bolt.fill", FaceColors.vivid.oxygen, 155, 350, Look(20, .white, .rounded, .bold), digits: 3)
            b.names(.month, FaceBuilder.months, from: 1, Look(20, .white, .rounded, .semibold), 106, 416)
        },
        Face("Infograf", .modern, 0xFFFFFF, 0xFF9F0A) { b, s in
            for (src, icon, c, x, y) in [(Source.stepGoal, "figure.walk", FaceColors.vivid.steps, 58, 108), (.kcalGoal, "flame.fill", FaceColors.vivid.energy, 154, 108), (.heart, "heart.fill", FaceColors.vivid.heart, 58, 404), (.battery, "bolt.fill", FaceColors.vivid.oxygen, 154, 404)] as [(Source, String, Color, CGFloat, CGFloat)] {
                b.gauge(src, src == .heart ? 40 : 0, src == .heart ? 180 : 100, x, y, 78, 78) { Arc270(value: $0, color: c, width: 7) }
                b.icon(icon, x, y + 28, 14, c)
            }
            let l = Look(21, .white, .rounded, .bold)
            b.num(.steps, Look(16, .white, .rounded, .bold), 5, 58, 102); b.num(.kcal, l, 4, 154, 100); b.num(.heart, l, 3, 58, 396); b.num(.battery, l, 3, 154, 396)
            b.time(Look(100, s.main, .rounded, .bold).fit(2, width: 128), 162, second: Look(100, s.second, .rounded, .bold).fit(2, width: 128))
        },
        Face("Bento", .modern, 0xFFFFFF, 0xBF7AFF) { b, s in
            b.put(RoundedRectangle(cornerRadius: 30).fill(LinearGradient(colors: [s.second, s.second.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 188, height: 116), 106, 150)
            b.line(Look(66, s.main, .rounded, .heavy), 126)
            b.date(Look(18, s.main, .rounded, .bold), 100, 184)
            card(&b, 216, 88, .white, s, 91, 57); card(&b, 216, 88, .white, s, 91, 155)
            b.stack(.steps, "figure.walk", s.second, 57, 244, Look(22, .white, .rounded, .bold)); b.stack(.heart, "heart.fill", s.second, 155, 244, Look(22, .white, .rounded, .bold))
            card(&b, 312, 88, .white, s)
            b.icon("moon.fill", 42, 356, 24, s.second)
            sleep(&b, Look(28, .white, .rounded, .bold), 124, 346)
        },
        Face("Garis Data", .modern, 0xFFFFFF, 0x40E0D0) { b, s in
            b.line(Look(66, s.main, .condensed, .bold), 92, colon: s.second)
            b.date(Look(20, s.second, .system, .semibold), 100, 154)
            for (i, r) in ([(Source.heart, "heart.fill"), (.steps, "figure.walk"), (.kcal, "flame.fill"), (.battery, "bolt.fill")] as [(Source, String)]).enumerated() {
                let y = 206 + CGFloat(i) * 54
                b.put(Rectangle().fill(.white.opacity(0.18)).frame(width: 150, height: 1), 106, y - 14)
                b.icon(r.1, 50, y + 10, 20, s.second)
                b.num(r.0, Look(29, .white, .system, .semibold), 5, 176, y, .right)
            }
        },
        Face("Cincin Menit", .modern, 0xFF9F0A, 0xFFFFFF) { b, s in
            b.gauge(.minute, 0, 60, steps: 60, 106, 260, 196, 196) { GlowRing(value: $0, color: s.main, width: 12) }
            b.time(Look(100, s.second, .rounded, .bold).fit(2, width: 96), 194, second: Look(100, s.main, .rounded, .bold).fit(2, width: 96))
            b.date(Look(22, .white, .rounded, .semibold), 98, 112)
            b.stat(.steps, "figure.walk", s.main, 384, Look(22, .white, .rounded, .semibold))
        },
        Face("Balok Warna", .modern, 0x3D8BFF, 0xFFD60A) { b, s in
            b.back(ZStack { s.main; Rectangle().fill(s.second).frame(height: 300).rotationEffect(.degrees(-24)).offset(y: 230) })
            b.time(Look(100, .white, .named("AvenirNext-Heavy")).fit(2, width: 160), 104)
            b.date(Look(22, .black, .named("AvenirNext-Bold")), 98, 404)
        },
    ]

    static func bar(_ b: inout FaceBuilder, _ src: Source, _ c: Color, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat = 9, x: CGFloat = 106) {
        b.gauge(src, steps: 30, x, y, w, h) { v in
            ZStack(alignment: .leading) { Capsule().fill(c.opacity(0.22)); Capsule().fill(c).frame(width: max(w * v, h)) }
        }
    }
    /// "7j 12m"
    static func sleep(_ b: inout FaceBuilder, _ l: Look, _ x: CGFloat, _ y: CGFloat) {
        let k = l.size
        b.num(.sleepHours, l, 2, x - k * 0.62, y, .right); b.num(.sleepMinutes, l, 2, x + k * 0.05, y, .left, pad: true)
        var u = l; u.size = k * 0.6; u.colors = [.white.opacity(0.7)]
        b.label("j", u, x - k * 0.36, y + l.capHeight - u.capHeight); b.label("m", u, x + k * 1.62, y + l.capHeight - u.capHeight)
    }

    // MARK: Kesehatan

    private static let health: [Face] = [
        Face("Tiga Cincin", .health, 0xFFFFFF) { b, s in
            let c = FaceColors.vivid
            b.gauge(.stepGoal, 0, 100, 106, 260, 190, 190) { GlowRing(value: $0, color: c.steps, width: 17) }
            b.gauge(.kcalGoal, 0, 100, 106, 260, 148, 148) { GlowRing(value: $0, color: c.energy, width: 17) }
            b.gauge(.sleepGoal, 0, 100, 106, 260, 106, 106) { GlowRing(value: $0, color: c.sleep, width: 17) }
            b.icon("heart.fill", 106, 242, 15, c.heart); b.num(.heart, Look(27, .white, .rounded, .bold), 3, 106, 256)
            b.line(Look(54, s.main, .rounded, .bold), 74); b.date(Look(18, s.main, .rounded, .semibold), 100, 126, c.energy)
            b.stat(.steps, "figure.walk", c.steps, 376, Look(20, .white, .rounded, .semibold)); b.stat(.kcal, "flame.fill", c.energy, 404, Look(20, .white, .rounded, .semibold))
            b.icon("moon.fill", 66, 439, 17, c.sleep); sleep(&b, Look(19, .white, .rounded, .semibold), 104, 432)
        },
        Face("Denyut", .health, 0xFF375F) { b, s in
            b.line(Look(50, .white, .rounded, .semibold), 74); b.date(Look(18, .white, .rounded, .semibold), 100, 124, s.main)
            b.icon("heart.fill", 106, 182, 30, s.main)
            b.num(.heart, Look(100, .white, .rounded, .black).fit(3, width: 176).fill(.white, s.main), 3, 106, 212)
            b.put(PulseWave(bpm: 70, color: s.main).frame(width: 212, height: 90), 106, 348)
            b.label("bpm", Look(20, .white.opacity(0.7), .rounded, .semibold), 106, 296)
            b.stat(.steps, "figure.walk", FaceColors.vivid.steps, 408, Look(20, .white, .rounded, .semibold)); b.stat(.stress, "brain.head.profile", FaceColors.vivid.oxygen, 436, Look(20, .white, .rounded, .semibold), digits: 3)
        },
        Face("Dasbor Sehat", .health, 0xFFFFFF) { b, s in
            let c = FaceColors.vivid
            b.line(Look(58, s.main, .rounded, .bold), 66); b.date(Look(18, s.main, .rounded, .semibold), 100, 120, c.oxygen)
            for (i, r) in ([(Source.heart, "heart.fill", c.heart), (.steps, "figure.walk", c.steps), (.kcal, "flame.fill", c.energy), (.oxygen, "drop.fill", c.oxygen)] as [(Source, String, Color)]).enumerated() {
                let y = 152 + CGFloat(i) * 58
                card(&b, y, 52, r.2, s); b.icon(r.1, 40, y + 26, 22, r.2); b.num(r.0, Look(29, .white, .rounded, .bold), 5, 64, y + 16, .left)
            }
            b.icon("moon.fill", 62, 413, 18, c.sleep); sleep(&b, Look(21, .white, .rounded, .bold), 106, 405)
        },
        Face("Tidur", .health, 0xA78BFA, 0x64D2FF) { b, s in
            b.back(ZStack { LinearGradient(colors: [rgb(0x0B0A24), rgb(0x2A1F5C)], startPoint: .top, endPoint: .bottom); Stars() })
            b.line(Look(58, .white, .rounded, .light), 84); b.date(Look(18, .white, .rounded, .medium), 100, 140, s.main)
            b.gauge(.sleepGoal, 0, 100, 106, 278, 170, 170) { GlowRing(value: $0, color: s.main, width: 13) }
            b.icon("moon.stars.fill", 106, 246, 26, s.main); sleep(&b, Look(29, .white, .rounded, .bold), 100, 276)
            b.stat(.heart, "heart.fill", FaceColors.vivid.heart, 390, Look(21, .white, .rounded, .semibold)); b.stat(.oxygen, "drop.fill", s.second, 420, Look(21, .white, .rounded, .semibold), digits: 3)
        },
        Face("Oksigen", .health, 0x33D9FF, 0x3D8BFF) { b, s in
            b.line(Look(54, .white, .rounded, .bold), 74); b.date(Look(18, .white, .rounded, .semibold), 100, 128, s.main)
            b.gauge(.oxygen, 80, 100, steps: 20, 106, 262, 180, 180) { Arc270(value: $0, color: s.main, width: 14) }
            b.icon("drop.fill", 106, 218, 24, s.main); b.num(.oxygen, Look(66, .white, .rounded, .bold), 3, 106, 240); b.label("% SpO₂", Look(17, .white.opacity(0.75), .rounded, .semibold), 106, 318)
            b.stat(.heart, "heart.fill", FaceColors.vivid.heart, 386, Look(21, .white, .rounded, .semibold)); b.stat(.stress, "brain.head.profile", s.second, 418, Look(21, .white, .rounded, .semibold), digits: 3)
        },
        Face("Tabung Energi", .health, 0xFFFFFF) { b, s in
            let c = FaceColors.vivid
            b.line(Look(54, s.main, .rounded, .bold), 74); b.date(Look(18, s.main, .rounded, .semibold), 100, 128, c.steps)
            for (src, icon, col, x) in [(Source.stepGoal, "figure.walk", c.steps, 48), (.kcalGoal, "flame.fill", c.energy, 106), (.sleepGoal, "moon.fill", c.sleep, 164)] as [(Source, String, Color, CGFloat)] {
                b.gauge(src, 0, 100, x, 268, 42, 210) { v in
                    ZStack(alignment: .bottom) { Capsule().fill(col.opacity(0.2)); Capsule().fill(LinearGradient(colors: [col, col.opacity(0.6)], startPoint: .top, endPoint: .bottom)).frame(height: max(210 * v, 42)) }
                }
                b.icon(icon, x, 392, 19, col)
            }
            b.stat(.heart, "heart.fill", c.heart, 422, Look(24, .white, .rounded, .bold))
        },
    ]

    // MARK: Olahraga

    private static let sport: [Face] = [
        Face("Atlet", .sport, 0xA8F03C, 0xFFFFFF) { b, s in
            let l = Look(100, s.second, .condensed, .black).fit(2, width: 152)
            b.time(l, 64, second: l.fill(s.main), step: l.capHeight + 10)
            let y = 64 + l.capHeight * 2 + 40
            b.stat(.heart, "heart.fill", FaceColors.vivid.heart, y, Look(22, .white, .rounded, .bold)); b.stat(.steps, "figure.walk", s.main, y + 32, Look(22, .white, .rounded, .bold))
            bar(&b, .stepGoal, s.main, y + 68, 130)
        },
        Face("Pelari", .sport, 0xFF6B00, 0xFFFFFF) { b, s in
            b.back(ZStack { Color.black; ForEach(0..<9, id: \.self) { i in Capsule().fill(s.main.opacity(0.12 + Double(i) * 0.05)).frame(width: 340, height: 9).rotationEffect(.degrees(-32)).offset(y: CGFloat(i) * 24 + 40) } })
            b.line(Look(62, s.second, .named("AvenirNext-HeavyItalic")), 92, colon: s.main)
            b.num(.steps, Look(60, s.main, .named("AvenirNext-HeavyItalic")).fit(5, width: 180), 5, 106, 182)
            b.label("LANGKAH", Look(15, .white, .system, .heavy), 106, 232)
            b.stack(.heart, "heart.fill", FaceColors.vivid.heart, 62, 306, Look(28, .white, .rounded, .heavy), digits: 3); b.stack(.kcal, "flame.fill", s.main, 150, 306, Look(28, .white, .rounded, .heavy), digits: 4)
            b.date(Look(20, .white, .system, .heavy), 100, 398, s.main)
        },
        Face("Target Langkah", .sport, 0x30D158, 0xFFFFFF) { b, s in
            b.gauge(.stepGoal, steps: 48, 106, 260, 196, 196) { TickRing(value: $0, color: s.main) }
            b.icon("figure.walk", 106, 210, 28, s.main); b.num(.steps, Look(44, .white, .rounded, .heavy).fit(5, width: 134), 5, 106, 240); b.num(.stepGoal, Look(22, s.main, .rounded, .bold), 3, 114, 286, .right); b.label("%", Look(20, s.main, .rounded, .bold), 124, 287)
            b.line(Look(56, s.second, .rounded, .heavy), 82); b.stat(.kcal, "flame.fill", FaceColors.vivid.energy, 386, Look(22, .white, .rounded, .bold)); b.stat(.heart, "heart.fill", FaceColors.vivid.heart, 416, Look(22, .white, .rounded, .bold))
        },
        Face("Karbon", .sport, 0xFF453A, 0xFFFFFF) { b, s in
            b.back(CarbonWeave())
            b.put(RoundedRectangle(cornerRadius: 3).fill(s.main).frame(width: 150, height: 5), 106, 250)
            let l = Look(100, s.second, .named("DINCondensed-Bold")).fit(2, width: 124)
            b.num(.hour, l, 2, 106, 236 - l.capHeight, pad: true); b.num(.minute, l.fill(s.main), 2, 106, 266, pad: true)
            b.stat(.heart, "heart.fill", s.main, 82, Look(22, .white, .rounded, .bold)); b.stat(.battery, "bolt.fill", s.main, 414, Look(22, .white, .rounded, .bold), digits: 3)
        },
    ]

    // MARK: Retro

    private static let retro: [Face] = [
        Face("LCD Hijau", .retro, 0x1C2A16, 0x1C2A16) { b, s in
            b.back(LinearGradient(colors: [rgb(0xB9C9A0), rgb(0x9DB084)], startPoint: .top, endPoint: .bottom))
            let ink = s.custom ? .white : s.main, l = Look(100, ink, kind: .segment, gap: 8).fit(2, width: 150)
            b.put(RoundedRectangle(cornerRadius: 14).stroke(ink.opacity(0.7), lineWidth: 2.5).frame(width: 178, height: 316), 106, 262)
            b.date(Look(24, ink, .mono, .bold), 98, 128); b.time(l, 170, step: l.capHeight + 16)
            b.stat(.steps, "figure.walk", ink, 382, Look(20, ink, .mono, .bold))
        },
        Face("LCD Malam", .retro, 0x64D2FF, 0xFFFFFF) { b, s in
            let l = Look(100, s.main, kind: .segment, gap: 8).fit(2, width: 156)
            b.date(Look(22, s.main, .mono, .bold), 98, 98); b.time(l, 140, step: l.capHeight + 18)
            b.stat(.heart, "heart.fill", s.main, 372, Look(21, s.main, .mono, .bold)); b.stat(.steps, "figure.walk", s.main, 402, Look(21, s.main, .mono, .bold))
        },
        Face("Papan Balik", .retro, 0xF4F1E8, 0xFF9F0A) { b, s in
            b.back(LinearGradient(colors: [rgb(0x2C2E33), rgb(0x101114)], startPoint: .top, endPoint: .bottom))
            let l = Look(100, s.main, .condensed, .bold, kind: .card(rgb(0x1A1B1E)), gap: 6).fit(2, width: 164)
            b.time(l, 120, step: l.cell.height + 12)
            b.date(Look(23, s.main, .condensed, .bold), 98, 414, s.second)
        },
        Face("Terminal", .retro, 0x39FF6A, 0xFFFFFF) { b, s in
            b.back(rgb(0x050A06))
            let k = Look(17, s.main.opacity(0.65), .mono, .medium), v = Look(23, s.main, .mono, .bold)
            b.label("> jam", k, 60, 92); b.line(Look(46, s.main, .mono, .bold), 118)
            for (i, r) in ([("hari", Source.day, 2), ("jantung", .heart, 3), ("langkah", .steps, 5), ("kalori", .kcal, 4), ("baterai", .battery, 3)] as [(String, Source, Int)]).enumerated() {
                let y = 178 + CGFloat(i) * 50
                b.label("> " + r.0, k, 34 + CGFloat(r.0.count + 2) * 5.2, y); b.num(r.1, v, r.2, 30, y + 20, .left)
            }
        },
        Face("Neon Merah Muda", .retro, 0xFF5FA2, 0x57E5FF) { b, s in
            b.back(rgb(0x120818))
            let l = Look(100, s.main, .named("MarkerFelt-Wide"), kind: .glow).fit(2, width: 170)
            b.time(l, 122, second: l.fill(s.second), step: l.capHeight + 30)
            b.date(Look(24, .white, .named("MarkerFelt-Wide")), 98, 402, s.main)
        },
        Face("Kaset", .retro, 0xE4572E, 0x2C2A26) { b, s in
            b.back(ZStack { rgb(0xF1E6CB); VStack(spacing: 0) { ForEach([0xE4572E, 0xF2A541, 0x6BA292, 0x2B59C3] as [UInt32], id: \.self) { rgb($0).frame(height: 13) } }.offset(y: 26) })
            let ink = s.custom ? .white : s.second, l = Look(100, ink, .named("Rockwell-Bold")).fit(2, width: 150)
            b.num(.hour, l, 2, 106, 236 - l.capHeight, pad: true); b.num(.minute, l.fill(s.main), 2, 106, 338, pad: true)
            b.date(Look(21, ink, .named("Rockwell-Bold")), 98, 92, s.main)
        },
    ]

    // MARK: Pemandangan

    private static func top(_ b: inout FaceBuilder, _ c: Color, _ face: Look.Face = .rounded, _ w: PFont.Weight = .semibold) {
        b.line(Look(64, c, face, w), 92); b.date(Look(21, c, face, w), 98, 154)
    }
    private static let scenes: [Face] = [
        Face(.sunset) { b, s in top(&b, s.main) },
        Face(.mountain) { b, s in let l = Look(100, s.main, .rounded, .bold).fit(2, width: 124); b.time(l, 66); b.date(Look(20, s.main, .rounded, .bold), 100, 66 + l.capHeight * 2.2 + 16) },
        Face(.ocean) { b, s in top(&b, s.main); b.stat(.steps, "figure.walk", .white, 420, Look(22, .white, .rounded, .bold)) },
        Face(.dunes) { b, s in top(&b, s.main, .named("Futura-Medium")) },
        Face(.moon) { b, s in top(&b, s.main, .system, .light); b.stat(.heart, "heart.fill", .white, 426, Look(20, .white, .rounded, .semibold)) },
        Face(.forest) { b, s in top(&b, s.main, .serif, .bold) },
        Face(.city) { b, s in top(&b, s.main, .condensed, .bold) },
        Face(.sakura) { b, s in b.line(Look(62, rgb(0x5A2A3E), .serif, .bold), 196); b.date(Look(21, rgb(0x5A2A3E), .serif, .bold), 98, 256) },
        Face(.aurora) { b, s in top(&b, s.main, .rounded, .light); b.stat(.steps, "figure.walk", .white, 420, Look(20, .white, .rounded, .semibold)) },
        Face(.rain) { b, s in let l = Look(100, s.main, .system, .thin).fit(2, width: 150); b.time(l, 134, step: l.capHeight + 24); b.date(Look(20, .white, .system, .medium), 100, 384) },
    ]

    // MARK: Foto sendiri

    private static let photos: [Face] = [
        Face("Foto Bawah", .photo) { b, s in b.line(Look(66, s.main, .rounded, .bold), 366); b.date(Look(22, s.main, .rounded, .semibold), 98, 426) },
        Face("Foto Atas", .photo) { b, s in b.date(Look(20, s.main, .rounded, .semibold), 100, 62); b.line(Look(66, s.main, .rounded, .bold), 90) },
        Face("Foto Tumpuk", .photo) { b, s in b.time(Look(100, s.main, .rounded, .heavy).fit(2, width: 160), 130) },
        Face("Foto Serif", .photo) { b, s in let l = Look(100, s.main, .named("Didot-Bold")).fit(2, width: 160); b.time(l, 136, step: l.capHeight + 26) },
        Face("Foto Sehat", .photo, 0xFFFFFF) { b, s in
            b.line(Look(62, s.main, .rounded, .bold), 84); b.date(Look(20, s.main, .rounded, .semibold), 100, 144)
            for (y, src, icon, c) in [(CGFloat(362), Source.heart, "heart.fill", FaceColors.vivid.heart), (394, .steps, "figure.walk", FaceColors.vivid.steps), (426, .kcal, "flame.fill", FaceColors.vivid.energy)] { b.stat(src, icon, c, y, Look(22, .white, .rounded, .bold)) }
        },
        Face("Foto Analog", .photo, 0xFF9F0A) { b, s in Dial(shape: .pill, marks: .baton, hand: .baton, second: rgb(0xFF9F0A), info: .minimal).draw(&b, s) },
        Face("Foto Tinggi", .photo) { b, s in b.date(Look(20, s.main, .rounded, .semibold), 100, 62); b.line(Look(62, s.main.opacity(0.92), .condensed, .bold).tall(2.6), 92) },
        Face("Foto Romawi", .photo, 0xE3C07A) { b, s in Dial(shape: .pill, marks: .rail, numerals: .roman, font: .named("Baskerville-Bold"), numberSize: 19, hand: .leaf, info: .minimal).draw(&b, s) },
    ]
}

// MARK: Hiasan

struct Arc270: View {
    let value: Double
    let color: Color
    let width: CGFloat
    var body: some View {
        ZStack {
            Circle().trim(from: 0, to: 0.75).stroke(color.opacity(0.22), style: .init(lineWidth: width, lineCap: .round))
            Circle().trim(from: 0, to: 0.75 * max(value, 0.01)).stroke(color, style: .init(lineWidth: width, lineCap: .round))
        }.rotationEffect(.degrees(135)).padding(width / 2)
    }
}

private struct TickRing: View {
    let value: Double
    let color: Color
    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height / 2), r = s.width / 2 - 3
            for i in 0..<48 {
                let a = Double(i) * .pi / 24
                ctx.stroke(Path { $0.move(to: .init(x: c.x + r * sin(a), y: c.y - r * cos(a))); $0.addLine(to: .init(x: c.x + (r - 17) * sin(a), y: c.y - (r - 17) * cos(a))) },
                           with: .color(Double(i) < value * 48 ? color : .white.opacity(0.2)), style: .init(lineWidth: 5, lineCap: .round))
            }
        }
    }
}

private struct Stars: View {
    var body: some View {
        Canvas { ctx, s in
            var rng = SeededRandom(21)
            for _ in 0..<90 {
                let r = CGFloat.random(in: 0.5...1.5, using: &rng)
                ctx.fill(Path(ellipseIn: .init(x: .random(in: 0...s.width, using: &rng), y: .random(in: 0...s.height, using: &rng), width: r * 2, height: r * 2)), with: .color(.white.opacity(.random(in: 0.2...0.9, using: &rng))))
            }
        }
    }
}

private struct CarbonWeave: View {
    var body: some View {
        Canvas { ctx, s in
            ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .color(rgb(0x0C0D0F)))
            let k: CGFloat = 9
            for j in 0...Int(s.height / k) { for i in 0...Int(s.width / k) {
                let r = CGRect(x: CGFloat(i) * k, y: CGFloat(j) * k, width: k - 1, height: k - 1), up = (i + j) % 2 == 0
                ctx.fill(Path(r), with: .linearGradient(Gradient(colors: [rgb(0x34373C), rgb(0x141517)]), startPoint: r.origin, endPoint: up ? .init(x: r.maxX, y: r.minY) : .init(x: r.minX, y: r.maxY)))
            } }
        }
    }
}
