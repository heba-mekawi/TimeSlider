import Foundation

/// How far one slider stop is from the next.
///
/// Raw value is the step in minutes, which doubles as the persisted representation —
/// so adding a 15-minute option later needs no migration.
enum ScrubStep: Int, CaseIterable, Identifiable {
    case halfHour = 30
    case hour = 60

    var id: Int { rawValue }
    var minutes: Int { rawValue }

    var label: String {
        switch self {
        case .halfHour: return "30 min"
        case .hour: return "1 hour"
        }
    }

    /// Number of stops across a full day, used to size the slider's tick labels.
    var stopsPerDay: Int { (24 * 60) / minutes }
}
