import AVFoundation
import LaunchCore

/// Says the user's own words when a snippet, link, web search or key is done (0.24).
enum Speaker {
    private static let voice = AVSpeechSynthesizer()
    static var isOn: Bool {
        get { (UserDefaults.standard.object(forKey: "speakWhenDone") as? Bool) ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "speakWhenDone") }
    }
    static func say(_ words: String) {
        guard let text = Spoken.words(words, isOn: isOn) else { return }
        DispatchQueue.main.async {
            voice.stopSpeaking(at: .immediate)
            voice.speak(AVSpeechUtterance(string: text))
        }
    }
}
