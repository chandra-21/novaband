import UserNotifications

/// Mode cadangan: petunjuk belok sebagai notifikasi biasa, yang diteruskan Mi Fitness ke band.
/// Berfungsi juga pada band versi Global karena tidak butuh aplikasi mini.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    override init() { super.init(); center.delegate = self }

    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func send(_ f: BandFrame) {
        let when = f.stage == .now ? "sekarang" : Fmt.text(f.distance)
        let title = "\(f.maneuver.arrow) \(f.maneuver.label) \(f.maneuver == .arrive && f.stage == .now ? "" : when)"
            .trimmingCharacters(in: .whitespaces)
        send(title: title, body: f.street.isEmpty ? "Sisa \(Fmt.text(f.remaining))" : Fmt.street(f.street))
    }

    func send(title: String, body: String, after delay: TimeInterval? = nil) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        c.interruptionLevel = .active
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: c,
                                         trigger: delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }))
    }

    func clear() { center.removeAllDeliveredNotifications() }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
