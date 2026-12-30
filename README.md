# Perch

Personal macOS notch. macOS 14 or later, no sandbox.

```
swift run
```

Build with the Command Line Tools. Full Xcode is not required.

Hover the notch to open the widget panel. The menu-bar bird quits. See `TESTING.md` for the Phase 1 checklist.

Tiles use macOS 26 Liquid Glass that samples the desktop behind the notch panel, and fall back to a behind-window material on macOS 14 and 15.

Weather coordinates, pomodoro lengths, and the collapsed timer countdown live in `Sources/Perch/Config.swift`.
