import MapKit
import Observation
import SwiftUI

@MainActor @Observable
final class NavModel: NSObject {
    enum Phase { case idle, preview, navigating, arrived }

    var query = "" { didSet { queryChanged() } }
    private(set) var results: [MKLocalSearchCompletion] = []
    private(set) var phase: Phase = .idle
    private(set) var destinationName = ""
    private(set) var destination: CLLocationCoordinate2D?
    private(set) var route: MKRoute?
    private(set) var frame: BandFrame?
    private(set) var miniMap: MiniMapData?
    private(set) var position: CLLocationCoordinate2D?
    private(set) var heading = 0.0
    private(set) var busy = false
    var error: String?
    var avoidTolls = true {
        didSet { if phase == .preview, avoidTolls != oldValue { Task { await planRoute() } } }
    }
    /// km/jam dari GPS; nil bila belum terbaca.
    private(set) var speed: Double?
    /// Dipanggil setelah tujuan dipilih dari pencarian, untuk riwayat.
    @ObservationIgnored var onSearchChosen: ((String, CLLocationCoordinate2D) -> Void)?
    /// Peta mini di band.
    @ObservationIgnored var bandMap: BandMap?
    /// Benar setelah titik GPS pertama diterima.
    private(set) var located = false
    private(set) var locationProblem: String?
    var currentLocation: CLLocationCoordinate2D? { user?.coordinate }

    private let completer = MKLocalSearchCompleter()
    private let location = CLLocationManager()
    private let notifier: Notifier?
    private let speaker: Speaker?
    @ObservationIgnored private var overspeed = false
    @ObservationIgnored private var user: CLLocation?
    @ObservationIgnored private var track: RouteTrack?
    @ObservationIgnored private var along = 0.0
    @ObservationIgnored private var planner = AlertPlanner()
    @ObservationIgnored private var offRouteCount = 0
    @ObservationIgnored private var rerouting = false
    @ObservationIgnored private var tile: MapTile?
    @ObservationIgnored private var tileBusy = false
    /// Naik setiap kali rute diganti atau dibatalkan, supaya jawaban lama yang telat diabaikan.
    @ObservationIgnored private var generation = 0

    init(notifications: Bool = true) {
        Settings.registerDefaults()
        notifier = notifications ? Notifier() : nil
        speaker = notifications ? Speaker() : nil
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
        location.delegate = self
        location.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        location.activityType = .automotiveNavigation
    }

    func start() {
        location.requestWhenInUseAuthorization()
        // Posisi terakhir yang masih baru dipakai dulu supaya peta langsung ke tempat Anda.
        if user == nil, let last = location.location, last.timestamp.timeIntervalSinceNow > -300 { receive(last) }
        location.startUpdatingLocation()
    }

    // MARK: Cari tujuan

    private func queryChanged() {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { completer.cancel(); results = [] } else { completer.queryFragment = q }
    }

    func choose(_ c: MKLocalSearchCompletion) async {
        busy = true; defer { busy = false }
        do {
            let r = try await MKLocalSearch(request: .init(completion: c)).start()
            guard let item = r.mapItems.first else { error = "Tempat tidak ditemukan."; return }
            onSearchChosen?(c.title, item.placemark.coordinate)
            await setDestination(item.placemark.coordinate, name: c.title)
        } catch { self.error = "Pencarian gagal. Periksa koneksi internet." }
    }

    func setDestination(_ c: CLLocationCoordinate2D, name: String) async {
        destination = c; destinationName = name
        query = ""
        await planRoute()
    }

    private func planRoute() async {
        guard let destination else { return }
        guard let user else {
            reportNoLocation()
            return
        }
        generation += 1
        let gen = generation
        busy = true; defer { busy = false }
        do {
            let r = try await directions(from: user.coordinate, to: destination)
            guard gen == generation else { return }
            try use(r)
            phase = .preview
        } catch {
            guard gen == generation else { return }
            self.error = "Rute tidak ditemukan. Periksa internet atau coba tujuan lain."
        }
    }

    func reportNoLocation() {
        error = "Lokasi Anda belum terbaca. Pastikan izin lokasi untuk Novaband aktif di Pengaturan, lalu coba lagi."
    }

    func sendTestNotification() async {
        guard let notifier else { return }
        guard await notifier.requestPermission() else {
            error = "Izin notifikasi belum diberikan. Aktifkan di Pengaturan > Novaband."
            return
        }
        notifier.send(title: "→ Belok kanan 200 m", body: "Uji dari Novaband", after: 5)
    }

    private func setKeepAwake(_ on: Bool) {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = on
        #endif
    }

    private func directions(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) async throws -> MKRoute {
        let q = MKDirections.Request()
        q.source = MKMapItem(placemark: MKPlacemark(coordinate: a))
        q.destination = MKMapItem(placemark: MKPlacemark(coordinate: b))
        q.transportType = .automobile
        q.tollPreference = avoidTolls ? .avoid : .any
        guard let r = try await MKDirections(request: q).calculate().routes.first else { throw CocoaError(.featureUnsupported) }
        return r
    }

    private func use(_ r: MKRoute) throws {
        let legs = r.steps.map { s in
            RouteTrack.Leg(coords: (0..<s.polyline.pointCount).map { s.polyline.points()[$0].coordinate },
                           instruction: s.instructions)
        }
        guard let t = RouteTrack(legs: legs, duration: r.expectedTravelTime) else { throw CocoaError(.featureUnsupported) }
        route = r; track = t; along = 0; planner = AlertPlanner(); offRouteCount = 0
        bandMap?.setRoute(t, legs.flatMap(\.coords))
        refresh()
    }

    /// Rute Apple bisa saja tetap lewat tol walau diminta menghindar.
    var routeHasTolls: Bool { route?.hasTolls ?? false }

    // MARK: Navigasi

    func navigate() async {
        guard track != nil else { return }
        if Settings.notify, let notifier, await !notifier.requestPermission() {
            error = "Izin notifikasi belum diberikan, jadi petunjuk tidak akan muncul sebagai notifikasi."
        }
        guard phase == .preview, track != nil else { return }
        phase = .navigating
        overspeed = false
        bandMap?.begin()
        setKeepAwake(Settings.keepAwake)
        #if os(iOS)
        location.allowsBackgroundLocationUpdates = true
        location.pausesLocationUpdatesAutomatically = false
        #endif
        if let user { follow(user) }
    }

    func stop() {
        generation += 1
        #if os(iOS)
        location.allowsBackgroundLocationUpdates = false
        #endif
        notifier?.clear()
        speaker?.stop()
        bandMap?.end()
        setKeepAwake(false)
        phase = .idle; rerouting = false
        route = nil; track = nil; frame = nil; miniMap = nil; position = nil; destination = nil; tile = nil
    }

    /// Pintu masuk semua titik GPS.
    func receive(_ l: CLLocation) {
        if user == nil {
            completer.region = MKCoordinateRegion(center: l.coordinate, latitudinalMeters: 60_000, longitudinalMeters: 60_000)
        }
        user = l
        located = true
        speed = l.speed >= 0 ? l.speed * 3.6 : nil
        checkSpeed()
        follow(l)
    }

    /// Sekali peringatan tiap kali melewati batas; siap lagi setelah melambat.
    private func checkSpeed() {
        let limit = Settings.speedLimit
        guard phase == .navigating, limit > 0, let speed else { return }
        if speed < limit - 2 { overspeed = false }
        guard speed > limit + 3, !overspeed else { return }
        overspeed = true
        if Settings.notify { notifier?.send(title: "⚠ Terlalu cepat", body: "\(Int(speed)) km/j, batas Anda \(Int(limit)) km/j") }
        if Settings.voice { speaker?.say("Kurangi kecepatan") }
    }

    private func follow(_ l: CLLocation) {
        guard phase == .navigating, !rerouting, let track, l.horizontalAccuracy >= 0, l.horizontalAccuracy < 65 else { return }
        let fix = track.locate(l.coordinate, last: along)
        if fix.offset > max(45, l.horizontalAccuracy * 1.5) {
            offRouteCount += 1
            if offRouteCount >= 4 { reroute(from: l) }
            return
        }
        offRouteCount = 0
        advance(to: fix.along)
    }

    private func reroute(from l: CLLocation) {
        guard let destination else { return }
        rerouting = true
        let gen = generation
        Task {
            do {
                let r = try await directions(from: l.coordinate, to: destination)
                guard gen == generation else { return }
                try use(r)
            } catch {
                guard gen == generation else { return }
                self.error = "Keluar rute dan rute baru gagal diambil. Mencoba lagi."
                offRouteCount = 0
                try? await Task.sleep(for: .seconds(10))
            }
            if gen == generation { rerouting = false }
        }
    }

    private func advance(to d: Double) {
        guard let track else { return }
        along = d
        refresh()
        guard let frame else { return }
        if planner.alert(turn: track.turnIndex(after: along), stage: frame.stage) != nil {
            // Selama peta tampil di band, cukup getar: notifikasi akan menutupi petanya.
            if bandMap?.alert(strong: frame.stage == .now) != true, Settings.notify { notifier?.send(frame) }
            if Settings.voice { speaker?.say(frame) }
        }
        if track.length - along < 15 {
            phase = .arrived
            Task { try? await Task.sleep(for: .seconds(12)); if phase == .arrived { bandMap?.end() } }
            setKeepAwake(false)
            #if os(iOS)
            location.allowsBackgroundLocationUpdates = false
            #endif
        }
    }

    private func refresh() {
        guard let track else { return }
        let p = track.point(at: along), h = track.heading(at: along)
        position = p; heading = h
        frame = track.frame(at: along, prepare: Settings.prepareDistance)
        let ahead = stride(from: max(along - 120, 0), through: min(along + 500, track.length), by: 8).map(track.point(at:))
        miniMap = MiniMapData(position: p, heading: h, path: ahead, tile: tile)
        refreshTile(p, h)
        if phase == .navigating, let frame { bandMap?.update(frame, p, h, along: along) }
    }

    private func refreshTile(_ p: CLLocationCoordinate2D, _ h: Double) {
        if let tile, Geo.distance(tile.center, p) < 60, abs(Geo.turn(from: tile.heading, to: h)) < 25 { return }
        guard !tileBusy else { return }
        tileBusy = true
        let gen = generation
        Task {
            let t = await TileMaker.make(center: p, heading: h)
            if t == nil { try? await Task.sleep(for: .seconds(3)) }
            tileBusy = false
            guard gen == generation, let t else { return }
            tile = t
            miniMap?.tile = t
        }
    }
}

extension NavModel: MKLocalSearchCompleterDelegate {
    nonisolated func completerDidUpdateResults(_ c: MKLocalSearchCompleter) {
        MainActor.assumeIsolated { results = query.isEmpty ? [] : c.results }
    }
    nonisolated func completer(_ c: MKLocalSearchCompleter, didFailWithError e: Error) {
        MainActor.assumeIsolated { results = [] }
    }
}

extension NavModel: CLLocationManagerDelegate {
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        MainActor.assumeIsolated {
            if let last = l.last { receive(last) }
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        m.startUpdatingLocation()
        let status = m.authorizationStatus, precise = m.accuracyAuthorization == .fullAccuracy
        MainActor.assumeIsolated {
            switch status {
            case .denied, .restricted: locationProblem = "Izin lokasi mati, jadi peta tidak tahu posisi Anda."
            case .notDetermined: locationProblem = nil
            default: locationProblem = precise ? nil : "Lokasi Akurat mati, jadi posisi bisa meleset beberapa kilometer."
            }
        }
    }
}
