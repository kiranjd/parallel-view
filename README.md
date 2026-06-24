# Parallel View

Parallel View is a small macOS menu bar app for arranging related app windows into predictable, low-overlap working layouts.

The first supported profile is the Codex desktop app. Parallel View watches Codex windows, arranges them across built-in and external displays, and keeps the layout stable as windows open, close, or move.

## Features

- Native macOS menu bar app.
- Accessibility-based window management.
- Stable reflow: existing windows keep their slots when possible.
- Executive reflow: new or overlapping windows are assigned to non-overlapping slots.
- External display layouts:
  - 1 window: half screen
  - 2 windows: 50/50
  - 3 windows: thirds
  - 4-6 windows: thirds with lower slots filled left-to-right
- Built-in display layouts:
  - 1 window: full screen
  - 2 windows: split
  - 3-4 windows: compact grid
- Mixed display mode:
  - external first
  - then two windows on the Mac display
  - then overflow back to the external display
- Optional Codex-specific helpers:
  - detect new Codex threads from the local Codex thread database
  - open a new Codex window for a new thread
  - block Codex sidebar hover with a tiny invisible shield while leaving Cmd+B intact

## Requirements

- macOS 14 or newer
- Swift 5.9 or newer
- Accessibility permission for `Parallel View.app`

## Build

```bash
swift build --product ParallelView
```

## Run

```bash
./script/build_and_run.sh
```

Install the app bundle into `/Applications`:

```bash
./script/build_and_run.sh --install
```

The app appears as `PV` in the menu bar.

## Permissions

Parallel View needs Accessibility permission to inspect and move windows.

1. Launch Parallel View.
2. Open `PV` > `Accessibility...`.
3. Enable `Parallel View` in System Settings > Privacy & Security > Accessibility.
4. Use `PV` > `Reflow Now`.

## Controls

The top menu panel is clickable:

- `External`, `Both`, `Mac`: choose the target display policy.
- `Auto`, `1/2`, `1/3`, `2L`, `2R`, `6`: choose the layout mode.

Menu toggles:

- `Auto Reflow`: recompute when managed windows open or close.
- `Open Window For New Thread`: open and assign a new Codex window when a new local Codex thread appears.
- `Block Sidebar Hover`: place a tiny invisible shield on the left edge of each Codex window. Cmd+B and toolbar/sidebar buttons still work.

## Commands

```bash
./script/build_and_run.sh --test-mode
./script/build_and_run.sh --once
./script/build_and_run.sh --verify
./script/build_and_run.sh --logs
```

## Signing

`script/build_and_run.sh` automatically uses the first available Developer ID or Apple Development signing identity. You can override it:

```bash
PARALLEL_VIEW_SIGN_IDENTITY="Developer ID Application: Example (TEAMID)" ./script/build_and_run.sh --install
```

For local development with no signing identity, the script falls back to ad-hoc signing.

## State

Parallel View stores local state at:

```text
~/Library/Application Support/ParallelView/state.json
```

The current Codex profile reads the local Codex state database from:

```text
~/.codex/state_5.sqlite
```

## Scope

Parallel View is intentionally small. It is not a general tiling window manager yet. The architecture is split so the core layout planner and optimizer can grow into additional app profiles without tying the whole project to Codex.

## License

MIT
