# Quickstart: Subtle Sync Indicator

**Feature**: 003-subtle-sync-indicator
**Date**: 2026-03-24

## What This Feature Does

Adds a subtle, app-wide visual indicator that shows when the app is syncing data with CloudKit. The indicator is visible on all tabs, doesn't interfere with content, and briefly communicates sync failures.

## Key Files to Modify

### New Files
- `Bazzz/Bazzz/Services/SyncMonitor.swift` — Observable sync state tracker
- `Bazzz/Bazzz/Views/SyncIndicatorView.swift` — Subtle sync indicator UI component
- `Bazzz/BazzzTests/Services/SyncMonitorTests.swift` — Unit tests for SyncMonitor

### Modified Files
- `Bazzz/Bazzz/BazzzApp.swift` — Create SyncMonitor, wrap sync calls in `trackSync()`, add overlay to TabView
- `Bazzz/Bazzz/CloudKit/CloudKitSubscriptionManager.swift` — Wrap push notification sync in `trackSync()`
- `Bazzz/Bazzz/Services/Protocols/` — Add SyncMonitorProtocol (for testability)
- `Bazzz/BazzzTests/Mocks/` — Add MockSyncMonitor

## Architecture

```
SyncMonitor (@Observable @MainActor)
    │
    ├── trackSync() called by:
    │     ├── BazzzApp.task (initial fetch)
    │     ├── BazzzApp foreground handler
    │     └── CloudKitSubscriptionManager
    │
    └── observed by:
          └── SyncIndicatorView (overlay on TabView)
```

## How to Test

```bash
# Run unit tests
flowdeck test --target BazzzTests

# Verify SyncMonitor tracks state correctly
# - idle → syncing → idle on successful sync
# - idle → syncing → idle with failed result on error
# - Concurrent syncs stay in syncing until all complete
# - hasCompletedInitialFetch set on first completion
```

## Dependencies

- No new external dependencies
- Companion feature: 002-initial-load-state (shares SyncMonitor's `hasCompletedInitialFetch`)
