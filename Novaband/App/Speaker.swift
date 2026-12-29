import AVFoundation

/// Panduan suara berbahasa Indonesia. Musik dikecilkan sebentar, bukan dihentikan.
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private let synth = AVSpeechSynthesizer()

    override init() { super.init(); synth.delegate = self }

    func say(_ f: BandFrame) {
        let street = f.street.isEmpty ? "" : " ke \(f.street)"
        let meters = Int((f.distance / 10).rounded() * 10)
        switch (f.maneuver, f.stage) {
        case (.arrive, .now): say("Tujuan Anda sudah dekat")
        case (.arrive, _): say("Dalam \(meters) meter, Anda tiba di tujuan")
        case (_, .now): say("\(f.maneuver.label) sekarang")
        default: say("Dalam \(meters) meter, \(f.maneuver.label.lowercased())\(street)")
        }
    }

    func say(_ text: String) {
        #if os(iOS)
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? s.setActive(true)
        #endif
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "id-ID")
        synth.speak(u)
    }

    func stop() { synth.stopSpeaking(at: .immediate) }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { release() }

    private func release() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}
