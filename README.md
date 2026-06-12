# StatusBarMonitor

A native macOS menu bar utility for live CPU and memory monitoring, implemented with Swift, AppKit, and OpenSpec change artifacts.

## Requirements

- macOS 13 or newer
- Swift 6 toolchain or Xcode command line tools

## Build

```bash
swift build
```

## Run

```bash
swift run StatusBarMonitor
```

The app appears in the macOS menu bar and does not show a Dock icon. Click the status item to view detailed CPU usage, memory usage, free memory, used memory, system uptime, a manual refresh action, and quit.

## OpenSpec

The implementation was driven by the OpenSpec change in:

```text
openspec/changes/add-status-bar-system-monitor/
```

Key artifacts:

- `proposal.md`: intent, scope, and impact
- `specs/status-bar-monitor/spec.md`: behavior requirements and scenarios
- `design.md`: implementation approach
- `tasks.md`: implementation checklist
