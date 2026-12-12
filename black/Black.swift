// Black.app — borderless black window over every screen, above other windows.
// Not a fullscreen Space, so nothing can kick it out of fullscreen. Quit: ⌘Q or click.
import Cocoa
class V: NSView { override func mouseDown(with e: NSEvent) { NSApp.terminate(nil) } }
let app = NSApplication.shared
app.setActivationPolicy(.regular)
var wins: [NSWindow] = []
for s in NSScreen.screens {
  let w = NSWindow(contentRect: s.frame, styleMask: .borderless, backing: .buffered, defer: false)
  w.backgroundColor = .black; w.level = .screenSaver; w.contentView = V()
  w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
  w.setFrame(s.frame, display: true); w.orderFrontRegardless(); wins.append(w)
}
NSCursor.hide()
let m = NSMenu(); let i = NSMenuItem(); m.addItem(i); let sm = NSMenu()
sm.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); i.submenu = sm; app.mainMenu = m
app.activate(ignoringOtherApps: true); app.run()
