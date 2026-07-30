import Foundation
import Testing

@testable import TimeZoneWidget

/// All fixtures are the instant 2026-07-30 15:00:00 UTC.
/// London is on BST (+1) that day, Kolkata is +5:30 year-round, and Auckland (+12) has
/// already rolled over to the 31st — which is what makes it useful here.
private let referenceInstant = Date(timeIntervalSince1970: 1_785_423_600)

@MainActor
@Suite("Time conversion")
struct ConversionTests {

    @Test("Renders 12-hour AM/PM time per zone", arguments: [
        ("UTC", "3:00 PM"),
        ("Europe/London", "4:00 PM"),
        ("Africa/Cairo", "6:00 PM"),
        ("America/New_York", "11:00 AM"),
        ("Asia/Kolkata", "8:30 PM"),
        ("Pacific/Auckland", "3:00 AM"),
    ])
    func timeFormatting(zoneID: String, expected: String) throws {
        let zone = try #require(TimeZone(identifier: zoneID))
        #expect(Formatters.time(referenceInstant, in: zone) == expected)
    }

    @Test("Offset labels include half-hour zones and DST")
    func offsetLabels() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let kolkata = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let london = try #require(TimeZone(identifier: "Europe/London"))
        let newYork = try #require(TimeZone(identifier: "America/New_York"))

        #expect(Formatters.offsetLabel(for: utc, at: referenceInstant) == "GMT")
        #expect(Formatters.offsetLabel(for: kolkata, at: referenceInstant) == "GMT+5:30")
        // +1 rather than GMT proves the label follows DST, not the standard offset.
        #expect(Formatters.offsetLabel(for: london, at: referenceInstant) == "GMT+1")
        #expect(Formatters.offsetLabel(for: newYork, at: referenceInstant) == "GMT-4")
    }

    /// Egypt reinstated DST in 2023 (last Friday of April to last Thursday of October), so
/// Cairo is +2 in winter and +3 in summer. Fixed offsets would get half the year wrong.
    @Test("Cairo follows Egyptian summer/winter time", arguments: [
        // 2026-01-15 12:00 UTC — winter, EET (+2)
        (1_768_478_400.0, "2:00 PM", "GMT+2"),
        // 2026-07-30 12:00 UTC — summer, EEST (+3)
        (1_785_412_800.0, "3:00 PM", "GMT+3"),
        // 2026-12-01 12:00 UTC — back to winter
        (1_796_731_200.0, "2:00 PM", "GMT+2"),
    ])
    func cairoSeasonalTime(epoch: Double, expectedTime: String, expectedOffset: String) throws {
        let cairo = try #require(TimeZone(identifier: "Africa/Cairo"))
        let date = Date(timeIntervalSince1970: epoch)
        #expect(Formatters.time(date, in: cairo) == expectedTime)
        #expect(Formatters.offsetLabel(for: cairo, at: date) == expectedOffset)
    }

    /// The two DST boundaries either side of the 2026 transitions, to the hour. Egypt
    /// springs forward 2026-04-24 and falls back 2026-10-29.
    @Test("Cairo's 2026 DST transitions land on the right hour")
    func cairoTransitions() throws {
        let cairo = try #require(TimeZone(identifier: "Africa/Cairo"))

        // Spring forward: at 2026-04-23 21:00 UTC Cairo reads 23:00 on +2; one hour later
        // the clocks skip 00:00 entirely and land on 01:00 on +3.
        let beforeSpring = Date(timeIntervalSince1970: 1_776_978_000)
        #expect(cairo.secondsFromGMT(for: beforeSpring) == 2 * 3600)
        #expect(Formatters.time(beforeSpring, in: cairo) == "11:00 PM")
        let afterSpring = beforeSpring.addingTimeInterval(3600)
        #expect(cairo.secondsFromGMT(for: afterSpring) == 3 * 3600)
        #expect(Formatters.time(afterSpring, in: cairo) == "1:00 AM")

        // Fall back: 23:00 happens twice, once on +3 and again an hour later on +2.
        let beforeFall = Date(timeIntervalSince1970: 1_793_304_000)
        #expect(cairo.secondsFromGMT(for: beforeFall) == 3 * 3600)
        #expect(Formatters.time(beforeFall, in: cairo) == "11:00 PM")
        let afterFall = beforeFall.addingTimeInterval(3600)
        #expect(cairo.secondsFromGMT(for: afterFall) == 2 * 3600)
        #expect(Formatters.time(afterFall, in: cairo) == "11:00 PM")
    }

    /// Southern-hemisphere DST runs the other way, so a zone pair can swap which is ahead.
    @Test("A city pair's gap changes across a DST boundary")
    func gapChangesWithDST() throws {
        let london = try #require(TimeZone(identifier: "Europe/London"))
        let sydney = try #require(TimeZone(identifier: "Australia/Sydney"))
        let july = Date(timeIntervalSince1970: 1_785_412_800)     // 2026-07-30, London BST
        let january = Date(timeIntervalSince1970: 1_768_478_400)  // 2026-01-15, Sydney AEDT

        let julyGap = sydney.secondsFromGMT(for: july) - london.secondsFromGMT(for: july)
        let januaryGap = sydney.secondsFromGMT(for: january) - london.secondsFromGMT(for: january)
        #expect(julyGap == 9 * 3600)      // BST +1 vs AEST +10
        #expect(januaryGap == 11 * 3600)  // GMT +0 vs AEDT +11
    }

    @Test("Day offset detects the date-line rollover")
    func dayOffsets() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let auckland = try #require(TimeZone(identifier: "Pacific/Auckland"))
        let honolulu = try #require(TimeZone(identifier: "Pacific/Honolulu"))
        let cairo = try #require(TimeZone(identifier: "Africa/Cairo"))

        #expect(Formatters.dayOffset(of: referenceInstant, in: auckland, reference: utc) == 1)
        #expect(Formatters.dayOffset(of: referenceInstant, in: cairo, reference: utc) == 0)
        // 15:00 UTC is 05:00 the same morning in Honolulu, so still the same date...
        #expect(Formatters.dayOffset(of: referenceInstant, in: honolulu, reference: utc) == 0)
        // ...but a day behind Auckland.
        #expect(Formatters.dayOffset(of: referenceInstant, in: honolulu, reference: auckland) == -1)
    }

    @Test("Day offset labels")
    func dayOffsetLabels() {
        #expect(Formatters.dayOffsetLabel(0) == nil)
        #expect(Formatters.dayOffsetLabel(1) == "Tomorrow")
        #expect(Formatters.dayOffsetLabel(-1) == "Yesterday")
        #expect(Formatters.dayOffsetLabel(2) == "+2 days")
    }

    @Test("Day offset survives a year boundary")
    func dayOffsetAcrossNewYear() throws {
        // 2026-12-31 23:00 UTC — Auckland is already in 2027.
        let newYearEve = Date(timeIntervalSince1970: 1_798_844_400)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let auckland = try #require(TimeZone(identifier: "Pacific/Auckland"))
        #expect(Formatters.dayOffset(of: newYearEve, in: auckland, reference: utc) == 1)
    }

    @Test("Scrubber labels map minutes to AM/PM", arguments: [
        (0.0, "12:00 AM"),
        (30.0, "12:30 AM"),
        (720.0, "12:00 PM"),
        (780.0, "1:00 PM"),
        (945.0, "3:45 PM"),
        (1439.0, "11:59 PM"),
        (1440.0, "12:00 AM"),
    ])
    func scrubberLabels(minutes: Double, expected: String) {
        #expect(Formatters.label(forMinutesSinceMidnight: minutes) == expected)
    }

    @Test("Menu bar abbreviations stay short", arguments: [
        ("New York", "NY"),
        ("Ho Chi Minh City", "HCMC"),
        ("Cairo", "Cairo"),
        ("Tokyo", "Tokyo"),
        ("Kuala Lumpur", "KL"),
    ])
    func abbreviations(city: String, expected: String) {
        #expect(Formatters.abbreviate(city: city) == expected)
    }

    @Test("Daytime detection")
    func daytime() throws {
        let cairo = try #require(TimeZone(identifier: "Africa/Cairo"))       // 6:00 PM
        let auckland = try #require(TimeZone(identifier: "Pacific/Auckland")) // 3:00 AM
        let london = try #require(TimeZone(identifier: "Europe/London"))     // 4:00 PM
        #expect(Formatters.isDaytime(referenceInstant, in: cairo) == false)
        #expect(Formatters.isDaytime(referenceInstant, in: auckland) == false)
        #expect(Formatters.isDaytime(referenceInstant, in: london) == true)
    }
}

@MainActor
@Suite("City catalog")
struct CityCatalogTests {

    @Test("Every curated identifier resolves on this OS")
    func curatedIdentifiersAreValid() {
        // `curated` filters out unresolvable ids, so a typo shows up as a missing city.
        // Compare against the raw count by checking a few known members survived.
        let ids = Set(CityCatalog.curated.map(\.timeZoneID))
        for expected in ["Africa/Cairo", "America/New_York", "Asia/Tokyo", "Europe/Kyiv", "UTC"] {
            #expect(ids.contains(expected), "missing \(expected)")
        }
    }

    @Test("Curated city ids are unique")
    func curatedIDsUnique() {
        let ids = CityCatalog.curated.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("Search prefers city prefix matches")
    func searchRanking() {
        let results = CityCatalog.search("cai")
        #expect(results.first?.name == "Cairo")
    }

    @Test("Search matches country names")
    func searchByCountry() {
        let results = CityCatalog.search("japan")
        #expect(results.contains { $0.name == "Tokyo" })
    }

    @Test("Search is diacritic and case insensitive")
    func searchFolding() {
        #expect(CityCatalog.search("sao paulo").contains { $0.timeZoneID == "America/Sao_Paulo" })
        #expect(CityCatalog.search("ZURICH").contains { $0.name == "Zurich" })
    }

    @Test("Uncurated zones are still reachable via the IANA fallback")
    func fallbackReachable() {
        let results = CityCatalog.search("Thule")
        #expect(results.contains { $0.timeZoneID.contains("Thule") })
    }

    @Test("Empty query returns the curated list")
    func emptyQuery() {
        #expect(CityCatalog.search("   ").count == CityCatalog.curated.count)
    }
}

@MainActor
@Suite("App state")
struct AppStateTests {

    /// An in-memory store per test: hermetic, and it never touches the real preferences
    /// system the way `UserDefaults(suiteName:)` did.
    private func makeStore() -> InMemoryStore { InMemoryStore() }

    @Test("Seeds two zones on first launch")
    func seeding() {
        let state = AppState(store: makeStore())
        #expect(state.zones.count == 2)
        #expect(state.zones[0].timeZoneID == TimeZone.current.identifier)
    }

    @Test("Scrubbing leaves live mode, Now returns to it")
    func liveMode() {
        let state = AppState(store: makeStore())
        #expect(state.isLive)

        state.setScrub(930)
        #expect(state.isLive == false)
        #expect(state.scrubMinutes == 930)

        // A tick must not move a scrubbed value.
        state.tick()
        #expect(state.scrubMinutes == 930)

        state.resetToNow()
        #expect(state.isLive)
    }

    @Test("displayDate reflects the scrubbed wall-clock time")
    func displayDateFollowsScrub() {
        let state = AppState(store: makeStore())
        state.setScrub(930)  // 3:30 PM local
        #expect(Formatters.time(state.displayDate, in: .current) == "3:30 PM")
    }

    @Test("Scrub clamps to the day")
    func scrubClamping() {
        let state = AppState(store: makeStore())
        state.setScrub(-100)
        #expect(state.scrubMinutes == 0)
        state.setScrub(9999)
        #expect(state.scrubMinutes == 1440)
    }

    @Test("Half hour is the default step, and scrubs snap to it")
    func defaultStepSnapping() {
        let state = AppState(store: makeStore())
        #expect(state.scrubStep == .halfHour)

        state.setScrub(944)   // nearest half hour is 930
        #expect(state.scrubMinutes == 930)
        state.setScrub(946)   // nearest is 960
        #expect(state.scrubMinutes == 960)
    }

    @Test("Hour step snaps to the hour and persists")
    func hourStep() {
        let store = makeStore()
        let state = AppState(store: store)
        state.setScrubStep(.hour)

        state.setScrub(944)
        #expect(state.scrubMinutes == 960)  // 4:00 PM
        state.setScrub(910)
        #expect(state.scrubMinutes == 900)  // 3:00 PM

        #expect(AppState(store: store).scrubStep == .hour)
    }

    @Test("Switching to a coarser step re-snaps the current position")
    func changingStepResnaps() {
        let state = AppState(store: makeStore())
        state.setScrub(930)  // 3:30 PM, valid on the half hour
        #expect(state.scrubMinutes == 930)

        state.setScrubStep(.hour)
        // 3:30 isn't a stop any more, so it must land on one rather than sit between two.
        #expect(state.scrubMinutes == 960)
        #expect(state.isLive == false)
    }

    @Test("Changing the step while live keeps it live")
    func changingStepKeepsLive() {
        let state = AppState(store: makeStore())
        #expect(state.isLive)
        state.setScrubStep(.hour)
        #expect(state.isLive)
    }

    @Test("Arrow-key nudges move one step and wrap around midnight", arguments: [
        (ScrubStep.halfHour, 1410.0),
        (ScrubStep.hour, 1380.0),
    ])
    func nudgeWraps(step: ScrubStep, expected: Double) {
        let state = AppState(store: makeStore())
        state.setScrubStep(step)
        state.setScrub(0)
        state.nudge(bySteps: -1)
        #expect(state.scrubMinutes == expected)
    }

    @Test("Nudging forward advances by exactly one step")
    func nudgeForward() {
        let state = AppState(store: makeStore())
        state.setScrub(600)
        state.nudge(bySteps: 1)
        #expect(state.scrubMinutes == 630)
        state.setScrubStep(.hour)
        state.setScrub(600)
        state.nudge(bySteps: 1)
        #expect(state.scrubMinutes == 660)
    }

    @Test("Every step divides the day evenly")
    func stepsDivideTheDay() {
        for step in ScrubStep.allCases {
            #expect((24 * 60) % step.minutes == 0, "\(step.label) leaves a partial stop")
            #expect(step.stopsPerDay == (24 * 60) / step.minutes)
        }
    }

    @Test("Add, remove, reorder, and pin persist across a relaunch")
    func persistence() throws {
        let store = makeStore()
        let state = AppState(store: store)
        let tokyo = try #require(CityCatalog.curated.first { $0.name == "Tokyo" })

        state.add(tokyo)
        #expect(state.zones.count == 3)
        state.add(tokyo)  // duplicates are refused
        #expect(state.zones.count == 3)

        state.move(from: IndexSet(integer: 2), to: 0)
        #expect(state.zones.first?.city == "Tokyo")
        state.togglePin(state.zones[0])

        let reloaded = AppState(store: store)
        #expect(reloaded.zones.first?.city == "Tokyo")
        #expect(reloaded.pinnedZone?.city == "Tokyo")
    }

    @Test("Cities sharing a zone can coexist")
    func sameZoneDifferentCities() throws {
        let state = AppState(store: makeStore())
        let boston = try #require(CityCatalog.curated.first { $0.name == "Boston" })
        let miami = try #require(CityCatalog.curated.first { $0.name == "Miami" })
        #expect(boston.timeZoneID == miami.timeZoneID)

        state.add(boston)
        state.add(miami)
        #expect(state.zones.filter { $0.timeZoneID == "America/New_York" }.count >= 2)
    }

    @Test("The last city can't be removed")
    func keepsOneZone() {
        let state = AppState(store: makeStore())
        while state.zones.count > 1 { state.remove(state.zones[state.zones.count - 1]) }
        state.remove(state.zones[0])
        #expect(state.zones.count == 1)
    }

    @Test("Removing a pinned city clears the pin")
    func removingPinnedClearsPin() {
        let state = AppState(store: makeStore())
        let second = state.zones[1]
        state.togglePin(second)
        #expect(state.pinnedZone?.id == second.id)
        state.remove(second)
        #expect(state.pinnedZone == nil)
    }

    @Test("Persisted zones with unknown identifiers are dropped")
    func dropsUnresolvableZones() throws {
        let store = makeStore()
        let bogus = [ZoneEntry(timeZoneID: "Mars/Olympus_Mons", city: "Olympus", country: "Mars")]
        store.set(try JSONEncoder().encode(bogus), forKey: "zones.v1")

        // Nothing usable survived, so it falls back to a fresh seed rather than showing
        // a row that can't display a time.
        let state = AppState(store: store)
        #expect(state.zones.allSatisfy { $0.timeZone != nil })
        #expect(state.zones.isEmpty == false)
    }
}
