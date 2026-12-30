# Testing Perch

Build on your Mac from the repo root:

```
swift run
```

Quit from the bird in the menu bar, or Ctrl+C in the terminal.

## Phase 1: widgets

Idle

- [ ] Idle, the notch looks normal. No black box hangs below the menu bar or sits beside the notch.
- [ ] Hover the notch for a moment. The panel opens below the physical notch.
- [ ] While the panel is open, menu bar buttons beside and under the notch still click.
- [ ] Move the mouse away. The panel closes.

Battery

- [ ] The Battery tile shows Mac percent and charging or time-left text.
- [ ] Plug in and unplug. The status updates while the panel is open.
- [ ] Connect AirPods. Left / right / case (or a single Main percent) appear after a few seconds.
- [ ] Disconnect AirPods. That row disappears. If none are connected, it stays hidden.

System stats

- [ ] Memory shows used / total GB and a linear gauge.
- [ ] CPU shows a circular gauge and a percent that changes within a couple of seconds.
- [ ] Disk shows free GB.

Weather

- [ ] The weather tile shows Waterloo, a rounded temperature, and an SF Symbol.
- [ ] To use another city, change `weatherLatitude` and `weatherLongitude` in `Sources/Perch/Config.swift`.

Music

- [ ] With Spotify and Music quit, the wide card says Not playing.
- [ ] Open Spotify without playing. Perch should not launch it. Start a track. Title, artist, and artwork appear.
- [ ] Play / pause, next, and previous work from the card.
- [ ] A linear progress bar tracks the song position.
- [ ] Repeat with Apple Music. The first control attempt should ask for Automation permission. Allow Perch (or Terminal, if macOS attributes the prompt to the launcher).
- [ ] If both apps are open, the one that is playing wins.

Lyrics

- [ ] Play a song that LRCLIB knows. The current line appears, with the next line dimmed.
- [ ] The current line advances with the song.
- [ ] Play a track with no lyrics. The lyrics lines stay hidden.

Focus timer

- [ ] Start the timer. Pause and reset work.
- [ ] Close the panel while it is running. The countdown keeps going.
- [ ] With `showFocusCountdownInNotch` true, a tiny countdown sits in the notch's right ear while collapsed.
- [ ] Let a short session finish, or temporarily set `focusWorkMinutes` to 1. You should hear Glass and, if notifications are allowed, see a banner.
- [ ] Reset durations in `Config.swift` after testing.

Layout

- [ ] Music and lyrics are the wide top card.
- [ ] Battery, Memory, Weather, Focus, and Date sit in the row underneath.
- [ ] Nothing is drawn in the physical notch band.
- [ ] The top of the open panel is transparent. There is no black bar across the menu bar.
- [ ] Every tile is fully visible. Gauges, buttons, and the date are not cut off at the bottom.
- [ ] Open the panel over a window or wallpaper. Each tile should blur and tint what is behind it, not sit as a flat dark card.
- [ ] The gaps between tiles are clear, so the desktop shows through around the glass.
- [ ] Changing numbers (battery, CPU, temperature, timer, song time) roll instead of jumping.
- [ ] System Settings → Accessibility → Display → Reduce Motion: panel and tiles fade instead of springing.
- [ ] System Settings → Accessibility → Display → Reduce Transparency: tiles become solid dark instead of glass.

## Phase 2: file shelf

Not in this build yet.

## Phase 3: cosmetics

Not in this build yet.

## Phase 4: extras

Not in this build yet.
