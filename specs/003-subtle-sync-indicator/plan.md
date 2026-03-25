# Implementation Plan: Subtle Sync Indicator

**Branch**: `003-subtle-sync-indicator` | **Date**: 2026-03-24 | **Spec**: [spec.md](spec.md)
**Input**: Feature specification from `/specs/003-subtle-sync-indicator/spec.md`

## Summary

Add an app-wide, subtle sync indicator that shows whenever the app is actively fetching data from CloudKit. The approach introduces a `SyncMonitor` — a single `@Observable @MainActor` class that tracks sync lifecycle (idle/syncing/succeeded/failed) using an in-flight operation counter. Existing sync call sites (app launch, foreground activation, push notifications) wrap their fetches in `syncMonitor.trackSync {}`. A `SyncIndicatorView` overlay on the TabView observes this state to show/hide a non-intrusive indicator with smooth animations and a minimum display duration.

## Technical Context

**Language/Version**: Swift 6 with strict concurrency enabled
**Primary Dependencies**: SwiftUI, CloudKit, SwiftData, Observation framework
**Storage**: CloudKit public database (remote), SwiftData (local cache) — no new storage for this feature
**Testing**: XCTest via `flowdeck test`
**Target Platform**: iOS 26+
**Project Type**: Native iOS mobile app
**Performance Goals**: 60 fps — sync indicator animations must not cause frame drops
**Constraints**: Sync state is ephemeral (in-memory only, no persistence). Indicator must not displace content or block interaction.
**Scale/Scope**: 3 tabs, 3 sync trigger points, 1 new observable service, 1 new view component

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### Pre-Research Check

| Principle | Status | Notes |
|-----------|--------|-------|
| I. Testing Correct Behavior | PASS | SyncMonitor will have unit tests. Sync indicator behavior will be testable via mock SyncMonitor. |
| II. Type Safety & Immutable State | PASS | SyncPhase and SyncResult are value types (enums). SyncMonitor is @MainActor with no shared mutable state crossing boundaries. |
| III. Logging | PASS | SyncMonitor will log sync start/completion/failure with os.Logger, including duration. |
| Design Ownership | PASS | Plan specifies behavior and placement constraints only. Visual design (colors, animations, icon choice) deferred to design owner. |

### Post-Design Check

| Principle | Status | Notes |
|-----------|--------|-------|
| I. Testing | PASS | SyncMonitorTests cover: state transitions, concurrent tracking, first-fetch flag. MockSyncMonitor enables view testing. |
| II. Type Safety | PASS | SyncPhase/SyncResult are Sendable enums. SyncMonitor is @MainActor-isolated. trackSync closure is `@Sendable`. No mutable state shared across boundaries. |
| III. Logging | PASS | SyncMonitor logs sync lifecycle events (start, complete, fail) with durations via os.Logger subsystem/category. |
| Design Ownership | PASS | SyncIndicatorView implements behavior only. Specific visual treatment supplied separately by design owner. |

No constitution violations. Complexity Tracking section not needed.

## Project Structure

### Documentation (this feature)

```text
specs/003-subtle-sync-indicator/
├── plan.md
├── spec.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── sync-monitor-contract.md
├── checklists/
│   └── requirements.md
└── tasks.md              # Phase 2 output (/speckit.tasks command)
```

### Source Code (repository root)

```text
Bazzz/Bazzz/
├── Services/
│   ├── SyncMonitor.swift              # NEW — sync lifecycle state tracker
│   ├── SyncIndicatorState.swift       # NEW — display timing logic (min duration, failure auto-dismiss)
│   └── Protocols/
│       └── SyncMonitorProtocol.swift  # NEW — protocol for testability
├── Views/
│   └── SyncIndicatorView.swift        # NEW — thin view rendering indicator from SyncIndicatorState
├── BazzzApp.swift                     # MODIFIED — create SyncMonitor + SyncIndicatorState, wrap syncs, add overlay
└── CloudKit/
    └── CloudKitSubscriptionManager.swift  # MODIFIED — wrap push sync in trackSync

Bazzz/BazzzTests/
├── Services/
│   ├── SyncMonitorTests.swift         # NEW — SyncMonitor state transition tests
│   └── SyncIndicatorStateTests.swift  # NEW — timing behavior tests (min duration, failure auto-dismiss)
└── Mocks/
    └── MockSyncMonitor.swift          # NEW — mock for testing
```

**Structure Decision**: Follows existing project conventions. New service files go in `Services/`, new protocols in `Services/Protocols/`, new views in `Views/`, new tests mirror source structure in `BazzzTests/`. No new directories created beyond what already exists.
