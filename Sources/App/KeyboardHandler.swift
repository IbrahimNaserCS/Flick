import SwiftUI

@MainActor enum KeyboardHandler {
    static func install(window: NSWindow, model: ReviewViewModel) {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak window, weak model] event in
            guard let window, let model, window.isKeyWindow, window.attachedSheet == nil,
                NSApp.modalWindow == nil, model.error == nil,
                event.modifierFlags.intersection([.command, .control, .option]).isEmpty
            else { return event }
            if event.isARepeat { return nil }
            return handle(event.charactersIgnoringModifiers?.lowercased(), model: model) ? nil : event
        }
    }

    static func handle(_ key: String?, model: ReviewViewModel) -> Bool {
        switch key {
        case "d": model.decide(.trash)
        case "k": model.decide(.keep)
        case "u": model.undo()
        case " ": if !model.busy && model.image != nil { model.zoom.toggle() }
        case "\u{1b}" where model.zoom: model.zoom = false
        default: return false
        }
        return true
    }
}
