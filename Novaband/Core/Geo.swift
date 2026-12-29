import CoreLocation

/// Hitungan jarak dan arah pada bidang datar; cukup teliti untuk skala kota.
enum Geo {
    static let metersPerDegree = 111_320.0

    /// Posisi `p` relatif terhadap `origin`, dalam meter (x = timur, y = utara).
    static func offset(_ p: CLLocationCoordinate2D, from origin: CLLocationCoordinate2D) -> CGPoint {
        CGPoint(x: (p.longitude - origin.longitude) * metersPerDegree * cos(origin.latitude * .pi / 180),
                y: (p.latitude - origin.latitude) * metersPerDegree)
    }

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let d = offset(b, from: a)
        return hypot(d.x, d.y)
    }

    /// Arah kompas 0..<360 dari a ke b.
    static func bearing(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let d = offset(b, from: a)
        let deg = atan2(d.x, d.y) * 180 / .pi
        return deg < 0 ? deg + 360 : deg
    }

    /// Selisih sudut bertanda, -180...180. Positif = ke kanan.
    static func turn(from a: Double, to b: Double) -> Double {
        var d = (b - a).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }

    static func interpolate(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D, _ t: Double) -> CLLocationCoordinate2D {
        .init(latitude: a.latitude + (b.latitude - a.latitude) * t,
              longitude: a.longitude + (b.longitude - a.longitude) * t)
    }
}
