# 🌍 TimeSlider

**Slide through your day and watch every timezone move with it.**

A tiny macOS menu bar app that answers the question you ask three times a week:
*"If we meet at 4 PM my time — what time is that for them?"*

<img src="docs/popover.png" width="420" alt="TimeSlider showing Cairo, New York, San Francisco, London and Tokyo side by side">

---

## Why

It's **4:00 PM in Cairo**. You want to book a call with a colleague in **San Francisco**.

Doing that in your head means remembering that California is 10 hours behind, that the gap
changes when either country switches to summer time, and that "10 hours behind" isn't even
true for part of the year.

TimeSlider just shows you: **it's 6:00 AM there.** Don't send that invite.

Drag the slider to 6 PM Cairo and San Francisco reads 8:00 AM — that's your window. No
maths, no browser tab.

---

## Install

### If you have Xcode installed ✅ *(recommended)*

Two commands. You'll have it running in about a minute:

```bash
git clone https://github.com/heba-mekawi/TimeSlider.git
```

```bash
cd TimeSlider && ./Scripts/build-app.sh --run
```

Look up at your menu bar — there's a new 🌐 globe. Click it.

> **Why build it yourself?** Apps you compile locally are trusted by macOS automatically. A
> pre-built copy that arrives as a download gets blocked with a scary warning instead (see
> [Sharing it](#sharing-it-with-a-friend)). Building takes one extra minute and skips all of that.

**To keep it permanently**, move it into your Applications folder:

```bash
cp -R dist/TimeSlider.app /Applications/
```

Then open **Settings → General → Launch TimeSlider at login** so it's always there.

<details>
<summary>Build failed? Here's the usual fix</summary>

If the build complains about missing tools, macOS is probably pointed at the Command Line
Tools instead of the full Xcode. Point it at Xcode:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

Don't have Xcode at all? The Command Line Tools are a much smaller download and are enough
to build this:

```bash
xcode-select --install
```

</details>

### Requirements

- macOS 14 (Sonoma) or newer
- Xcode, or just the Command Line Tools
- No other dependencies — it's plain SwiftUI

---

## Using it

### The popover — read it, drag it

Click the globe. You get your cities, their current times, and a slider.

| What you see | What it means |
|---|---|
| ☀️ / 🌙 | Whether it's daytime there right now (6 AM – 6 PM) |
| `GMT+3` | That city's offset **at the moment shown** — it follows summer time |
| **Tomorrow** / **Yesterday** | That city is on a different calendar day than you |
| `Now` badge | The slider is tracking the real clock |
| `Back to now` | Jump the slider back to the present |

**Drag the slider** and every city updates together. Left and right arrow keys nudge it one
step at a time.

### Settings — everything else

Click the ⚙️ gear in the top-right corner. It opens a separate window, so the popover itself
stays clean and glanceable.

<img src="docs/settings.png" width="420" alt="The Cities tab in Settings, with a reorderable list and a city search">

**Cities tab**

- **Add** — search by city *or* country. Typing `egypt` finds Cairo and Alexandria; typing
  `san` finds San Francisco. Press Return to add the top result.
- **Remove** — the 🗑 trash icon
- **Reorder** — drag the ≡ handle. Put the people you care about most at the top.
- **Pin** — the 📌 icon puts that city's time in the menu bar itself, so you can see it
  without clicking anything: `🌐 SF 6:00 AM`

**General tab**

- **Slider steps** — 30 minutes or 1 hour, whichever suits how you schedule
- **Launch at login**
- **Quit**

Everything you set is remembered between launches.

---

## About summer time ☀️❄️

This is the part quick timezone tools tend to get wrong, so it's worth being explicit.

TimeSlider never uses fixed offsets. Every calculation asks macOS's timezone database what
the offset actually was *on that date*, so seasonal clock changes are handled per city:

- **Cairo** is `GMT+2` in winter and `GMT+3` in summer. Egypt brought back summer time in
  2023 — in 2026 the clocks go forward on **24 April** and back on **29 October**.
- **San Francisco** is `GMT-8` in winter and `GMT-7` in summer, and it switches on
  *different dates* than Egypt does.

So the gap between Cairo and San Francisco is **not a constant**. In 2026 it's 10 hours for
316 days of the year — and 9 hours for the other 49, during the stretches when one country
has already switched and the other hasn't. TimeSlider shows the right answer on every one of
those days.

The test suite pins both Egyptian transitions to the exact hour — including the 11 PM that
happens *twice* on the October night the clocks go back.

---

## Sharing it with a friend

The app is **ad-hoc signed** — not registered with Apple, because that costs $99/year. macOS
therefore blocks it if it arrives as a download instead of being built locally.

**Best option:** send them this repo link and the two commands above. Nothing to click through.

**If they can't build it:** make a universal copy that also runs on older Intel Macs, and zip it:

```bash
./Scripts/build-app.sh --universal && ditto -c -k --keepParent dist/TimeSlider.app ~/Desktop/TimeSlider.zip
```

They unzip it, drag it to `/Applications`, then run this **once** to clear the download flag:

```bash
xattr -dr com.apple.quarantine /Applications/TimeSlider.app
```

Without that, macOS refuses to open it. Warn them that the warning looks alarming — it's
accurate but unhelpful: the app is unsigned, not unsafe. On macOS 15+, right-click → Open no
longer works around it; the alternative is **System Settings → Privacy & Security → Open
Anyway** after the first blocked attempt.

---

## Development

```bash
swift build                    # compile
swift test                     # 34 tests
./Scripts/build-app.sh --run   # build the .app bundle and launch it
```

Conversion tests are pinned to fixed instants and cross-checked against Python's `zoneinfo`,
covering a half-hour zone (Kolkata, `GMT+5:30`), a DST-active zone (London on BST), a
date-line rollover (Auckland), and Egypt's own transitions.

### Layout

| Path | What's in it |
|---|---|
| `TimeSliderApp.swift` | `@main`, the menu bar scene, the menu bar label |
| `State/AppState.swift` | All mutable state: cities, slider position, live mode, persistence |
| `Support/Formatters.swift` | Every date calculation and string; cached formatters |
| `Support/SettingsWindow.swift` | Owns the Settings window and its activation policy |
| `Models/CityCatalog.swift` | ~190 curated cities, plus a full IANA fallback |
| `Views/` | Popover, city row, slider, settings, city picker |

### Four things that will bite you if you change them

1. `MenuBarExtra` must stay `.menuBarExtraStyle(.window)`. The default `.menu` style cannot
   host a `Slider` at all.
2. The slider is **continuous**; snapping happens in `AppState.setScrub`. Using
   `Slider(step:)` makes macOS draw one tick mark per step, which looks like noise.
3. Settings switches the app to `.regular` activation while open and back to `.accessory` on
   close. This is load-bearing — as `.accessory` the window opens but never becomes key,
   which leaves the city search field unable to accept typing.
4. Adding, removing, reordering and pinning belong to Settings **only**. The popover is
   read-only on purpose so it stays glanceable.

<details>
<summary>Screenshot &amp; verification hooks</summary>

A menu bar popover can't be clicked open from a script, so the app can render itself to a
PNG. All env-gated and inert in normal use.

| Variable | Effect |
|---|---|
| `TIMESLIDER_DEBUG_WINDOW=1` | Also open the UI in an ordinary window |
| `TIMESLIDER_SNAPSHOT=<path>` | Render the UI to a PNG, then exit |
| `TIMESLIDER_SNAPSHOT_VIEW=settings\|settings-cities\|settings-general` | Which surface to capture |
| `TIMESLIDER_DEFAULTS_SUITE=<name>` | Persist to a throwaway domain instead of real prefs |
| `TIMESLIDER_SNAPSHOT_CITIES=Tokyo,London` | Add cities before capture |
| `TIMESLIDER_SNAPSHOT_SCRUB=960` | Scrub to a minute-of-day (960 = 4:00 PM) |
| `TIMESLIDER_SNAPSHOT_STEP=30\|60` | Set the slider step |
| `TIMESLIDER_SNAPSHOT_PIN=<city>` | Pin a city |
| `TIMESLIDER_SNAPSHOT_APPEARANCE=light\|dark` | Force an appearance |
| `TIMESLIDER_SNAPSHOT_DELAY=<seconds>` | Layout settle time (default 1.5) |
| `TIMESLIDER_SMOKE_SETTINGS=1` | Open Settings, print whether it took keyboard focus, exit |

The screenshots in this README were generated with exactly these:

```bash
TIMESLIDER_DEFAULTS_SUITE=ts.doc TIMESLIDER_SNAPSHOT=docs/popover.png \
  TIMESLIDER_SNAPSHOT_CITIES="San Francisco,London,Tokyo" \
  TIMESLIDER_SNAPSHOT_STEP=60 TIMESLIDER_SNAPSHOT_SCRUB=960 \
  ./dist/TimeSlider.app/Contents/MacOS/TimeSlider
```

Capture uses `NSView.cacheDisplay`, not `ImageRenderer`, so it grabs the real view hierarchy
including AppKit-backed `List` content, and needs no screen-recording permission. Two
gotchas: `cacheDisplay` drops SwiftUI text layers unless the captured view has an opaque or
material background, and it can't capture text inside a `TabView` — which is why the
`settings-cities` / `settings-general` hosts render a tab's body directly.

</details>

---

## License

MIT — do what you like with it.
