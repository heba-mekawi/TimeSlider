# TimeSlider

**Slide through your day across every timezone** — a macOS menu bar app.

Pick the cities you care about and see the current time in each. Then drag the slider: every
city moves together, so "if we meet at 3 PM my time, what's that for them?" is one gesture
instead of mental arithmetic.

Requires macOS 14+. Built with SwiftUI `MenuBarExtra`; no dependencies.

## Build and run

```bash
./Scripts/build-app.sh --run
```

That produces `dist/TimeSlider.app` and launches it. Look for the globe in your menu bar —
there's no Dock icon (`LSUIElement`). Drop `--run` to build without launching.

To keep it around, move the bundle where you want it:

```bash
cp -R dist/TimeSlider.app /Applications/
```

## Sharing it with someone else

The app is **ad-hoc signed**, so Gatekeeper rejects it once it has been downloaded or
AirDropped (`spctl -a dist/TimeSlider.app` reports `rejected`). Removing that friction
entirely needs a paid Apple Developer ID plus notarisation. Two ways around it:

**If they can run Xcode** — send them the repo. Locally built apps are never quarantined,
so there's no warning to click through at all:

```bash
git clone <your-repo-url> && cd TimeSlider && ./Scripts/build-app.sh --run
```

**If they just want the app** — build universal so it also runs on Intel Macs, zip it,
and send that:

```bash
./Scripts/build-app.sh --universal && ditto -c -k --keepParent dist/TimeSlider.app ~/Desktop/TimeSlider.zip
```

They unzip, drag `TimeSlider.app` to `/Applications`, and clear the download flag once:

```bash
xattr -dr com.apple.quarantine /Applications/TimeSlider.app
```

Without that command macOS refuses to open it. On macOS 15 and later, right-clicking →
Open no longer bypasses this for unsigned apps; the alternative is **System Settings →
Privacy & Security → Open Anyway** after the first blocked attempt.

## Using it

The menu bar popover is for reading, and it's deliberately read-only apart from the slider:

- **Slider** spans your local day. Everything moves together, so you read the answer off
  the rows. **Back to now** returns to live time. With the slider focused, ← and → move it
  one step.
- Cities on a different calendar date show a **Tomorrow** / **Yesterday** badge, and each
  row's sun/moon icon reflects local daylight hours.
- A pinned city's time also shows in the menu bar itself (`NY 4:12 PM`).

Everything you configure lives behind the **gear icon**, in a separate Settings window:

- **Cities tab** — add by searching city or country, remove, drag to reorder, and pin one
  city to the menu bar.
- **General tab** — slider step size (30 min or 1 hour), launch at login, and Quit.

Selection, order, pin, and step size all persist across launches.

### Launch at login

The Settings toggle uses `SMAppService`. Since the app is ad-hoc signed, macOS may refuse
registration until the bundle lives in `/Applications` — the toggle says so if that happens.

## Daylight saving

Every calculation goes through `TimeZone`/`Calendar` against the OS timezone database, so
seasonal clock changes are handled per-zone and per-date rather than as a fixed offset. The
GMT label you see is the offset actually in effect at the time being displayed — scrub to a
date on the other side of a transition and it updates.

Cairo is the worked example in the test suite: Egypt reinstated DST in 2023, so Cairo reads
`GMT+2` in winter and `GMT+3` in summer, switching on 2026-04-24 and back on 2026-10-29.
Tests pin both transitions to the hour, including the 23:00 that happens twice in October.

## Tests

```bash
swift test
```

Conversion cases are pinned to a fixed instant (2026-07-30 15:00 UTC) with expectations
cross-checked against Python's `zoneinfo`, covering a half-hour zone (`Asia/Kolkata`), a
DST-active zone (`Europe/London` on BST), and a date-line rollover (`Pacific/Auckland`).

## Layout

| Path | What's in it |
| --- | --- |
| `TimeSliderApp.swift` | `@main`, the `MenuBarExtra` scene, menu bar label, snapshot tooling |
| `State/AppState.swift` | All mutable state: cities, scrub position, live mode, step, persistence |
| `Support/Formatters.swift` | Every date calculation and string; cached formatters |
| `Support/SettingsWindow.swift` | Owns the Settings window and its activation policy |
| `Models/CityCatalog.swift` | ~190 curated cities, plus full IANA fallback so no zone is unreachable |
| `Models/ScrubStep.swift` | Slider step sizes; raw value is minutes and is what gets persisted |
| `Views/` | Popover root, city row, scrubber, settings, picker |

Four constraints worth knowing before editing:

- `MenuBarExtra` must keep `.menuBarExtraStyle(.window)`. The default `.menu` style cannot
  host a `Slider`.
- The scrubber is a *continuous* `Slider`; snapping happens in `AppState.setScrub`. Using
  `Slider(step:)` makes macOS draw a tick mark per step, which reads as noise at this width.
- The Settings window switches the app to `.regular` activation while open, and back to
  `.accessory` on close. This is load-bearing: as `.accessory` the window opens but never
  becomes key, which leaves the city search field unable to take keyboard input. The cost is
  a Dock icon for as long as Settings is open.
- Adding, removing, reordering and pinning belong to Settings only. The popover is read-only
  on purpose, so it stays glanceable instead of turning into a cramped editor.

## Verification hooks

A menu bar popover can't be clicked open from a script, so the app can render itself to a
PNG instead. These are all env-gated and inert in normal use.

| Variable | Effect |
| --- | --- |
| `TIMESLIDER_DEBUG_WINDOW=1` | Also open the UI in an ordinary window |
| `TIMESLIDER_SNAPSHOT=<path>` | Render the UI to a PNG, then exit |
| `TIMESLIDER_SNAPSHOT_VIEW=settings\|settings-cities\|settings-general` | Which surface to capture (default: the popover) |
| `TIMESLIDER_DEFAULTS_SUITE=<name>` | Persist to a throwaway domain instead of real prefs |
| `TIMESLIDER_SNAPSHOT_CITIES=Tokyo,London` | Add cities before capture |
| `TIMESLIDER_SNAPSHOT_SCRUB=930` | Scrub to a given minute-of-day (930 = 3:30 PM) |
| `TIMESLIDER_SNAPSHOT_STEP=30\|60` | Set the slider step before capture |
| `TIMESLIDER_SNAPSHOT_PIN=<city>` | Pin a city before capture |
| `TIMESLIDER_SNAPSHOT_APPEARANCE=light\|dark` | Force an appearance |
| `TIMESLIDER_SNAPSHOT_DELAY=<seconds>` | Layout settle time before capture (default 1.5) |
| `TIMESLIDER_SMOKE_SETTINGS=1` | Open Settings, print whether it took keyboard focus, exit |

```bash
TIMESLIDER_DEFAULTS_SUITE=tz.tmp TIMESLIDER_SNAPSHOT=/tmp/ui.png \
  TIMESLIDER_SNAPSHOT_CITIES="Tokyo,London" TIMESLIDER_SNAPSHOT_SCRUB=930 \
  ./dist/TimeSlider.app/Contents/MacOS/TimeSlider
```

The snapshot uses `NSView.cacheDisplay`, not `ImageRenderer`, so it captures the real view
hierarchy including AppKit-backed `List` content — and it needs no screen-recording
permission.

Two gotchas, both discovered the hard way:

- `cacheDisplay` drops SwiftUI's text layers unless the captured view has an opaque or
  material background. The popover has one naturally; the `settings-*` hosts add one just
  for capture. Without it you get a picture of the `List` rows and nothing else.
- `TIMESLIDER_SNAPSHOT_VIEW=settings` captures the real `TabView`, which is subject to that
  same limitation on its own chrome. Use `settings-cities` / `settings-general` to verify
  content — they host a tab's body directly.
