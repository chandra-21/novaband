import Foundation

/// Kunci pengaturan. Tampilan memakai @AppStorage dengan kunci yang sama.
enum Settings {
    static let notifyKey = "notify", voiceKey = "voice", prepareKey = "prepareDistance"
    static let speedLimitKey = "speedLimit", keepAwakeKey = "keepAwake", bandMapKey = "bandMap"
    private static let d = UserDefaults.standard

    static func registerDefaults() {
        d.register(defaults: [notifyKey: true, voiceKey: true, prepareKey: 200, speedLimitKey: 0, keepAwakeKey: true, bandMapKey: true])
    }
    static var notify: Bool { d.bool(forKey: notifyKey) }
    static var voice: Bool { d.bool(forKey: voiceKey) }
    static var prepareDistance: Double { Double(max(d.integer(forKey: prepareKey), 100)) }
    /// km/jam; 0 = mati.
    static var speedLimit: Double { Double(d.integer(forKey: speedLimitKey)) }
    static var bandMap: Bool { d.bool(forKey: bandMapKey) }
    static var keepAwake: Bool { d.bool(forKey: keepAwakeKey) }
}
