import MapKit
import SwiftUI

@main @MainActor struct Checks {
    static var failed = 0
    static let monas = CLLocationCoordinate2D(latitude: -6.1754, longitude: 106.8272)
    static func check(_ ok: Bool, _ name: String) { print(ok ? "ok   " : "GAGAL", name); if !ok { failed += 1 } }

    static func main() async {
        logic()
        await live(out: CommandLine.arguments[1])
        print(failed == 0 ? "SEMUA LULUS" : "\(failed) GAGAL")
        exit(failed == 0 ? 0 : 1)
    }

    static func at(_ x: Double, _ y: Double) -> CLLocationCoordinate2D {
        let o = monas
        return .init(latitude: o.latitude + y / Geo.metersPerDegree,
                     longitude: o.longitude + x / (Geo.metersPerDegree * cos(o.latitude * .pi / 180)))
    }

    static func logic() {
        func m(_ s: String, _ a: Double = 0) -> Maneuver { .init(instruction: s, angle: a, isLast: false) }
        check(m("Belok kiri ke Jalan Medan Merdeka Barat") == .left, "belok kiri")
        check(m("Belok kiri ke Jalan Kanan Raya") == .left, "nama jalan tidak mengecoh arah")
        check(m("Di bundaran, ambil jalan keluar kedua ke Jalan Thamrin") == .roundabout, "bundaran")
        check(m("Putar balik") == .uTurn, "putar balik")
        check(m("Tetap di kanan ke Jalan Rasuna Said") == .slightRight, "tetap di kanan")
        check(m("Tetap ke kiri") == .slightLeft, "'ke kiri' bukan nama jalan")
        check(m("???", 90) == .right && m("???", -90) == .left && m("???", 3) == .straight, "cadangan dari geometri")
        check(Maneuver.split("Belok kiri ke Jalan Medan Merdeka Barat").street == "Jalan Medan Merdeka Barat", "nama jalan")
        check(Fmt.text(148) == "150 m" && Fmt.text(2040) == "2,0 km" && Fmt.text(997) == "1,0 km", "format jarak")

        // 500 m ke utara, putar balik di lajur sebelah (8 m), 300 m ke selatan.
        let t = RouteTrack(legs: [.init(coords: [at(0, 0), at(0, 500)], instruction: "Putar balik"),
                                  .init(coords: [at(0, 500), at(8, 500), at(8, 200)], instruction: "Tiba")], duration: 100)!
        check(abs(t.length - 808) < 2, "panjang rute")
        check(abs(t.locate(at(5, 300), last: 290).along - 300) < 2, "tidak loncat ke lajur seberang (pergi)")
        check(abs(t.locate(at(3, 300), last: 700).along - 708) < 2, "tidak loncat ke lajur seberang (pulang)")
        check(t.locate(at(200, 300), last: 290).offset > 150, "keluar rute terdeteksi")
        check(t.frame(at: 100).stage == .cruise && t.frame(at: 350).stage == .prepare && t.frame(at: 460).stage == .now, "tahap peringatan")
        check(abs(t.heading(at: 100)) < 1 || abs(t.heading(at: 100) - 360) < 1, "arah utara")
        var p = AlertPlanner(), n = 0
        for d in stride(from: 0.0, to: 808, by: 1) { if p.alert(turn: t.turnIndex(after: d), stage: t.frame(at: d).stage) != nil { n += 1 } }
        check(n == 4, "getar tepat dua kali per belokan (\(n))")
    }

    static func live(out: String) async {
        let model = NavModel(notifications: false)
        func gps(_ c: CLLocationCoordinate2D) {
            model.receive(CLLocation(coordinate: c, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5, timestamp: Date()))
        }
        await model.setDestination(.init(latitude: -6.2297, longitude: 106.8295), name: "Kuningan")
        check(model.phase == .idle && model.error != nil, "tanpa lokasi: ada pesan, rute tidak dibuat")
        model.error = nil
        gps(monas)
        await model.setDestination(.init(latitude: -6.2297, longitude: 106.8295), name: "Kuningan")
        check(model.phase == .preview, "rute sungguhan didapat \(model.error ?? "")")
        guard let r = model.route else { return }
        for s in r.steps where !s.instructions.isEmpty {
            print("      ", Maneuver(instruction: s.instructions, angle: 0, isLast: false).label, "|", Maneuver.split(s.instructions).street, "<-", s.instructions)
        }
        await model.navigate()
        let line = RouteTrack(legs: [.init(coords: (0..<r.polyline.pointCount).map { r.polyline.points()[$0].coordinate }, instruction: "")], duration: 1)!
        var driven = 0.0
        var shots = 0, seen = Set<String>()
        for _ in 0..<1200 where shots < 5 {
            try? await Task.sleep(for: .milliseconds(100))
            driven = min(driven + 5, line.length); gps(line.point(at: driven))
            guard let f = model.frame, let map = model.miniMap, map.tile != nil else { continue }
            let key = "\(f.stage)-\(f.maneuver)"
            if seen.contains(key) || (f.street.isEmpty && f.stage != .cruise) { continue }
            seen.insert(key); shots += 1
            let row = HStack(spacing: 24) {
                ForEach(BandStyle.allCases) { BandMockup(screen: BandScreen(frame: f, style: $0, map: map), scale: 1) }
            }.padding(24).background(Color(white: 0.35))
            let img = ImageRenderer(content: row)
            if let cg = img.cgImage {
                try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(out)/band-\(shots)-\(key).png"))
            }
        }
        check(shots >= 3, "layar band tergambar dengan peta (\(shots))")
        for _ in 0..<5 { gps(.init(latitude: -6.1890, longitude: 106.8400)) }
        for _ in 0..<100 where model.route === r { try? await Task.sleep(for: .milliseconds(100)) }
        check(model.route !== r && model.phase == .navigating, "keluar rute: rute baru dibuat")
        model.stop()
        check(model.phase == .idle && model.frame == nil, "akhiri membersihkan keadaan")
    }
}
