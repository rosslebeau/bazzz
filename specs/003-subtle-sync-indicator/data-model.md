# Data Model: Subtle Sync Indicator

**Feature**: 003-subtle-sync-indicator
**Date**: 2026-03-24

## Entities

### SyncPhase (Enum)

Represents the lifecycle phase of a sync operation.

| Value | Description |
|-------|-------------|
| `idle` | No sync in progress. Default state. |
| `syncing` | One or more CloudKit fetch operations are actively in progress. |

**Notes**: This is a transient, in-memory state only. Not persisted to SwiftData or CloudKit.

### SyncResult (Enum)

Represents the outcome of the most recent completed sync.

| Value | Description |
|-------|-------------|
| `none` | No sync has completed yet (initial app state). |
| `succeeded` | Most recent sync completed without errors. |
| `failed(Error)` | Most recent sync encountered an error. The associated error provides context. |

**Notes**: Transient, in-memory. The `failed` case carries the underlying error for logging/debugging but the UI only needs to distinguish succeeded vs. failed.

### SyncMonitor (Observable Class)

Single source of truth for sync lifecycle state. App-wide, MainActor-isolated.

| Property | Type | Description |
|----------|------|-------------|
| `phase` | `SyncPhase` | Current sync phase (idle or syncing). |
| `lastResult` | `SyncResult` | Outcome of the most recent completed sync. |
| `hasCompletedInitialFetch` | `Bool` | Whether the first sync after app launch has completed (supports 002-initial-load-state). |

| Method | Signature | Description |
|--------|-----------|-------------|
| `trackSync` | `func trackSync(_ operation: () async throws -> Void) async` | Wraps a sync operation: sets phase to `.syncing`, awaits the operation, then sets phase to `.idle` and records the result. Supports concurrent tracking (stays in `.syncing` until all tracked operations complete). |

**Concurrency Model**: `@MainActor @Observable`. State mutations are always on MainActor. The async operations passed to `trackSync` may hop to other actors (e.g., CloudKitService) but the state transitions happen on MainActor.

**Concurrent Sync Handling**: An internal counter tracks how many sync operations are in flight. `phase` is `.syncing` when counter > 0 and `.idle` when counter == 0. This handles overlapping sync triggers (e.g., foreground activation while a push notification sync is still running).

## Relationships

```
BazzzApp
  └── owns SyncMonitor (single instance)
       ├── observed by: TabView overlay (sync indicator UI)
       ├── called by: BazzzApp.task (initial fetch)
       ├── called by: foreground activation handler
       └── called by: CloudKitSubscriptionManager (push notification)
```

## State Transitions

```
App Launch:
  SyncMonitor: idle/none → syncing/none → idle/succeeded (or idle/failed)
  hasCompletedInitialFetch: false → true (on first completion)

Foreground Activation:
  SyncMonitor: idle/* → syncing/* → idle/succeeded (or idle/failed)

Push Notification:
  SyncMonitor: idle/* → syncing/* → idle/succeeded (or idle/failed)

Overlapping Syncs:
  SyncMonitor: syncing/* → syncing/* (counter increments) → ... → idle/* (when last completes)
```

## No Persistence Required

All sync state is ephemeral. On app termination, state resets to `idle/none/hasCompletedInitialFetch=false`. This is correct because:
- Sync state only matters during an active session
- `hasCompletedInitialFetch` must re-evaluate on each launch (local cache presence determines whether loading screen shows, not this flag alone)
