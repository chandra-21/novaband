import CoreLocation
import Foundation
import Observation

struct Place: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case home, work, parking, favorite, recent
        var symbol: String {
            switch self {
            case .home: "house.fill"
            case .work: "briefcase.fill"
            case .parking: "parkingsign"
            case .favorite: "star.fill"
            case .recent: "clock"
            }
        }
    }
    var id = UUID()
    var kind: Kind
    var name: String
    var latitude: Double
    var longitude: Double
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    var title: String {
        switch kind {
        case .home: "Rumah"
        case .work: "Kantor"
        case .parking: "Parkir"
        default: name
        }
    }
}

/// Tempat tersimpan, hanya di iPhone ini.
@MainActor @Observable
final class PlaceStore {
    private(set) var places: [Place] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(places), forKey: "places") }
    }

    init() {
        places = UserDefaults.standard.data(forKey: "places")
            .flatMap { try? JSONDecoder().decode([Place].self, from: $0) } ?? []
    }

    var sorted: [Place] {
        let order: [Place.Kind] = [.home, .work, .parking, .favorite, .recent]
        return order.flatMap { k in places.filter { $0.kind == k } }
    }

    func save(_ kind: Place.Kind, name: String, at c: CLLocationCoordinate2D) {
        var list = places
        switch kind {
        case .home, .work, .parking: list.removeAll { $0.kind == kind }
        case .favorite, .recent: list.removeAll { $0.kind == kind && Geo.distance($0.coordinate, c) < 30 }
        }
        // Tempat yang sudah tersimpan tidak perlu muncul lagi di riwayat.
        if kind == .recent, list.contains(where: { $0.kind != .parking && Geo.distance($0.coordinate, c) < 30 }) { return }
        if kind != .recent, kind != .parking { list.removeAll { $0.kind == .recent && Geo.distance($0.coordinate, c) < 30 } }
        list.insert(Place(kind: kind, name: name, latitude: c.latitude, longitude: c.longitude), at: 0)
        let extra = list.filter { $0.kind == .recent }.dropFirst(5).map(\.id)
        places = list.filter { !extra.contains($0.id) }
    }

    func remove(_ p: Place) { places.removeAll { $0.id == p.id } }
}
