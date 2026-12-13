import SwiftUI

@main @MainActor final class Flick:NSObject,NSApplicationDelegate {
    let model = Review()
    var window:NSWindow!
    static func main() {
        let app = NSApplication.shared
        let delegate = Flick()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        let menu = NSMenu()
        let main = NSMenu()
        let item = menu.addItem(withTitle:"Flick",action:nil,keyEquivalent:"")
        item.submenu = main
        main.addItem(withTitle:"About Flick",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        main.addItem(.separator())
        main.addItem(withTitle:"Hide Flick",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        main.addItem(withTitle:"Quit Flick",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let win = NSMenu()
        menu.addItem(withTitle:"Window",action:nil,keyEquivalent:"").submenu = win
        win.addItem(withTitle:"Minimize",action:#selector(NSWindow.miniaturize(_:)),keyEquivalent:"m")
        win.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        NSApp.mainMenu = menu
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:940,height:708),styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.isReleasedWhenClosed = false
        window.title = "Flick"; window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .white
        window.appearance = NSAppearance(named:.aqua)
        window.minSize = NSSize(width:620,height:510)
        window.contentView = NSHostingView(rootView:Board(r:model))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            guard let self, self.window.isKeyWindow, self.window.attachedSheet == nil,
                  NSApp.modalWindow == nil, self.model.error == nil,
                  e.modifierFlags.intersection([.command,.control,.option]).isEmpty else { return e }
            if e.isARepeat { return nil }
            let r = self.model
            switch e.charactersIgnoringModifiers?.lowercased() {
            case "d": r.decide(false)
            case "k": r.decide(true)
            case "u": r.undo()
            case " ": if r.image != nil { r.zoom.toggle() }
            case "\u{1b}" where r.zoom: r.zoom = false
            default: return e
            }
            return nil
        }
        model.scan()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool { true }
}
