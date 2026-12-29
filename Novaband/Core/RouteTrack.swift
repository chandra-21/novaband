import CoreLocation

/// Rute yang sudah diolah: titik-titik, jarak kumulatif, dan belokan pada jaraknya.
struct RouteTrack {
    struct Turn { let maneuver: Maneuver; let street: String; let at: Double }
    struct Leg { let coords: [CLLocationCoordinate2D]; let instruction: String }
    struct Fix { let along: Double; let offset: Double }

    static let nowDistance = 50.0

    let coords: [CLLocationCoordinate2D]
    let cumulative: [Double]
    let turns: [Turn]
    let duration: Double
    var length: Double { cumulative.last ?? 0 }

    /// Pada data Apple, petunjuk berlaku di AKHIR setiap segmen.
    init?(legs: [Leg], duration: Double) {
        var pts: [CLLocationCoordinate2D] = [], cum: [Double] = []
        var marks: [(text: String, at: Double)] = []
        for leg in legs {
            for c in leg.coords {
                if let last = pts.last {
                    let d = Geo.distance(last, c)
                    if d < 0.05 { continue }
                    cum.append(cum.last! + d)
                } else { cum.append(0) }
                pts.append(c)
            }
            if !leg.instruction.isEmpty, let at = cum.last, at > 0 { marks.append((leg.instruction, at)) }
        }
        guard pts.count > 1 else { return nil }
        coords = pts; cumulative = cum; self.duration = duration

        let total = cum.last!
        var result: [Turn] = []
        for m in marks where m.at < total - 1 {
            let before = Geo.bearing(Self.point(pts, cum, m.at - 25), Self.point(pts, cum, m.at - 2))
            let after = Geo.bearing(Self.point(pts, cum, m.at + 2), Self.point(pts, cum, m.at + 25))
            result.append(Turn(maneuver: Maneuver(instruction: m.text, angle: Geo.turn(from: before, to: after), isLast: false),
                               street: Maneuver.split(m.text).street, at: m.at))
        }
        result.append(Turn(maneuver: .arrive, street: "", at: total))
        turns = result
    }

    private static func segment(_ cum: [Double], _ d: Double) -> Int {
        var lo = 0, hi = cum.count - 1
        while hi - lo > 1 { let mid = (lo + hi) / 2; if cum[mid] <= d { lo = mid } else { hi = mid } }
        return lo
    }
    private static func point(_ pts: [CLLocationCoordinate2D], _ cum: [Double], _ d: Double) -> CLLocationCoordinate2D {
        let d = min(max(d, 0), cum.last!), i = segment(cum, d)
        return Geo.interpolate(pts[i], pts[i + 1], (d - cum[i]) / (cum[i + 1] - cum[i]))
    }
    func point(at d: Double) -> CLLocationCoordinate2D { Self.point(coords, cumulative, d) }

    /// Arah jalan, dirata-ratakan sedikit ke depan supaya peta tidak bergetar.
    func heading(at d: Double) -> Double {
        let a = min(d, length - 1)
        return Geo.bearing(point(at: max(a - 4, 0)), point(at: min(a + 12, length)))
    }

    /// Mencari posisi di rute. Dicari di sekitar posisi terakhir dulu, supaya tidak meloncat
    /// ke lajur seberang pada jalan yang dilewati dua kali (misalnya setelah putar balik).
    func locate(_ p: CLLocationCoordinate2D, last: Double?) -> Fix {
        if let last {
            let near = nearest(p, in: (last - 40)...(last + 400), expected: last)
            if near.offset < 40 { return near }
        }
        return nearest(p, in: 0...length)
    }

    /// `expected` memberi sedikit penalti pada titik yang jauh dari posisi terakhir (5 m per 100 m),
    /// karena GPS sering lebih dekat ke lajur seberang daripada ke lajur sendiri.
    private func nearest(_ p: CLLocationCoordinate2D, in range: ClosedRange<Double>, expected: Double? = nil) -> Fix {
        var best = Fix(along: 0, offset: .infinity), bestScore = Double.infinity
        for i in 0..<(coords.count - 1) where cumulative[i + 1] >= range.lowerBound && cumulative[i] <= range.upperBound {
            let b = Geo.offset(coords[i + 1], from: coords[i]), q = Geo.offset(p, from: coords[i])
            let len2 = b.x * b.x + b.y * b.y
            let t = min(max((q.x * b.x + q.y * b.y) / len2, 0), 1)
            let off = hypot(q.x - b.x * t, q.y - b.y * t)
            let along = cumulative[i] + (cumulative[i + 1] - cumulative[i]) * t
            let score = off + (expected.map { abs(along - $0) * 0.05 } ?? 0)
            if score < bestScore { bestScore = score; best = Fix(along: along, offset: off) }
        }
        return best
    }

    func turnIndex(after along: Double) -> Int {
        turns.firstIndex { $0.at > along + 3 } ?? turns.count - 1
    }

    func frame(at along: Double, prepare: Double = 200, now: Date = Date()) -> BandFrame {
        let i = turnIndex(after: along), t = turns[i]
        let d = max(t.at - along, 0), rest = max(length - along, 0)
        let next = i + 1 < turns.count ? turns[i + 1] : nil
        return BandFrame(maneuver: t.maneuver, street: t.street, distance: d,
                         stage: d <= Self.nowDistance ? .now : d <= prepare ? .prepare : .cruise,
                         next: next?.maneuver, nextGap: next.map { $0.at - t.at },
                         remaining: rest, eta: now.addingTimeInterval(duration * rest / length),
                         progress: along / length)
    }
}

/// Memutuskan kapan band bergetar: sekali saat bersiap, sekali saat belok.
struct AlertPlanner {
    private var fired: [Int: BandFrame.Stage] = [:]

    mutating func alert(turn: Int, stage: BandFrame.Stage) -> BandFrame.Stage? {
        guard stage != .cruise, fired[turn] != stage, fired[turn] != .now else { return nil }
        fired[turn] = stage
        return stage
    }
}
