import AppKit
import SwiftUI

/// Owns the Settings window.
///
/// Hand-rolled with AppKit rather than SwiftUI's `Settings` scene because this is an
/// `LSUIElement` app: an accessory app has to activate itself explicitly before a window
/// can take keyboard focus, and the search field in Settings is useless without it.
/// Doing it here also keeps the window a true singleton — clicking the gear twice
/// re-focuses the existing window instead of stacking another one.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    func show() {
        if let window {
            focus(window)
            return
        }

        let hosting = NSHostingController(rootView: SettingsView(state: .shared))
        let window = NSWindow(contentViewController: hosting)
        window.title = "TimeSlider Settings"
        window.styleMask = [.titled, .closable]
        window.delegate = self
        // Without this, closing the window deallocates it and the next `show()` would
        // resurrect a zombie.
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window
        focus(window)
    }

    private func focus(_ window: NSWindow) {
        // Becoming `.regular` for the window's lifetime is what actually lets it take
        // keyboard focus — measured: as `.accessory` the window opens but `isKeyWindow`
        // stays false, which would leave the city search field dead. The cost is a Dock
        // icon while Settings is open; `windowWillClose` puts us back to accessory.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    /// Reports whether the window actually took keyboard focus. Used by the smoke check,
    /// since a Settings window that can't focus its search field is broken in a way that
    /// no screenshot would reveal.
    var isKeyWindow: Bool { window?.isKeyWindow ?? false }
}
