import SwiftUI

extension Fmt {
    static func number(_ v: Double?) -> String {
        v.map { Int($0.rounded()).formatted(.number.locale(Locale(identifier: "id_ID"))) } ?? "--"
    }
    static func sleep(_ h: Double?) -> String {
        guard let h else { return "--" }
        let m = Int((h * 60).rounded())
        return "\(m / 60)j \(m % 60)m"
    }
}

struct FaceColors {
    let heart, steps, energy, sleep, oxygen: Color
    static let vivid = FaceColors(heart: Color(red: 1, green: 0.22, blue: 0.37), steps: Color(red: 0.55, green: 0.98, blue: 0.2),
                                  energy: Color(red: 1, green: 0.55, blue: 0.1), sleep: Color(red: 0.62, green: 0.45, blue: 1),
                                  oxygen: Color(red: 0.2, green: 0.85, blue: 1))
    init(heart: Color, steps: Color, energy: Color, sleep: Color, oxygen: Color) {
        self.heart = heart; self.steps = steps; self.energy = energy; self.sleep = sleep; self.oxygen = oxygen
    }
}

// MARK: Komponen

struct GlowRing: View {
    let value: Double
    let color: Color
    let width: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.2), lineWidth: width)
            Circle().trim(from: 0, to: min(max(value, 0.012), 1))
                .stroke(AngularGradient(colors: [color.opacity(0.55), color], center: .center, startAngle: .zero, endAngle: .degrees(360 * min(max(value, 0.05), 1))),
                        style: .init(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.7), radius: width * 0.4)
        }.padding(width * 0.8) // ruang untuk pendar
    }
}

/// Kurva detak jantung sepanjang hari, 0-24.
struct HeartCurve: View {
    let beats: [HealthSnapshot.Beat]
    let color: Color

    var body: some View {
        Canvas { ctx, s in
            for i in 0...4 {
                let x = s.width * CGFloat(i) / 4
                ctx.stroke(Path { $0.move(to: .init(x: x, y: 0)); $0.addLine(to: .init(x: x, y: s.height)) }, with: .color(.gray.opacity(0.3)), style: .init(lineWidth: 1, dash: [2, 4]))
            }
            guard let low = beats.map(\.bpm).min(), let high = beats.map(\.bpm).max() else { return }
            let span = max(high - low, 20)
            let pts = beats.map { b in
                CGPoint(x: s.width * b.hour / 24, y: s.height - 5 - (s.height - 12) * (b.bpm - low) / span)
            }
            var line = Path()
            line.move(to: pts[0])
            for i in pts.indices.dropFirst() {
                let a = pts[i - 1], b = pts[i], m = (a.x + b.x) / 2
                line.addCurve(to: b, control1: .init(x: m, y: a.y), control2: .init(x: m, y: b.y))
            }
            var area = line
            area.addLine(to: .init(x: pts[pts.count - 1].x, y: s.height)); area.addLine(to: .init(x: pts[0].x, y: s.height)); area.closeSubpath()
            ctx.fill(area, with: .linearGradient(Gradient(colors: [color.opacity(0.5), .clear]), startPoint: .zero, endPoint: .init(x: 0, y: s.height)))
            ctx.stroke(line, with: .color(color), style: .init(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            let p = pts[pts.count - 1]
            ctx.fill(Path(ellipseIn: .init(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(.white))
        }
    }
}

/// Gelombang EKG hiasan; iramanya mengikuti detak jantung.
struct PulseWave: View {
    let bpm: Double?
    let color: Color

    var body: some View {
        Canvas { ctx, s in
            let beats = min(max((bpm ?? 60) / 22, 2), 7), mid = s.height * 0.62
            var p = Path()
            for i in 0...Int(s.width / 1.5) {
                let x = CGFloat(i) * 1.5, t = (x / s.width * beats).truncatingRemainder(dividingBy: 1)
                func bump(_ c: Double, _ w: Double, _ a: Double) -> Double { a * exp(-pow((t - c) / w, 2)) }
                let v = bpm == nil ? 0 : bump(0.2, 0.04, 0.1) + bump(0.36, 0.012, -0.14) + bump(0.4, 0.014, 0.95) + bump(0.44, 0.014, -0.32) + bump(0.64, 0.06, 0.2)
                let pt = CGPoint(x: x, y: mid - v * s.height * 0.6)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            ctx.drawLayer { l in l.addFilter(.blur(radius: 7)); l.stroke(p, with: .color(color.opacity(0.9)), lineWidth: 6) }
            ctx.stroke(p, with: .linearGradient(Gradient(colors: [color.opacity(0.15), color, .white]), startPoint: .zero, endPoint: .init(x: s.width, y: 0)),
                       style: .init(lineWidth: 3, lineJoin: .round))
        }
    }
}
