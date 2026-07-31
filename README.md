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
> pre-built copy that arrives as a download gets blocked with a warning instead. Building
> takes one extra minute and skips all of that.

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

**Right-click the globe** for a quick menu: Show Times, Settings…, and Quit.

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

## License

MIT — do what you like with it.
