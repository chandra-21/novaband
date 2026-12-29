import SwiftUI

private extension FaceBuilder {
    mutating func hands(_ s: Style, _ style: Dial.Hand = .baton, _ color: Color = .white, second: Color? = rgb(0xFF9F0A), at c: CGPoint = Band.middle, _ k: CGFloat = 1) {
        hand(.hour, c, 200, HandArt(style: style, kind: .hour, color: color, lume: s.main, reach: 54 * k))
        hand(.minute, c, 200, HandArt(style: style, kind: .minute, color: color, lume: s.main, reach: 86 * k))
        if let second { hand(.second, c, 200, HandArt(style: style, kind: .second, color: second, lume: s.main, reach: 90 * k)) }
    }
    /// Lingkaran kecil berisi ikon dan angka.
    mutating func mini(_ src: Source, _ icon: String, _ tint: Color, _ x: CGFloat, _ y: CGFloat, _ d: CGFloat = 54, ink: Color = .white, plate: Color? = nil) {
        if let plate { put(Circle().fill(plate).frame(width: d, height: d), x, y) }
        self.icon(icon, x, y - d * 0.19, d * 0.21, tint)
        gauge(src, src == .heart ? 40 : 0, src == .heart ? 180 : 100, steps: 24, x, y, d, d) { SubDial(value: $0, ink: ink, tint: tint) }
        let shown: Source = src == .stepGoal ? .steps : src == .kcalGoal ? .kcal : src
        num(shown, Look(d * (shown == .steps ? 0.23 : 0.29), ink, .rounded, .bold), shown == .steps ? 5 : 4, x, y + d * 0.04)
    }
    mutating func day(_ x: CGFloat, _ y: CGFloat, _ ink: Color, _ plate: Color? = nil, _ d: CGFloat = 54) {
        if let plate { put(Circle().fill(plate).frame(width: d, height: d), x, y) }
        names(.weekday, Self.days, from: 0, Look(d * 0.2, rgb(0xFF453A), .rounded, .bold), x, y - d * 0.32)
        num(.day, Look(d * 0.44, ink, .rounded, .semibold), 2, x, y - d * 0.08)
    }
    mutating func rings(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat) {
        let c = FaceColors.vivid, w = d * 0.105
        for (i, r) in ([(.kcalGoal, c.heart), (.stepGoal, c.steps), (.sleepGoal, c.oxygen)] as [(Source, Color)]).enumerated() {
            let k = d - CGFloat(i) * w * 2.5
            gauge(r.0, 0, 100, steps: 30, x, y, k, k) { v in
                ZStack {
                    Circle().stroke(r.1.opacity(0.22), lineWidth: w)
                    Circle().trim(from: 0, to: max(v, 0.01)).stroke(r.1, style: .init(lineWidth: w, lineCap: .round)).rotationEffect(.degrees(-90))
                }.padding(w / 2)
            }
        }
    }
    /// Tiga bilah data dalam kartu.
    mutating func bars(_ y: CGFloat, _ s: Style, _ tint: Color? = nil) {
        let c = FaceColors.vivid
        Face.card(&self, y, 104, tint ?? .white, s)
        for (i, r) in ([(.stepGoal, "figure.walk", c.steps), (.kcalGoal, "flame.fill", c.energy), (.sleepGoal, "moon.fill", c.sleep)] as [(Source, String, Color)]).enumerated() {
            let yy = y + 24 + CGFloat(i) * 28
            icon(r.1, 34, yy, 16, tint ?? r.2)
            Face.bar(&self, r.0, tint ?? r.2, yy, 126, 11, x: 118)
        }
    }
}

/// Angka 12, 3, 6, 9 besar yang memenuhi piringan.
private func bigQuarters(_ look: Look, _ spread: CGSize) -> some View {
    Canvas { ctx, _ in
        for (t, x, y) in [("12", 0.0, -1.0), ("3", 1, 0), ("6", 0, 1), ("9", -1, 0)] as [(String, CGFloat, CGFloat)] {
            Pen.text(ctx, t, look, .init(x: 106 + x * spread.width, y: 260 + y * spread.height))
        }
    }
}

extension Face {
    private static let sporty = Look.Face.named("AvenirNextCondensed-HeavyItalic")
    private static func apple(_ id: String, _ main: UInt32 = 0xFFFFFF, _ second: UInt32 = 0xA9B4C2, _ make: @escaping (inout FaceBuilder, Style) -> Void) -> Face { Face(id, .apple, main, second, make: make) }

    /// Digambar ulang untuk layar panjang Band 10, terinspirasi galeri wajah Apple Watch. Tanpa tokoh atau logo milik pihak lain.
    static let gallery: [Face] = rounds + numerals + pictures + colors + solar

    // MARK: Analog

    private static let rounds: [Face] = [
        apple("Aktivitas Analog") { b, s in
            b.art(Canvas { ctx, _ in Pen.dot(ctx, 106, 260, 100, rgb(0x26282C)); Pen.dot(ctx, 106, 260, 84, .black); Pen.ticks(ctx, Band.middle, 98, 12, 12, 2.4, .white) })
            b.rings(106, 260, 160); b.hands(s)
            b.date(Look(24, .white, .rounded, .bold), 98, 96, s.main)
            b.stat(.heart, "heart.fill", FaceColors.vivid.heart, 392, Look(21, .white, .rounded, .semibold)); b.stat(.steps, "figure.walk", FaceColors.vivid.steps, 424, Look(21, .white, .rounded, .semibold))
        },
        apple("California", 0xFF453A, 0xEFE3C8) { b, s in Dial(shape: .pill, back: [rgb(0x2C5C80), rgb(0x1B3D57)], ink: rgb(0xEFE3C8), marks: .minutes, numerals: .california, font: .system, numberSize: 27, hand: .baton, hands: rgb(0xEFE3C8), second: rgb(0xFF453A), info: .minimal).draw(&b, s) },
        apple("Krono Pro", 0xFF6B3D) { b, s in
            Dial(plate: [rgb(0x0B0C0E), .black], marks: .minutes, hand: .sword, second: rgb(0xFF6B3D), info: .date, bezel: Array(repeating: rgb(0x24516F), count: 12), bezelText: ["12", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11"]) { b, s in
                let p = rgb(0xEDEDEA), k = rgb(0x17181B)
                b.mini(.heart, "heart.fill", s.main, 72, 256, 46, ink: k, plate: p); b.mini(.battery, "bolt.fill", s.main, 140, 256, 46, ink: k, plate: p); b.mini(.stepGoal, "figure.walk", s.main, 106, 304, 46, ink: k, plate: p)
            }.draw(&b, s)
        },
        apple("Hitung Waktu", 0xFF453A) { b, s in
            Dial(plate: [.black, .black], marks: .diver, hand: .sport, second: rgb(0xFF453A), bezel: Array(repeating: rgb(0x24516F), count: 12), bezelText: ["v", "|", "10", "|", "20", "|", "30", "|", "40", "|", "50", "|"]).draw(&b, s)
        },
        apple("Eksaktograf", 0xE58CC8, 0xFF5A4F) { b, s in
            b.art(Canvas { ctx, _ in
                Pen.ticks(ctx, Band.middle, 101, 120, 5, 1, .white.opacity(0.6)); Pen.ticks(ctx, Band.middle, 74, 60, 5, 1.2, s.main.opacity(0.8)); Pen.ticks(ctx, Band.middle, 48, 12, 5, 1.6, s.second)
                for i in 0..<12 {
                    let a = Double(i) * .pi / 6, t = i == 0 ? "60" : String(format: "%02d", i * 5)
                    func at(_ r: CGFloat) -> CGPoint { .init(x: 106 + r * sin(a), y: 260 - r * cos(a)) }
                    Pen.text(ctx, t, Look(12, .white.opacity(0.85), .rounded, .semibold), at(88)); Pen.text(ctx, t, Look(10, s.main, .rounded, .semibold), at(61))
                    if i % 3 == 0 { Pen.text(ctx, i == 0 ? "12" : "\(i)", Look(12, s.second, .rounded, .bold), at(35)) }
                }
            })
            b.hand(.hour, Band.middle, 200, HandArt(style: .sport, kind: .hour, color: s.second, lume: s.second, reach: 40)); b.hand(.minute, Band.middle, 200, HandArt(style: .sport, kind: .minute, color: s.main, lume: s.main, reach: 68)); b.hand(.second, Band.middle, 200, HandArt(style: .thin, kind: .second, color: .white, lume: .white, reach: 98))
            b.date(Look(24, .white, .rounded, .bold), 98, 96, s.main); b.stat(.heart, "heart.fill", s.second, 392, Look(20, .white, .rounded, .semibold)); b.stat(.steps, "figure.walk", s.main, 424, Look(20, .white, .rounded, .semibold))
        },
        apple("Tiga Piringan", 0xFF9F0A) { b, s in
            // Jam, menit, dan detik masing-masing punya piringan sendiri.
            let h = CGPoint(x: 106, y: 116), m = Band.middle, d = CGPoint(x: 106, y: 410)
            b.art(Canvas { ctx, _ in
                for (c, r, n) in [(h, 52.0, 12), (m, 88, 60), (d, 50, 60)] as [(CGPoint, CGFloat, Int)] { Pen.dot(ctx, c.x, c.y, r, rgb(0x1B1D21)); Pen.ticks(ctx, c, r - 4, n, 6, n == 12 ? 2.6 : 1.2, .white.opacity(0.75)); if n == 60 { Pen.ticks(ctx, c, r - 4, 12, 9, 2.6, .white) } }
            })
            b.hand(.hour, h, 100, HandArt(style: .baton, kind: .hour, color: s.main, lume: .white, reach: 36)); b.hand(.minute, m, 200, HandArt(style: .baton, kind: .minute, color: .white, lume: s.main, reach: 74)); b.hand(.second, d, 100, HandArt(style: .baton, kind: .second, color: s.main, lume: s.main, reach: 40))
        },
        apple("Dua Zona (UTC)", 0xFF453A) { b, s in
            let off = Double(TimeZone.current.secondsFromGMT()) / 3600
            let text = (0..<24).map { $0 == 0 ? "v" : $0 % 2 == 0 ? "\($0)" : "|" }
            Dial(plate: [.black, .black], marks: .minutes, numerals: .arabic, font: .system, numberSize: 17, hand: .sword, info: .date, bezel: (0..<24).map { (6...18).contains($0) ? rgb(0x24516F) : rgb(0xB23B3F) }, bezelText: text) { b, s in
                // Jarum merah menunjuk jam UTC pada cincin 24 jam.
                b.gauge(.hour, 0, 24, steps: 24, 106, 260, 156, 156) { v in
                    VStack(spacing: 0) { Image(systemName: "arrowtriangle.up.fill").font(.system(size: 12)); Rectangle().frame(width: 2.5, height: 64); Spacer(minLength: 0) }
                        .foregroundStyle(s.main).frame(width: 156, height: 156).rotationEffect(.degrees((v * 24 - off) * 15))
                }
            }.draw(&b, s)
        },
        apple("Waktu Dunia", 0xFF6B3D) { b, s in
            let city = ["LONDON", "PARIS", "KAIRO", "MOSKWA", "DUBAI", "KARACHI", "DHAKA", "JAKARTA", "BEIJING", "TOKYO", "SYDNEY", "NOUMEA", "AUCKLAND", "PAGO", "HAWAII", "ALASKA", "LOS ANG.", "DENVER", "MEKSIKO", "NEW YORK", "CARACAS", "RIO", "S.GEORG", "AZORES"]
            let local = Int((Double(TimeZone.current.secondsFromGMT()) / 3600).rounded())
            b.art(Canvas { ctx, _ in
                Pen.dot(ctx, 106, 260, 104, rgb(0x1E4F74)); Pen.dot(ctx, 106, 260, 59, rgb(0x0B2438))
                for i in 0..<24 {
                    let a = Double(i - local) * .pi / 12, r: CGFloat = i % 2 == 0 ? 98 : 89
                    Pen.text(ctx, city[i], Look(7.4, i == (local + 24) % 24 ? s.main : .white, .condensed, .bold), .init(x: 106 + r * sin(a), y: 260 - r * cos(a)), angle: a)
                }
                Pen.ticks(ctx, Band.middle, 56, 12, 8, 2.4, .white)
            })
            // Cincin 24 jam: angka di bawah tiap kota adalah jam di sana (waktu standar).
            b.gauge(.hour, 0, 24, steps: 24, 106, 260, 168, 168) { v in
                Canvas { ctx, _ in
                    ctx.stroke(Path(ellipseIn: .init(x: 12.5, y: 12.5, width: 143, height: 143)), with: .color(rgb(0xF1EFE8)), lineWidth: 21)
                    for h in 0..<24 { let a = (Double(h) - v * 24) * .pi / 12; Pen.text(ctx, "\(h)", Look(10, rgb(0x1B2A38), .rounded, .bold), .init(x: 84 + 71.5 * sin(a), y: 84 - 71.5 * cos(a)), angle: a) }
                }
            }
            b.hands(s, .sword, second: s.main, 0.62)
            b.date(Look(24, .white, .rounded, .bold), 98, 96, s.main); b.stat(.heart, "heart.fill", s.main, 392, Look(20, .white, .rounded, .semibold)); b.stat(.steps, "figure.walk", s.main, 424, Look(20, .white, .rounded, .semibold))
        },
        apple("Infograf Analog", 0xE5322D) { b, s in
            Dial(plate: [.white, rgb(0xE8E9EB)], ink: rgb(0x2A2C30), marks: .minutes, hand: .baton, hands: rgb(0x111214), second: rgb(0xE5322D), info: .bare) { b, _ in
                let k = rgb(0x111214), c = FaceColors.vivid
                b.day(106, 206, .white, k, 48); b.mini(.heart, "heart.fill", c.heart, 56, 260, 50, plate: k); b.mini(.battery, "bolt.fill", c.steps, 156, 260, 50, plate: k); b.mini(.kcalGoal, "flame.fill", c.energy, 106, 314, 50, plate: k)
            }.draw(&b, s)
            b.stat(.steps, "figure.walk", FaceColors.vivid.steps, 112, Look(24, .white, .rounded, .bold)); b.stat(.stress, "brain.head.profile", FaceColors.vivid.oxygen, 396, Look(24, .white, .rounded, .bold), digits: 3)
        },
        apple("Meridian", 0xE5322D) { b, s in meridian(&b, s, .white, rgb(0x17181B)) },
        apple("Meridian Hitam", 0xFF9F0A) { b, s in meridian(&b, s, .black, .white) },
        apple("Lunar", 0x64D2FF, 0xFFFFFF) { b, s in
            b.back(ZStack { rgb(0x0A0D16); Canvas { Pen.stars($0, $1, 160) } })
            b.art(Canvas { ctx, _ in
                for r in [CGFloat(102), 82] { ctx.stroke(Path(ellipseIn: .init(x: 106 - r, y: 260 - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.35)), lineWidth: 1) }
                for i in 1...31 { let a = Double(i - 1) / 31 * 2 * .pi; Pen.text(ctx, "\(i)", Look(9.5, .white.opacity(0.65), .rounded, .semibold), .init(x: 106 + 92 * sin(a), y: 260 - 92 * cos(a)), angle: a) }
                Pen.moon(ctx, Band.middle, 58); Pen.ticks(ctx, Band.middle, 78, 60, 5, 1, .white.opacity(0.5)); Pen.ticks(ctx, Band.middle, 78, 12, 9, 2.2, .white)
            })
            // Penanda tanggal hari ini.
            b.gauge(.day, 1, 32, steps: 31, 106, 260, 208, 208) { v in
                Circle().strokeBorder(s.main, lineWidth: 2).frame(width: 19, height: 19).offset(y: -92).rotationEffect(.degrees(v * 360)).frame(width: 208, height: 208)
            }
            b.hands(s, second: s.main, 0.85); b.date(Look(24, s.second, .rounded, .bold), 98, 96, s.main)
        },
        apple("Metropolis", 0xE5322D) { b, s in Dial(back: [rgb(0x1B241C), .black], plate: [rgb(0x35442F), rgb(0x1E291E)], marks: .minutes, numerals: .arabic, font: .wide, numberSize: 16, hand: .baton, second: rgb(0xE5322D), turned: true).draw(&b, s) },
        apple("Sederhana", 0xEFD9A8) { b, s in Dial(plate: [.black, .black], marks: .baton, hand: .baton, second: rgb(0xEFD9A8)).draw(&b, s) },
        apple("Utilitas", 0xFF9F0A) { b, s in Dial(plate: [.black, .black], marks: .minutes, numerals: .arabic, font: .system, numberSize: 24, hand: .baton, second: rgb(0xFF9F0A), info: .stats).draw(&b, s) },
        apple("Warna", 0x8F7A4C, 0xFFB454) { b, s in b.back(s.main); b.hands(s, second: s.second, 1.08) },
        apple("Kontur", 0xF6E5C3, 0xE5322D) { b, s in
            b.choose(.hour, 24) { h in
                Canvas { ctx, _ in
                    for i in 0..<12 {
                        let on = i == h % 12, l = Look(on ? 46 : 28, s.main.opacity(on ? 1 : 0.42), .rounded, on ? .black : .regular)
                        Pen.text(ctx, i == 0 ? "12" : "\(i)", l, Dial(shape: .pill).edge(Double(i) * .pi / 6, Band.middle, 106, on ? 27 : 20))
                    }
                }
            }
            b.hands(s, second: s.second, 0.75)
        },
        apple("Tipograf", 0xE5322D) { b, s in
            b.back(rgb(0x24506E))
            b.art(bigQuarters(Look(104, s.custom ? .white : rgb(0xEDE3CC), .named("Didot-Bold")), .init(width: 56, height: 112)))
            b.hands(s, .baton, .white, second: s.main)
        },
        apple("Tipograf Bulat", 0xFF6B8A) { b, s in
            b.back(rgb(0xF7D9D2))
            b.art(bigQuarters(Look(100, s.custom ? .white : rgb(0x33313F), .rounded, .black), .init(width: 60, height: 108)))
            b.hands(s, .baton, s.custom ? .white : rgb(0x8C88A3), second: s.main)
        },
        apple("Sport Analog", 0xD8FF3E) { b, s in b.art(bigQuarters(Look(108, rgb(0xE9EAEC), sporty), .init(width: 52, height: 88))); b.hands(s, second: s.main); b.date(Look(22, .white, .rounded, .bold), 98, 78, s.main); b.stat(.steps, "figure.walk", s.main, 414, Look(23, .white, .rounded, .bold)) },
        apple("Sport Hibrida", 0xFF6B3D) { b, s in
            b.art(Canvas { ctx, _ in Pen.ticks(ctx, Band.middle, 104, 60, 7, 1.4, .white.opacity(0.7)); Pen.dot(ctx, 106, 260, 90, rgb(0xD5D8DC)) })
            b.art(bigQuarters(Look(76, .black, sporty), .init(width: 48, height: 54))); b.hands(s, .baton, .white, second: s.main)
            b.date(Look(24, .white, .rounded, .bold), 98, 96, s.main); b.stat(.heart, "heart.fill", s.main, 392, Look(21, .white, .rounded, .bold)); b.stat(.steps, "figure.walk", s.main, 424, Look(21, .white, .rounded, .bold))
        },
    ]

    private static func meridian(_ b: inout FaceBuilder, _ s: Style, _ back: Color, _ ink: Color) {
        Dial(shape: .pill, back: [back, back], ink: ink, marks: .baton, hand: .baton, hands: ink, second: s.main, info: .bare) { b, s in
            let k = rgb(0x17181B), c = FaceColors.vivid
            b.day(106, 160, .white, k, 60); b.mini(.heart, "heart.fill", c.heart, 58, 260, 58, plate: k); b.mini(.battery, "bolt.fill", c.oxygen, 154, 260, 58, plate: k)
            b.put(Circle().fill(k).frame(width: 66, height: 66), 106, 360); b.rings(106, 360, 60)
        }.draw(&b, s)
    }

    // MARK: Angka dan modul

    private static let numerals: [Face] = [
        apple("Aktivitas Digital") { b, s in
            let c = FaceColors.vivid
            b.rings(106, 146, 146); b.line(Look(58, s.main, .rounded, .semibold), 240)
            b.stat(.kcal, "flame.fill", c.heart, 306, Look(36, c.heart, .rounded, .semibold)); b.stat(.steps, "figure.walk", c.steps, 348, Look(36, c.steps, .rounded, .semibold)); b.stat(.heart, "heart.fill", c.oxygen, 390, Look(36, c.oxygen, .rounded, .semibold))
        },
        apple("Aliran", 0xB184D9, 0x8A6BD1) { b, s in
            b.back(Pen.liquid(s))
            let l = Look(100, .white, .rounded, .black).fit(2, width: 178).tall(1.25).fill(.white.opacity(0.75), .white.opacity(0.35))
            b.time(l, 100, step: l.capHeight + 22)
        },
        apple("Fluks", 0x5BE38A, 0x5B78F6) { b, s in
            b.back(s.second)
            // Warna naik dari bawah selama satu menit.
            b.gauge(.second, 0, 60, steps: 30, 106, 260, 212, 520) { v in VStack(spacing: 0) { Color.clear; s.main.frame(height: 520 * v) } }
            let l = Look(100, .white, .wide, .bold).fit(2, width: 180).tall(1.9)
            b.time(l, 74, second: l.fill(.black), step: l.capHeight + 20)
        },
        apple("Angka Duo", 0xF7CDBB, 0xEA5E60) { b, s in let l = Look(100, s.main, .wide, .black).fit(2, width: 184).tall(2.2); b.time(l, 62, second: l.fill(s.second), step: l.capHeight + 14) },
        apple("Angka Duo Garis", 0x8FA7D9, 0xF2A65A) { b, s in
            var l = Look(100, s.main, .wide, .black).tall(2.1); l.kind = .outline(3); l = l.fit(2, width: 176)
            b.time(l, 66, second: l.fill(s.second), step: l.capHeight + 20)
        },
        apple("Angka Mono", 0xFCEFDC, 0xF08A4B) { b, s in
            b.choose(.hour, 24) { h in
                Canvas { ctx, _ in
                    let t = "\((h + 11) % 12 + 1)", l = Look(100, s.main, .rounded, .black), (p, _) = Look.outline(t, l.font), r = p.boundingRect
                    let w: CGFloat = t.count == 1 ? 132 : 184
                    ctx.fill(p.applying(CGAffineTransform(translationX: 106 - w / 2, y: 90).scaledBy(x: w / r.width, y: 340 / r.height).translatedBy(x: -r.minX, y: -r.minY)), with: .color(s.main))
                }
            }
            b.hands(s, .baton, .white, second: s.second)
        },
        apple("Ekstra Besar", 0x9A8250, 0x9A8250) { b, s in let l = Look(100, s.main, .system, .semibold).fit(2, width: 190).tall(1.35); b.time(l, 92, second: l.fill(s.second), step: l.capHeight + 26); b.stat(.heart, "heart.fill", s.main, 424, Look(26, s.main, .rounded, .semibold)) },
        apple("Kartu Serif", 0xFFFFFF, 0xA8F03C) { b, s in b.date(Look(20, .white, .rounded, .semibold), 100, 70); b.line(Look(64, s.main, .serif, .regular), 104); b.bars(178, s); three(&b, s, 326); b.stat(.steps, "figure.walk", s.second, 392, Look(24, .white, .rounded, .bold)) },
        apple("Kartu Emas", 0xB9964F, 0xB9964F) { b, s in b.date(Look(20, s.main, .rounded, .semibold), 100, 70); b.line(Look(62, s.main, .rounded, .medium), 104); b.bars(178, s, s.main); three(&b, s, 326, s.main); b.stat(.steps, "figure.walk", s.main, 392, Look(24, s.main, .rounded, .bold)) },
        apple("Kartu Tinggi", 0xF0EDE6, 0xA8F03C) { b, s in b.date(Look(20, .white, .rounded, .semibold), 100, 66); b.line(Look(64, s.main, .condensed, .semibold).tall(3.3), 98); three(&b, s, 306); b.stat(.steps, "figure.walk", s.second, 366, Look(26, .white, .rounded, .bold)); b.icon("moon.fill", 64, 418, 19, FaceColors.vivid.sleep); sleep(&b, Look(22, .white, .rounded, .bold), 106, 409) },
        apple("Kartu Ungu", 0xC445A8, 0xC445A8) { b, s in b.date(Look(20, s.main, .rounded, .semibold), 100, 72); b.line(Look(64, s.main, .condensed, .semibold).tall(3), 104); b.bars(290, s, s.main); b.stat(.heart, "heart.fill", s.main, 414, Look(24, s.main, .rounded, .bold)) },
        apple("Modular Ringkas", 0xFF9F0A) { b, s in
            let c = CGPoint(x: 106, y: 148)
            b.art(Canvas { ctx, _ in Pen.dot(ctx, c.x, c.y, 82, rgb(0x2B2D31)); Pen.ticks(ctx, c, 79, 60, 5, 1.1, .white.opacity(0.6)); Pen.ticks(ctx, c, 79, 12, 10, 2.6, .white) })
            b.hands(s, second: s.main, at: c, 0.8); b.day(58, 266, .white, rgb(0x1E2024), 66); b.mini(.heart, "heart.fill", FaceColors.vivid.heart, 154, 266, 66, plate: rgb(0x1E2024)); b.bars(312, s)
            b.stat(.battery, "bolt.fill", s.main, 430, Look(21, .white, .rounded, .bold), digits: 3)
        },
        apple("Modular Duo", 0xFFFFFF, 0x64D2FF) { b, s in
            b.date(Look(22, s.second, .rounded, .bold), 98, 72); b.line(Look(68, s.main, .rounded, .medium), 106); b.bars(178, s)
            card(&b, 292, 104, FaceColors.vivid.heart, s); b.icon("heart.fill", 46, 344, 30, FaceColors.vivid.heart); b.num(.heart, Look(58, .white, .rounded, .bold), 3, 74, 323, .left); b.stat(.steps, "figure.walk", FaceColors.vivid.steps, 418, Look(24, .white, .rounded, .bold))
        },
        apple("Sport Pantul", 0xD5D8DC, 0xD5D8DC) { b, s in let l = Look(100, s.main, sporty).fit(2, width: 150); b.time(l, 252 - l.capHeight, second: l.fill(s.second), step: l.capHeight + 16) },
        apple("Sport Digital", 0xEDEFF1, 0xD8FF3E) { b, s in
            let l = Look(100, s.main, sporty).fit(2, width: 170).tall(1.15)
            b.time(l, 74, step: l.capHeight + 14); three(&b, s, 86 + l.capHeight * 2 + 58)
        },
        apple("Sport Ringkas", 0xFF6B3D) { b, s in
            let c = CGPoint(x: 106, y: 150)
            b.art(Canvas { ctx, _ in
                Pen.dot(ctx, c.x, c.y, 84, rgb(0xD5D8DC))
                for (t, x, y) in [("12", 0.0, -46.0), ("3", 46, 0), ("6", 0, 46), ("9", -46, 0)] as [(String, CGFloat, CGFloat)] { Pen.text(ctx, t, Look(66, .black, sporty), .init(x: c.x + x, y: c.y + y)) }
            })
            b.hands(s, second: s.main, at: c, 0.8); b.day(58, 270, .white, rgb(0x1E2024), 66); b.put(Circle().fill(rgb(0x1E2024)).frame(width: 66, height: 66), 154, 270); b.rings(154, 270, 60); b.bars(316, s)
        },
        apple("Bola Neon", 0xDDFF45, 0x101208) { b, s in
            b.back(ZStack { s.main; Pen.globe(s.second.opacity(0.45)) })
            let ink = s.custom ? s.main : s.second, l = Look(100, ink, sporty).fit(2, width: 126)
            b.time(l, 252 - l.capHeight, step: l.capHeight + 16); b.date(Look(22, ink, .rounded, .bold), 98, 96); b.stat(.steps, "figure.walk", ink, 406, Look(23, ink, .rounded, .bold))
        },
        apple("Pesta Angka", 0xFFF3EE, 0xFFF3EE) { b, s in
            b.back(ZStack { Color.black; Pen.party })
            let l = Look(100, s.main, .rounded, .black).fit(2, width: 164)
            b.art(Canvas { ctx, _ in
                for y in [108 + l.capHeight, 280 + l.capHeight] { for x in [CGFloat(62), 150] { for d in [CGFloat(-15), 15] {
                    ctx.stroke(Path { $0.move(to: .init(x: x + d * 0.7, y: y - 6)); $0.addLine(to: .init(x: x + d, y: y + 20)) }, with: .color(rgb(0x8E8B90)), style: .init(lineWidth: 8, lineCap: .round)); Pen.oval(ctx, x + d * 1.3, y + 24, 24, 13, rgb(0xA9A6AC))
                } } }
            })
            b.time(l, 108, second: l.fill(s.second), step: 172)
        },
    ]
    private static func three(_ b: inout FaceBuilder, _ s: Style, _ y: CGFloat, _ tint: Color? = nil) {
        let c = FaceColors.vivid, k = rgb(0x1E2024)
        b.mini(.heart, "heart.fill", tint ?? c.heart, 44, y, 58, plate: k); b.mini(.kcalGoal, "flame.fill", tint ?? c.energy, 106, y, 58, plate: k); b.mini(.battery, "bolt.fill", tint ?? c.oxygen, 168, y, 58, plate: k)
    }

    // MARK: Gambar

    private static func clock(_ b: inout FaceBuilder, _ s: Style, _ c: Color? = nil, _ w: PFont.Weight = .semibold) { b.date(Look(20, c ?? s.main, .rounded, .semibold), 100, 74); b.line(Look(64, c ?? .white, .rounded, w), 106) }
    private static let pictures: [Face] = [
        apple("Seniman", 0x3A2A2A) { b, s in b.back(Pen.portrait); b.line(Look(44, s.custom ? .white : s.main, .rounded, .medium), 246) },
        apple("Bumi", 0x8FD0FF) { b, s in b.back(ZStack { Color.black; Pen.earth }); clock(&b, s) },
        apple("Saturnus", 0xF1D9A0) { b, s in b.back(ZStack { Color.black; Pen.saturn }); clock(&b, s) },
        apple("Tata Surya", 0xFFC45C) { b, s in b.back(ZStack { Color.black; Pen.system }); clock(&b, s) },
        apple("Napas", 0x6FE3D2, 0x4FA8E0) { b, s in b.back(ZStack { Color.black; Pen.breathe(s) }); b.hands(s, .thin, .white, second: nil); b.date(Look(24, .white, .rounded, .semibold), 98, 88, s.main); b.stat(.heart, "heart.fill", s.main, 412, Look(24, .white, .rounded, .semibold)) },
        apple("Kaleidoskop", 0xFFFFFF) { b, s in b.back(Pen.kaleidoscope([0x53C3CF, 0x2A7FC4, 0x0C2F9E, 0x3E9B63, 0x9BE3E0, 0x174E8C])); b.hands(s, second: s.main) },
        apple("Kaleidoskop Api", 0xFFFFFF) { b, s in b.back(Pen.kaleidoscope([0xE2711D, 0xB3261E, 0x5F0F19, 0xF6B53C, 0xFFD98A, 0x8C2F10])); b.hands(s, second: s.main) },
        apple("Unikorn", 0xF7A8D0) { b, s in b.back(Pen.pet(.unicorn)); clock(&b, s) },
        apple("Kucing", 0xFFD9B0) { b, s in b.back(Pen.pet(.cat)); clock(&b, s) },
        apple("Panda", 0x9BE3BF) { b, s in b.back(Pen.pet(.panda)); clock(&b, s) },
        apple("Anjing", 0xFFD9A0) { b, s in b.back(Pen.pet(.dog)); clock(&b, s) },
        apple("Rubah", 0xFFB27A) { b, s in b.back(Pen.pet(.fox)); clock(&b, s) },
        apple("Ubur-ubur", 0x9FE3FF) { b, s in b.back(Pen.jellyfish); clock(&b, s, nil, .light) },
        apple("Kupu-kupu", 0xFF8A2A, 0xFFD25E) { b, s in b.back(ZStack { Color.black; Pen.butterfly(s) }); clock(&b, s, nil, .light) },
        apple("Bunga", 0xFF6FA8, 0xFFD3E2) { b, s in b.back(ZStack { Color.black; Pen.flower(s, .init(x: 106, y: 332), 96) }); clock(&b, s, nil, .light) },
        apple("Mekar", 0x4F9E66, 0xE5322D) { b, s in b.back(ZStack { Color.black; Pen.flower(s, Band.middle, 100, petals: 9, flat: true) }); b.hands(s, second: s.second) },
    ]

    // MARK: Warna

    private static let colors: [Face] = [
        apple("Pelangi Analog") { b, s in
            b.back(ZStack { ForEach(0..<6, id: \.self) { i in RoundedRectangle(cornerRadius: 106).fill(Pen.rainbow[i]).frame(width: 212 - CGFloat(i) * 33, height: 520 - CGFloat(i) * 78) } }); b.hands(s, second: s.main)
        },
        apple("Pelangi Digital") { b, s in b.back(HStack(spacing: 0) { ForEach(0..<6, id: \.self) { Pen.rainbow[$0] } }); b.date(Look(22, s.main, .rounded, .bold), 98, 80); b.line(Look(66, s.main, .rounded, .semibold), 114) },
        apple("Konfeti", 0xF08A4B, 0x8A8F98) { b, s in b.back(Pen.confetti); b.hands(s, .baton, s.custom ? .white : rgb(0x3A3D44), second: s.main, 0.8); b.date(Look(22, s.custom ? .white : s.second, .rounded, .bold), 98, 164) },
        apple("Harmoni", 0xF08A4B) { b, s in b.back(Pen.patches([0xD8453A, 0xF6C565, 0x62B55F, 0x2F66AF, 0x5B3594, 0xF3D3D3, 0xB3CAD6, 0x54463D, 0x000000, 0xF28AA5], seed: 5)); b.hands(s, second: s.main) },
        apple("Kipas Cahaya") { b, s in b.back(Pen.fan); b.hands(s, second: s.main) },
        apple("Neon Pelangi", 0xFF5FA2, 0x57E5FF) { b, s in
            var l = Look(100, s.main, .rounded, .regular, kind: .glow).fit(2, width: 180).tall(1.2)
            l = l.fill(rgb(0xFFB03A), s.main, rgb(0xA66BFF), s.second)
            b.time(l, 106, second: l.fill(s.second, rgb(0x5BE38A), rgb(0xFFD25E), s.main), step: l.capHeight + 44)
        },
        apple("Benang", 0x17181B) { b, s in b.back(Pen.threads); b.hands(s, .baton, s.custom ? .white : s.main, second: rgb(0xE5322D)) },
        apple("Anyaman", 0xE5322D) { b, s in b.back(Pen.woven); b.hands(s, .baton, s.custom ? .white : .black, second: s.main) },
        apple("Pantulan", 0x63D9B4, 0x6B7FA8) { b, s in b.back(Pen.rays(s)); b.hands(s, .baton, s.main, second: .white) },
        apple("Pantulan Merah", 0xFF5A5F, 0x8C2B3D) { b, s in b.back(Pen.rays(s)); b.hands(s, .baton, .white, second: s.main) },
        apple("Garis Lebar", 0x86A8D8, 0x5B49D6) { b, s in b.back(VStack(spacing: 0) { s.main; rgb(0x1B4583); s.second }); b.hands(s, second: .white.opacity(0.8)) },
        apple("Garis Miring", 0xF6C945, 0xD8362F) { b, s in b.back(VStack(spacing: 0) { ForEach(0..<8, id: \.self) { [s.main, s.second, rgb(0x1D2B4F)][$0 % 3].frame(width: 700) } }.frame(width: 700, height: 760).rotationEffect(.degrees(-35))); b.hands(s, second: .white) },
        apple("Palet", 0xFFFFFF, 0xFFFFFF) { b, s in
            b.back(LinearGradient(colors: [rgb(0x6FA8DC), rgb(0xCFC4F5)], startPoint: .top, endPoint: .bottom))
            // Lingkaran luar mengikuti menit, lingkaran dalam mengikuti jam.
            b.gauge(.minute, 0, 60, steps: 60, 106, 260, 196, 196) { Pie(value: $0, colors: [rgb(0x6FE0DC), rgb(0xA48BFF), rgb(0xE0406F)]) }
            b.gauge(.hour, 0, 24, steps: 24, 106, 260, 116, 116) { Pie(value: ($0 * 2).truncatingRemainder(dividingBy: 1), colors: [rgb(0xF9E45B), rgb(0xFF9F5A), rgb(0xF0527A)]) }
            b.hands(s, .thin, s.main, second: s.main); b.date(Look(24, .white, .rounded, .bold), 98, 92); b.stat(.steps, "figure.walk", .white, 404, Look(24, .white, .rounded, .bold))
        },
        apple("Bersatu", 0x4F9E5F, 0xD93F3C) { b, s in
            b.back(ZStack { Color.black; Canvas { ctx, _ in Pen.poly(ctx, [(0, 0), (212, 0), (212, 234), (0, 262)], s.main); Pen.poly(ctx, [(0, 262), (212, 234), (212, 280), (0, 296)], s.second) } })
            let l = Look(100, s.custom ? .white : .black, .system, .black).fit(2, width: 158)
            b.time(l, 212 - l.capHeight, second: l.fill(s.second), step: l.capHeight + 100)
        },
        apple("Mozaik", 0xFFFFFF, 0xFFFFFF) { b, s in
            b.back(ZStack { Pen.patches([0xE63927, 0x3F8A3C, 0xEFC044, 0x245A2B, 0x8F1D1D, 0x111111], seed: 23); Color.black.opacity(0.3) })
            let l = Look(100, s.main, .rounded, .black).fit(2, width: 176).tall(1.3); b.time(l, 92, second: l.fill(s.second), step: l.capHeight + 30)
        },
        apple("Ritme", 0xFFFFFF) { b, s in b.back(ZStack { Color.black; Pen.ribbons([0xE5322D, 0xF6D44A, 0x4FB35B, 0x111111]) }); b.hands(s, second: s.main) },
        apple("Cahaya Jarum", 0x7BE08A, 0xFF5A5F) { b, s in
            // Setiap jarum memancarkan cahaya sendiri.
            for (k, c, r) in [(HandKind.hour, s.main, 60.0), (.minute, s.second, 90)] as [(HandKind, Color, CGFloat)] {
                b.hand(k, Band.middle, 204, ZStack {
                    AngularGradient(stops: [.init(color: c.opacity(0.75), location: 0), .init(color: .clear, location: 0.2), .init(color: .clear, location: 1)], center: .center, angle: .degrees(-90)).mask(RadialGradient(colors: [.white, .clear], center: .center, startRadius: 10, endRadius: 100))
                    Capsule().fill(.white).frame(width: 5, height: r).offset(y: -r / 2).shadow(color: c, radius: 5)
                })
            }
            b.hand(.second, Band.middle, 200, HandArt(style: .thin, kind: .second, color: rgb(0xF6D44A), lume: .black, reach: 80)); b.date(Look(24, .white, .rounded, .semibold), 98, 96, s.main); b.stat(.heart, "heart.fill", s.second, 404, Look(23, .white, .rounded, .semibold))
        },
    ]

    // MARK: Matahari

    private static let solar: [Face] = [
        apple("Surya Analog", 0x5E93AD, 0xFFFFFF) { b, s in
            b.back(ZStack { s.main; Color.black.opacity(0.45) })
            b.art(Canvas { ctx, _ in
                for i in 0..<60 { let a = Double(i) * .pi / 30, d = Dial(shape: .pill), p = d.edge(a, Band.middle, 106, 4), q = d.edge(a, Band.middle, 106, i % 5 == 0 ? 46 : 16); ctx.stroke(Path { $0.move(to: p); $0.addLine(to: q) }, with: .color(.white.opacity(i % 5 == 0 ? 0.85 : 0.35)), lineWidth: i % 5 == 0 ? 2 : 1) }
            })
            // Cahaya berputar satu kali dalam 24 jam.
            b.gauge(.hour, 0, 24, steps: 24, 106, 260, 212, 520) { v in AngularGradient(stops: [.init(color: .white.opacity(0.55), location: 0), .init(color: .clear, location: 0.35), .init(color: .black.opacity(0.4), location: 0.75), .init(color: .clear, location: 1)], center: .center, angle: .degrees(v * 360 + 90)) }
            b.hands(s, second: s.second); b.date(Look(22, .white, .rounded, .semibold), 98, 166)
        },
        apple("Cakram Surya", 0xF2C46B, 0x5B6FE0) { b, s in
            b.art(Canvas { ctx, _ in
                // Tengah malam di bawah, tengah hari di atas; siang kira-kira pukul 6 sampai 18.
                let r = CGRect(x: 6, y: 160, width: 200, height: 200)
                ctx.fill(Path(ellipseIn: r), with: .linearGradient(Gradient(stops: [.init(color: s.main, location: 0), .init(color: s.main.opacity(0.6), location: 0.45), .init(color: rgb(0x1B2466), location: 0.55), .init(color: rgb(0x0B1038), location: 1)]), startPoint: .init(x: 0, y: 160), endPoint: .init(x: 0, y: 360)))
                Pen.ticks(ctx, Band.middle, 98, 96, 5, 1, .white.opacity(0.5))
                for h in stride(from: 0, to: 24, by: 2) { let a = Double(h) * .pi / 12 + .pi; Pen.text(ctx, "\(h)", Look(12, .white, .rounded, .semibold), .init(x: 106 + 83 * sin(a), y: 260 - 83 * cos(a))) }
                ctx.stroke(Path(ellipseIn: .init(x: 42, y: 196, width: 128, height: 128)), with: .color(.white.opacity(0.4)), lineWidth: 1)
            })
            b.gauge(.hour, 0, 24, steps: 24, 106, 260, 156, 156) { v in Circle().fill(.white).frame(width: 16, height: 16).shadow(color: s.main, radius: 6).offset(y: -64).rotationEffect(.degrees(v * 360 + 180)).frame(width: 156, height: 156) }
            b.line(Look(35, .white, .rounded, .bold), 248); b.date(Look(24, .white, .rounded, .bold), 98, 96, s.main); b.stat(.heart, "heart.fill", s.second, 392, Look(21, .white, .rounded, .semibold)); b.stat(.steps, "figure.walk", s.main, 424, Look(21, .white, .rounded, .semibold))
        },
        apple("Grafik Surya", 0x7DB8F7) { b, s in
            b.date(Look(22, s.main, .rounded, .bold), 98, 92); b.line(Look(66, .white, .rounded, .light), 126)
            func y(_ v: Double) -> CGFloat { 80 + 52 * cos(v * 2 * .pi) }
            b.put(Canvas { ctx, _ in
                ctx.stroke(Path { p in for i in 0...100 { let v = Double(i) / 100, q = CGPoint(x: 6 + v * 200, y: y(v)); i == 0 ? p.move(to: q) : p.addLine(to: q) } }, with: .color(.white.opacity(0.45)), lineWidth: 2)
                ctx.stroke(Path { $0.move(to: .init(x: 0, y: 80)); $0.addLine(to: .init(x: 212, y: 80)) }, with: .color(.white.opacity(0.3)), lineWidth: 1)
            }.frame(width: 212, height: 160), 106, 290)
            b.gauge(.hour, 0, 24, steps: 24, 106, 290, 212, 160) { v in
                Canvas { ctx, _ in
                    let p = CGPoint(x: 6 + v * 200, y: y(v)), day = p.y < 80
                    if day { ctx.fill(Path(ellipseIn: .init(x: p.x - 60, y: p.y - 60, width: 120, height: 120)), with: .radialGradient(Gradient(colors: [s.main.opacity(0.8), .clear]), center: p, startRadius: 4, endRadius: 60)) }
                    Pen.dot(ctx, p.x, p.y, 7, day ? .white : rgb(0x6B7280))
                }
            }
            b.stat(.steps, "figure.walk", s.main, 398, Look(23, .white, .rounded, .semibold))
        },
    ]
}

private struct Pie: View {
    let value: Double
    let colors: [Color]
    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height / 2), r = s.width / 2
            ctx.fill(Path(ellipseIn: .init(origin: .zero, size: s)), with: .color(.white.opacity(0.22)))
            ctx.fill(Path { $0.move(to: c); $0.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * value), clockwise: false); $0.closeSubpath() }, with: .conicGradient(Gradient(colors: colors), center: c, angle: .degrees(-90)))
        }
    }
}
