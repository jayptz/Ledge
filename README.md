# Perch

Personal macOS notch. macOS 14 or later, no sandbox.

```
swift run
```

Hover the notch to open the widget panel. The menu-bar bird quits. See `TESTING.md` for the Phase 1 checklist.

Tiles follow macOS 26 Liquid Glass when the system provides it, and fall back to ultra-thin material on macOS 14 and 15.

Weather coordinates, pomodoro lengths, and the collapsed timer countdown live in `Sources/Perch/Config.swift`.
