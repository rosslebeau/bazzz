# Research: Subtle Sync Indicator

**Feature**: 003-subtle-sync-indicator
**Date**: 2026-03-24

## R1: Current Sync State Tracking

**Decision**: The app currently has no sync state tracking. EventStore, CloudKitService, and all ViewModels have zero awareness of whether a sync is in progress, succeeded, or failed. A new observable sync state mechanism must be introduced.

**Rationale**: EventStore.fetchAll() is async and throws, but callers (BazzzApp.task, foreground notification handler) fire it without exposing any intermediate "syncing" signal to the UI layer. ViewModels derive display state purely from the `events` array — e.g., `isFirstLaunch` is just `events.isEmpty`, which is indistinguishable from "hasn't loaded yet."

**Alternatives Considered**:
- **Add sync state directly to EventStore**: Simplest approach but mixes data storage concerns with sync lifecycle concerns. EventStore already has a clear role (data + mutations). Rejected in favor of a dedicated observable.
- **Add sync state to each ViewModel individually**: Would result in duplicated tracking logic across 3 ViewModels. Rejected because sync is an app-wide concern, not per-tab.
- **Dedicated SyncMonitor observable**: A single `@Observable @MainActor` class that all views can observe. Clean separation, single source of truth. **Selected.**

## R2: Sync Trigger Points

**Decision**: There are exactly 3 sync triggers that the indicator must cover:

1. **App launch** — `BazzzApp.task` calls `eventStore.fetchAll()` + `notificationSettingsVM.fetchFromCloudKit()`
2. **Foreground activation** — `UIScene.didActivateNotification` handler calls the same two methods
3. **CloudKit push notification** — `CloudKitSubscriptionManager` calls `eventStore.fetchAll()` on remote change notification

All three must signal the SyncMonitor.

**Rationale**: These are the only places in the codebase where CloudKit fetch operations are initiated. Background fire-and-forget saves (on add/edit/delete) are local-first and should NOT trigger the sync indicator — the user's action already completed locally.

**Alternatives Considered**:
- Track individual CloudKit saves as sync activity: Rejected — these are background fire-and-forget operations, and showing a sync indicator on every button press would feel noisy and contradict the "subtle" requirement.

## R3: Minimum Display Duration Strategy

**Decision**: Use a display-side minimum duration rather than artificially delaying the sync completion signal. The SyncMonitor reports sync completion immediately, but the UI layer holds the indicator visible for a minimum of ~1 second from when it first appeared.

**Rationale**: Keeps the sync state model truthful (it reflects actual sync state) while giving the UI responsibility for smooth UX. This also means the data layer can react to sync completion immediately without waiting for an animation timer.

**Alternatives Considered**:
- Delay the sync completion signal in SyncMonitor: Would make the state model lie about completion time. ViewModels observing sync state for data refresh purposes would be artificially delayed. Rejected.
- No minimum duration: Fast syncs would flash the indicator for a few milliseconds, which is worse than not showing it at all. Rejected per spec edge case.

## R4: Failure State Duration

**Decision**: On sync failure, the indicator transitions to a failure appearance for approximately 2-3 seconds, then fades out. The failure state is ephemeral — it communicates "sync didn't work" without requiring user action, since cached data is still valid.

**Rationale**: The spec says failure should be "proportional to the severity" and "not alarming." A brief, auto-dismissing failure state matches this. A persistent failure badge would feel heavy for an app where cached data is always usable.

**Alternatives Considered**:
- Persistent failure badge until next successful sync: Too heavy; the app works fine offline. Rejected.
- No failure indication (just hide indicator): Violates FR-006. Rejected.
- User-dismissible alert: Overkill for a non-blocking failure. Rejected.

## R5: UI Placement

**Decision**: The sync indicator should be placed at the app-wide level (not per-tab). It should be a non-intrusive element that doesn't displace content.

**Rationale**: Sync is an app-wide operation. Placing the indicator at the TabView level (e.g., in the navigation area, toolbar, or as an overlay) ensures visibility across all tabs without per-tab implementation. The specific visual design is deferred to the design owner per constitution (Design Ownership section).

**Alternatives Considered**:
- Per-tab indicator: Redundant implementation, and sync is global. Rejected.
- Tab bar badge: Possible but repurposes tab badges for something other than their standard meaning. Not selected as primary option.

## R6: Interaction with 002-initial-load-state

**Decision**: This feature (003) and 002-initial-load-state are complementary and share the same underlying sync state. The SyncMonitor serves both features:
- 002 uses `hasCompletedInitialFetch` to gate between loading screen and content
- 003 uses `isSyncing` / `syncResult` to show/hide the sync indicator

Both can be properties on the same SyncMonitor, or 002's loading state can be derived from SyncMonitor + "has local cache" checks.

**Rationale**: A single source of truth for sync state prevents divergent state bugs. The two features have different UI representations but depend on the same underlying data.
