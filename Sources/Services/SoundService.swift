import AppKit

enum Feedback: String {
    case keep = "Tink"
    case trash = "Pop"
    case undo = "Morse"

    @MainActor func play() {
        guard let effect = NSSound(named: rawValue) else { return }
        effect.volume = 0.18
        effect.play()
    }
}
