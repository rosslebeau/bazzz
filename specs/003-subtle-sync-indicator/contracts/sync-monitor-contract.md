# Contract: SyncMonitor

**Feature**: 003-subtle-sync-indicator
**Date**: 2026-03-24

## Interface

SyncMonitor is an `@Observable @MainActor` class that provides app-wide sync lifecycle state. It is the single source of truth for whether a sync is in progress, what the last result was, and whether the initial fetch has completed.

### Observable Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `phase` | `SyncPhase` | `.idle` | Whether a sync is currently active. |
| `lastResult` | `SyncResult` | `.none` | Outcome of the most recently completed sync. |
| `hasCompletedInitialFetch` | `Bool` | `false` | Set to `true` after the first sync completes (success or failure). Never resets to `false`. |

### Methods

#### `trackSync(_ operation: () async throws -> Void) async`

Wraps an async sync operation with lifecycle tracking.

**Behavior**:
1. Increments internal in-flight counter
2. Sets `phase` to `.syncing` (if not already)
3. Awaits the provided operation
4. Decrements in-flight counter
5. If counter reaches 0: sets `phase` to `.idle` and updates `lastResult` to `.succeeded` or `.failed(error)`
6. On first-ever completion: sets `hasCompletedInitialFetch` to `true`

**Concurrency**: Multiple `trackSync` calls may overlap. `phase` remains `.syncing` until ALL tracked operations complete. The `lastResult` reflects the outcome of the last operation to finish — if any operation fails, the result is `.failed`.

### Enums

```
SyncPhase: idle | syncing
SyncResult: none | succeeded | failed(Error)
```

## Usage Pattern

Callers wrap their existing sync calls:

```
// Before (current):
try await eventStore.fetchAll()

// After (with SyncMonitor):
await syncMonitor.trackSync {
    try await eventStore.fetchAll()
}
```

The sync indicator UI observes `syncMonitor.phase` and `syncMonitor.lastResult` to show/hide/animate the indicator.

## Consumers

| Consumer | Reads | Writes |
|----------|-------|--------|
| BazzzApp (initial fetch) | — | `trackSync()` |
| BazzzApp (foreground handler) | — | `trackSync()` |
| CloudKitSubscriptionManager | — | `trackSync()` |
| Sync Indicator View | `phase`, `lastResult` | — |
| Tab content views (002) | `hasCompletedInitialFetch` | — |

## Testing

SyncMonitor is testable in isolation by passing mock async closures to `trackSync()`. No CloudKit or SwiftData dependency.
