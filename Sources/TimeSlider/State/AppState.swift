import Foundation
import Observation

/// Single source of truth for the widget.
///
/// The scrubber and the clock share one value, `displayDate`: while `isLive` is true the
/// ticker keeps the scrub position glued to the current minute, so "current time" and
/// "scrubbed time" are the same code path rather than two that can disagree.
@MainActor
@Observable
final class AppState {
    /// The app's one instance. Shared rather than injected because the menu bar scene and
    /// the AppKit debug window both need to observe the same state, and a menu bar app has
    /// exactly one of these by construction. Tests build their own with custom defaults.
    ///
    /// `TIMESLIDER_DEFAULTS_SUITE` redirects persistence to a throwaway domain, so snapshot
    /// and smoke runs don't disturb the real preferences.
    static let shared: AppState = {
        let suite = ProcessInfo.processInfo.environment["TIMESLIDER_DEFAULTS_SUITE"]
        let defaults = suite.flatMap { UserDefaults(suiteName: $0) } ?? .standard
        return AppState(store: defaults)
    }()

    /// Cities in display order.
    private(set) var zones: [ZoneEntry]

    /// Which zone's time is mirrored in the menu bar. `nil` shows just the icon.
    private(set) var pinnedZoneID: String?

    /// Advanced once a second by the views' ticker.
    private(set) var now: Date = Date()

    /// Scrubber position, in minutes since midnight in the reference zone (0...1440).
    /// Mutate through `setScrub` from the UI so live mode is released; `tick` writes it
    /// directly precisely because ticking should *not* release live mode.
    private(set) var scrubMinutes: Double = 0

    /// True when the scrubber is tracking the real clock rather than a dragged value.
    private(set) var isLive: Bool = true

    /// How coarsely the slider moves. Set in Settings.
    private(set) var scrubStep: ScrubStep

    /// Set when launch-at-login registration fails, surfaced in Settings.
    var launchAtLoginError: String?

    /// The zone the scrubber is expressed in — the machine's own zone. Everything else
    /// is rendered relative to this, which is what makes "3 PM my time" the mental model.
    var referenceTimeZone: TimeZone { .current }

    private let store: KeyValueStore
    private static let zonesKey = "zones.v1"
    private static let pinnedKey = "pinnedZoneID.v1"
    private static let scrubStepKey = "scrubStep.v1"

    init(store: KeyValueStore = UserDefaults.standard) {
        self.store = store
        self.zones = Self.loadZones(from: store) ?? Self.seedZones()
        self.pinnedZoneID = store.string(forKey: Self.pinnedKey)
        self.scrubStep = ScrubStep(rawValue: store.integer(forKey: Self.scrubStepKey)) ?? .halfHour
        self.scrubMinutes = Formatters.minutesSinceMidnight(now, in: .current)
    }

    // MARK: - Derived time

    /// The instant every row formats: local midnight of today, plus the scrub offset.
    ///
    /// Built with `Calendar` rather than by adding seconds to a timestamp so that a day
    /// containing a DST transition still maps slider position to wall-clock time.
    var displayDate: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = referenceTimeZone
        let midnight = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .minute, value: Int(scrubMinutes.rounded()), to: midnight)
            ?? now
    }

    /// Called by the views' 1-second ticker. Deliberately does not clear `isLive`.
    func tick() {
        now = Date()
        guard isLive else { return }
        scrubMinutes = Formatters.minutesSinceMidnight(now, in: referenceTimeZone)
    }

    /// The UI's way to move the scrubber: any deliberate move leaves live mode.
    ///
    /// Snapping happens here rather than via `Slider(step:)`, because a stepped macOS
    /// slider draws a tick mark per step and the result is visually noisy.
    func setScrub(_ minutes: Double) {
        let clamped = min(max(minutes, 0), 24 * 60)
        let step = Double(scrubStep.minutes)
        let snapped = (clamped / step).rounded() * step
        guard snapped != scrubMinutes else { return }
        scrubMinutes = snapped
        isLive = false
    }

    /// Changing the step re-snaps the current position, so the thumb never sits between
    /// two stops after switching from half-hour to hour.
    func setScrubStep(_ step: ScrubStep) {
        guard step != scrubStep else { return }
        scrubStep = step
        store.set(step.rawValue, forKey: Self.scrubStepKey)
        // Only when scrubbed: a live position is exact-to-the-minute on purpose, and the
        // next tick would overwrite any snapping anyway.
        if !isLive { setScrub(scrubMinutes) }
    }

    /// Snap the scrubber back to the present.
    func resetToNow() {
        now = Date()
        scrubMinutes = Formatters.minutesSinceMidnight(now, in: referenceTimeZone)
        isLive = true
    }

    /// Move the scrubber by whole steps — what the arrow keys do. Wraps within the day.
    func nudge(bySteps steps: Int) {
        let total = 24.0 * 60.0
        let delta = Double(steps * scrubStep.minutes)
        var next = (scrubMinutes + delta).truncatingRemainder(dividingBy: total)
        if next < 0 { next += total }
        setScrub(next)
    }

    // MARK: - Zone list

    func add(_ city: City) {
        let entry = ZoneEntry(city: city)
        guard !zones.contains(where: { $0.id == entry.id }) else { return }
        zones.append(entry)
        save()
    }

    func remove(_ entry: ZoneEntry) {
        // Keep at least one row; an empty widget has nothing to say.
        guard zones.count > 1 else { return }
        zones.removeAll { $0.id == entry.id }
        if pinnedZoneID == entry.id { pinnedZoneID = nil }
        save()
    }

    func move(from source: IndexSet, to destination: Int) {
        zones.move(fromOffsets: source, toOffset: destination)
        save()
    }

    func contains(_ city: City) -> Bool {
        zones.contains { $0.id == ZoneEntry(city: city).id }
    }

    /// Pin toggles: pinning the already-pinned zone clears it.
    func togglePin(_ entry: ZoneEntry) {
        pinnedZoneID = (pinnedZoneID == entry.id) ? nil : entry.id
        save()
    }

    var pinnedZone: ZoneEntry? {
        guard let pinnedZoneID else { return nil }
        return zones.first { $0.id == pinnedZoneID }
    }

    // MARK: - Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(zones) {
            store.set(data, forKey: Self.zonesKey)
        }
        if let pinnedZoneID {
            store.set(pinnedZoneID, forKey: Self.pinnedKey)
        } else {
            store.removeObject(forKey: Self.pinnedKey)
        }
    }

    private static func loadZones(from store: KeyValueStore) -> [ZoneEntry]? {
        guard let data = store.data(forKey: zonesKey),
              let decoded = try? JSONDecoder().decode([ZoneEntry].self, from: data)
        else { return nil }
        // Drop anything the current OS can no longer resolve rather than showing a
        // row with no time in it.
        let usable = decoded.filter { $0.timeZone != nil }
        return usable.isEmpty ? nil : usable
    }

    /// First launch: the machine's own zone plus one far-away city, so the widget
    /// demonstrates what it's for without any setup.
    private static func seedZones() -> [ZoneEntry] {
        let local = TimeZone.current
        let localCity = CityCatalog.curated.first { $0.timeZoneID == local.identifier }
        let localEntry = localCity.map(ZoneEntry.init(city:)) ?? ZoneEntry(
            timeZoneID: local.identifier,
            city: (local.identifier.split(separator: "/").last?
                .replacingOccurrences(of: "_", with: " ")) ?? local.identifier,
            country: "Local"
        )

        let companionID = local.identifier == "America/New_York" ? "Europe/London" : "America/New_York"
        let companion = CityCatalog.curated.first { $0.timeZoneID == companionID }
            .map(ZoneEntry.init(city:))

        return [localEntry, companion].compactMap { $0 }
    }
}
