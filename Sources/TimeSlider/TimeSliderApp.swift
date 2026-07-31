import AppKit
import Combine
import SwiftUI

@main
struct TimeSliderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    /// The menu bar item is built in `MenuBarController`, not here — see that file for why
    /// `MenuBarExtra` doesn't work for this app. SwiftUI still requires a `Scene`, so this
    /// is an empty one; the app has no main menu to hang it off anyway.
    var body: some Scene {
        Settings { EmptyView() }
    }
}

/// Opens the UI in an ordinary window when `TIMESLIDER_DEBUG_WINDOW=1`.
///
/// A menu bar popover can't be clicked open from a script, so this is how the full
/// interface gets screenshotted and verified without accessibility permissions. Built
/// here with AppKit rather than as a conditional SwiftUI `Window` scene so the normal
/// build carries no window scene at all.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var debugWindow: NSWindow?

    private var environment: [String: String] { ProcessInfo.processInfo.environment }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Smoke check: open the real Settings window and report whether it took keyboard
        // focus. An accessory app that can't focus its own search field is broken in a way
        // no screenshot would show.
        if environment["TIMESLIDER_SMOKE_SETTINGS"] == "1" {
            SettingsWindowController.shared.show()
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                print("settings.isKeyWindow=\(SettingsWindowController.shared.isKeyWindow)")
                NSApp.terminate(nil)
            }
            return
        }

        // Smoke check: build the right-click menu and report what's actually in it, with
        // whether each item's target responds to its selector. A menu whose Quit does
        // nothing looks identical to a working one in a screenshot.
        if environment["TIMESLIDER_SMOKE_MENU"] == "1" {
            MenuBarController.shared.install()
            let menu = MenuBarController.shared.makeContextMenu()
            for item in menu.items {
                if item.isSeparatorItem { print("menu: ---"); continue }
                let wired = item.action.map { item.target?.responds(to: $0) ?? false } ?? false
                print("menu: \(item.title) | key=\(item.keyEquivalent) | wired=\(wired)")
            }
            Task {
                try? await Task.sleep(for: .seconds(0.5))
                print("statusItem.visible=\(MenuBarController.shared.isStatusItemVisible)")
                NSApp.terminate(nil)
            }
            return
        }

        let snapshotPath = environment["TIMESLIDER_SNAPSHOT"]

        // The normal path: the menu bar item is the entire app. Skipped for snapshot runs,
        // which render one view and exit without ever needing a status item.
        if snapshotPath == nil {
            MenuBarController.shared.install()
        }

        guard environment["TIMESLIDER_DEBUG_WINDOW"] == "1" || snapshotPath != nil else { return }

        applySnapshotState()

        // `TIMESLIDER_SNAPSHOT_VIEW` picks which surface to capture. The two `settings-*`
        // values host a tab's content without the `TabView` wrapper, because
        // `cacheDisplay` can't capture SwiftUI text nested inside one.
        let hosting: NSViewController
        switch environment["TIMESLIDER_SNAPSHOT_VIEW"] {
        case "settings":
            hosting = NSHostingController(rootView: SettingsView(state: .shared))
        // The explicit background is not cosmetic: without an opaque/material backing,
        // `cacheDisplay` captures the AppKit-backed `List` but drops SwiftUI's text
        // layers. The real window gets its background from the window itself.
        case "settings-cities":
            hosting = NSHostingController(
                rootView: CitiesSettingsTab(state: .shared)
                    .padding(14).frame(width: 440, height: 500).background(.ultraThinMaterial))
        case "settings-general":
            hosting = NSHostingController(
                rootView: GeneralSettingsTab(state: .shared)
                    .padding(14).frame(width: 440, height: 500).background(.ultraThinMaterial))
        default:
            hosting = NSHostingController(rootView: PopoverRootView(state: .shared))
        }
        let window = NSWindow(contentViewController: hosting)
        window.title = "TimeSlider (debug)"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        debugWindow = window

        // An LSUIElement app is `.accessory`, which won't let a plain window take focus.
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if let snapshotPath {
            // Give SwiftUI a beat to lay out and let the material resolve, then snapshot
            // and exit. `cacheDisplay` reads the real view hierarchy, so unlike
            // `ImageRenderer` it captures AppKit-backed content such as `List`.
            let delay = environment["TIMESLIDER_SNAPSHOT_DELAY"].flatMap(Double.init) ?? 1.5
            Task {
                try? await Task.sleep(for: .seconds(delay))
                writeSnapshot(to: snapshotPath)
                NSApp.terminate(nil)
            }
        }
    }

    /// Optional knobs so a snapshot run can capture states you'd otherwise have to click
    /// into: `TIMESLIDER_SNAPSHOT_CITIES=Tokyo,London`, `TIMESLIDER_SNAPSHOT_SCRUB=945`,
    /// `TIMESLIDER_SNAPSHOT_STEP=60`, `TIMESLIDER_SNAPSHOT_VIEW=settings`.
    private func applySnapshotState() {
        if let names = environment["TIMESLIDER_SNAPSHOT_CITIES"] {
            for name in names.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
                if let city = CityCatalog.curated.first(where: { $0.name == name }) {
                    AppState.shared.add(city)
                }
            }
        }
        if let pin = environment["TIMESLIDER_SNAPSHOT_PIN"],
           let entry = AppState.shared.zones.first(where: { $0.city == pin }) {
            AppState.shared.togglePin(entry)
        }
        if let step = environment["TIMESLIDER_SNAPSHOT_STEP"].flatMap(Int.init).flatMap(ScrubStep.init) {
            AppState.shared.setScrubStep(step)
        }
        // After the step, so the scrub position snaps to the step being tested.
        if let scrub = environment["TIMESLIDER_SNAPSHOT_SCRUB"].flatMap(Double.init) {
            AppState.shared.setScrub(scrub)
        }
        switch environment["TIMESLIDER_SNAPSHOT_APPEARANCE"] {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
    }

    private func writeSnapshot(to path: String) {
        guard let view = debugWindow?.contentView else {
            FileHandle.standardError.write(Data("snapshot: no content view\n".utf8))
            return
        }
        let bounds = view.bounds
        guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else {
            FileHandle.standardError.write(Data("snapshot: could not allocate bitmap\n".utf8))
            return
        }
        view.cacheDisplay(in: bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write(Data("snapshot: PNG encoding failed\n".utf8))
            return
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("snapshot written to \(path)")
        } catch {
            FileHandle.standardError.write(Data("snapshot: \(error)\n".utf8))
        }
    }
}
