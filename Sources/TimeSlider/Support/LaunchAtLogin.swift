import Foundation
import ServiceManagement

/// Thin wrapper over `SMAppService.mainApp`.
///
/// Registration is the OS's business, not ours — we don't cache the answer, we ask.
/// Errors are returned rather than thrown at the UI, because a failed toggle should
/// show a message in the footer, not take the app down.
@MainActor
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Returns `nil` on success, or a message suitable for showing to the user.
    static func set(_ enabled: Bool) -> String? {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return nil
        } catch {
            // The usual cause is running from a build directory: macOS will only honour
            // a login item for an ad-hoc signed app once it lives in /Applications.
            return "Couldn't \(enabled ? "enable" : "disable") launch at login. Move TimeSlider.app to /Applications and try again."
        }
    }
}
