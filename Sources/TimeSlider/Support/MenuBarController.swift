import AppKit
import SwiftUI

/// Owns the menu bar item and the popover hanging off it.
///
/// Hand-rolled with `NSStatusItem` rather than SwiftUI's `MenuBarExtra` for one reason:
/// `MenuBarExtra` gives you a single click action and no way to tell a right-click from a
/// left-click, so there's nowhere to hang a Quit menu. With the status item owned directly,
/// left-click opens the popover and right-click opens a normal context menu.
@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    static let shared = MenuBarController()

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var tickTask: Task<Void, Never>?

    private var state: AppState { .shared }

    func install() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "globe",
            accessibilityDescription: "TimeSlider"
        )
        item.button?.imagePosition = .imageLeading
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        // Without this the action only fires on left-click and right-clicks are swallowed.
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item

        let popover = NSPopover()
        popover.behavior = .transient  // closes when you click away
        popover.delegate = self
        let hosting = NSHostingController(rootView: PopoverRootView(state: state))
        // Lets the popover follow the SwiftUI content's height as cities are added.
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting
        self.popover = popover

        refreshTitle()
        startTicking()
    }

    // MARK: - Clicks

    @objc private func statusItemClicked() {
        guard let event = NSApp.currentEvent else { return togglePopover() }
        // Control-click is a right-click on macOS, but depending on how the event is
        // synthesised it can arrive as a left-click carrying the modifier — so check both.
        let isRightClick = event.type == .rightMouseUp
            || (event.type == .leftMouseUp && event.modifierFlags.contains(.control))
        if isRightClick {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let popover, let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            // So the slider can take arrow-key input rather than the popover opening inert.
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    /// Built separately from showing it so the smoke check can inspect the result without
    /// putting a modal menu on screen.
    func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(
            withTitle: "Show Times", action: #selector(openPopoverFromMenu), keyEquivalent: ""
        ).target = self
        menu.addItem(
            withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ","
        ).target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit TimeSlider", action: #selector(quit), keyEquivalent: "q"
        ).target = self
        return menu
    }

    private func showContextMenu() {
        guard let statusItem else { return }
        popover?.performClose(nil)

        // Assigning `.menu` permanently would make left-click open it too, so attach it for
        // this one click and clear it as soon as menu tracking ends.
        statusItem.menu = makeContextMenu()
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func openPopoverFromMenu() { togglePopover() }

    @objc private func openSettings() { SettingsWindowController.shared.show() }

    @objc private func quit() { NSApp.terminate(nil) }

    /// Whether the status item actually made it into the menu bar. Used by the smoke check.
    var isStatusItemVisible: Bool { statusItem?.isVisible ?? false }

    // MARK: - Clock

    /// Drives the clock so a pinned city's time stays current in the menu bar even while
    /// the popover is closed. A `Task` loop rather than a `Timer` because the callback
    /// needs main-actor isolation and this gets it for free.
    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                self.state.tick()
                self.refreshTitle()
            }
        }
    }

    /// Mirrors the pinned city's time next to the globe, or clears it when nothing is pinned.
    private func refreshTitle() {
        guard let button = statusItem?.button else { return }
        if let pinned = state.pinnedZone, let timeZone = pinned.timeZone {
            let text = "\(Formatters.abbreviate(city: pinned.city)) \(Formatters.time(state.now, in: timeZone))"
            button.title = " \(text)"
            button.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        } else if !button.title.isEmpty {
            button.title = ""
        }
    }
}
