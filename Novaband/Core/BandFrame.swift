import Foundation

/// Semua yang perlu diketahui layar band. Kelak inilah isi pesan yang dikirim lewat Bluetooth;
/// pratinjau menggambar dari data yang sama supaya keduanya tidak berbeda.
struct BandFrame: Codable, Equatable {
    enum Stage: String, Codable { case cruise, prepare, now }

    var maneuver: Maneuver
    var street: String
    var distance: Double
    var stage: Stage
    var next: Maneuver?
    var nextGap: Double?
    var remaining: Double
    var eta: Date
    var progress: Double

    static let sample = BandFrame(maneuver: .right, street: "Jalan Ir. H. Djuanda", distance: 150, stage: .prepare,
                                  next: .left, nextGap: 80, remaining: 2000,
                                  eta: Date().addingTimeInterval(300), progress: 0.45)
}

enum Fmt {
    static func distance(_ m: Double) -> (value: String, unit: String) {
        if m < 995 {
            let step = m < 100 ? 5.0 : 10.0
            return (String(Int((max(m, 0) / step).rounded() * step)), "m")
        }
        let km = m / 1000
        let s = String(format: km < 10 ? "%.1f" : "%.0f", locale: Locale(identifier: "id_ID"), km)
        return (s, "km")
    }
    static func text(_ m: Double) -> String { let d = distance(m); return "\(d.value) \(d.unit)" }

    static func clock(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    static func duration(_ s: Double) -> String {
        let m = max(1, Int((s / 60).rounded()))
        return m < 60 ? "\(m) mnt" : "\(m / 60) j \(m % 60) mnt"
    }
    static func street(_ s: String) -> String { s.replacingOccurrences(of: "Jalan ", with: "Jl. ") }
}
