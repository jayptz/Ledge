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

- [ ] Memory shows used / total GB, a thin bar, and disk free GB.
- [ ] CPU is its own tile, with a percent, a thin bar, and the core count. The percent changes within a couple of seconds.

Weather

- [ ] The weather tile shows a rounded temperature, an SF Symbol, and the day's high and low.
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
- [ ] Battery, Memory, and CPU sit in the first row. Weather, Focus, and Date sit in the second.
- [ ] Each small tile shows a label, a large value, and one detail line. Nothing is clipped.
- [ ] The top of the open panel stays black and merges with the notch, then fades into a soft color wash.
- [ ] While music is playing, the wash picks up the album artwork colors. With nothing playing, it is a faint accent gradient.
- [ ] Tiles and the music card look like Liquid Glass, with edge highlights, not flat gray plates.
- [ ] Every tile is fully visible. Buttons and the date are not cut off at the bottom.
- [ ] Text stays readable over the wash.
- [ ] Changing numbers (battery, CPU, temperature, timer, song time) roll instead of jumping.
- [ ] Tiles spring in one after another when the panel opens.
- [ ] System Settings → Accessibility → Display → Reduce Motion: panel and tiles fade instead of springing.
- [ ] System Settings → Accessibility → Display → Reduce Transparency: tiles use a thin material instead of glass.

## Phase 2: file shelf

Not in this build yet.

## Phase 3: cosmetics

Not in this build yet.

## Phase 4: extras

Not in this build yet.
