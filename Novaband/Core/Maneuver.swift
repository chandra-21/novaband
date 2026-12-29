import Foundation

enum Maneuver: String, Codable {
    case straight, slightLeft, left, slightRight, right, uTurn, roundabout, arrive

    var label: String {
        switch self {
        case .straight: "Lurus"
        case .slightLeft: "Ambil kiri"
        case .left: "Belok kiri"
        case .slightRight: "Ambil kanan"
        case .right: "Belok kanan"
        case .uTurn: "Putar balik"
        case .roundabout: "Masuk bundaran"
        case .arrive: "Tiba di tujuan"
        }
    }

    var symbol: String {
        switch self {
        case .straight: "arrow.up"
        case .slightLeft: "arrow.up.left"
        case .left: "arrow.turn.up.left"
        case .slightRight: "arrow.up.right"
        case .right: "arrow.turn.up.right"
        case .uTurn: "arrow.uturn.down"
        case .roundabout: "arrow.triangle.2.circlepath"
        case .arrive: "flag.checkered"
        }
    }

    /// Panah teks untuk notifikasi.
    var arrow: String {
        switch self {
        case .straight: "↑"
        case .slightLeft: "↖"
        case .left: "←"
        case .slightRight: "↗"
        case .right: "→"
        case .uTurn: "↩"
        case .roundabout: "↻"
        case .arrive: "◎"
        }
    }

    /// Teks Apple Maps jadi acuan utama. `angle` (sudut belok dari geometri) hanya dipakai
    /// bila teksnya tidak dikenali, karena simpul jalan sering membuat sudutnya meleset.
    init(instruction: String, angle: Double, isLast: Bool) {
        if isLast { self = .arrive; return }
        // Nama jalan dibuang dulu: "ke Jalan Kanan Raya" bukan petunjuk belok.
        let s = Self.split(instruction).action.lowercased()
        func has(_ words: String...) -> Bool { words.contains { s.contains($0) } }

        if has("bundaran", "roundabout", "rotary") { self = .roundabout; return }
        if has("putar balik", "putar arah", "u-turn") { self = .uTurn; return }
        let slight = has("ambil", "tetap", "serong", "sedikit", "agak", "jalur", "keep", "bear", "slight", "exit", "keluar")
        if has("kiri", "left") { self = slight ? .slightLeft : .left; return }
        if has("kanan", "right") { self = slight ? .slightRight : .right; return }
        if has("lurus", "straight", "continue", "lanjut") { self = .straight; return }

        switch angle {
        case ..<(-150): self = .uTurn
        case ..<(-50): self = .left
        case ..<(-20): self = .slightLeft
        case ...20: self = .straight
        case ...50: self = .slightRight
        case ...150: self = .right
        default: self = .uTurn
        }
    }

    /// Memisahkan "Belok kiri ke Jalan X" menjadi aksi dan nama jalan.
    static func split(_ instruction: String) -> (action: String, street: String) {
        for sep in [" ke arah ", " menuju ", " ke Jalan ", " ke Jl", " onto ", " toward ", " ke "] {
            guard let r = instruction.range(of: sep) else { continue }
            var street = String(instruction[r.upperBound...])
            if sep == " ke Jalan " { street = "Jalan " + street }
            if sep == " ke Jl" { street = "Jl" + street }
            // "Tetap ke kiri": yang mengikuti "ke" adalah arah, bukan jalan.
            let first = street.split(separator: " ").first?.lowercased() ?? ""
            if ["kiri", "kanan"].contains(first) { continue }
            return (String(instruction[..<r.lowerBound]), street)
        }
        return (instruction, "")
    }
}
