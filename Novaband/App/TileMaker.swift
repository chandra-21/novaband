import MapKit
import SwiftUI

/// Mengambil potret Apple Maps gelap untuk peta mini.
enum TileMaker {
    static let size: CGFloat = 700

    static func make(center: CLLocationCoordinate2D, heading: Double) async -> MapTile? {
        let o = MKMapSnapshotter.Options()
        o.size = CGSize(width: size, height: size)
        o.camera = MKMapCamera(lookingAtCenter: center, fromDistance: 1500, pitch: 0, heading: heading)
        let config = MKStandardMapConfiguration(elevationStyle: .flat)
        config.pointOfInterestFilter = .excludingAll
        o.preferredConfiguration = config
        #if os(iOS)
        o.traitCollection = UITraitCollection { $0.userInterfaceStyle = .dark; $0.displayScale = 1 }
        #else
        o.appearance = NSAppearance(named: .darkAqua)
        #endif
        guard let snap = try? await MKMapSnapshotter(options: o).start() else { return nil }

        // Skala diukur dari hasil potret, bukan ditebak dari tinggi kamera.
        let north = CLLocationCoordinate2D(latitude: center.latitude + 100 / Geo.metersPerDegree, longitude: center.longitude)
        let a = snap.point(for: center), b = snap.point(for: north)
        let points = hypot(a.x - b.x, a.y - b.y)
        guard points > 1 else { return nil }
        #if os(iOS)
        let image = Image(uiImage: snap.image)
        #else
        let image = Image(nsImage: snap.image)
        #endif
        return MapTile(image: image, size: size, center: center, heading: heading, metersPerPoint: 100 / points)
    }
}
