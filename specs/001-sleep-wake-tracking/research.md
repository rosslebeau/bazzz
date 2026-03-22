# Research: Sleep & Wake Tracking

**Feature Branch**: `001-sleep-wake-tracking`
**Date**: 2026-03-21

## R1: CloudKit Public Database Sync Strategy

**Decision**: Manual CloudKit operations (save/fetch/subscribe) with
SwiftData as local-only persistence. No CKSyncEngine.

**Rationale**: CKSyncEngine only supports the private and shared
databases — it relies on `CKFetchDatabaseChanges` and
`CKFetchRecordZoneChanges`, which are not available for the public
database. Since the constitution mandates the public database for
shared access across devices (potentially different iCloud accounts),
manual operations are the only viable path.

SwiftData's built-in CloudKit sync also only supports the private
database (`ModelConfiguration.cloudKitDatabase` has no `.public`
option). Therefore SwiftData is used purely for local persistence
(CloudKit sync disabled), with a separate `CloudKitService` handling
all public database operations.

**Alternatives considered**:
- **CKSyncEngine + private database**: Would give Apple's sync
  engine for free, but records would be per-user. Shared visibility
  would require `CKShare` and the shared database, adding complexity
  disproportionate to a 2-person app.
- **No local persistence (CloudKit-only)**: Too slow, no offline
  access. Rejected.
- **CoreData + NSPersistentCloudKitContainer**: Only works with
  private database. Same limitation as SwiftData's CloudKit sync.

## R2: CloudKit Real-Time Sync Mechanism

**Decision**: `CKQuerySubscription` on the public database with
silent push notifications, plus manual fetch on app foreground.

**Rationale**: `CKDatabaseSubscription` does not support the public
database (it tracks zone-level changes). `CKQuerySubscription` is
the correct subscription type for the public database — it fires
when records matching a predicate are created, updated, or deleted.

Silent pushes (`shouldSendContentAvailable = true`) require the
Push Notifications entitlement but do NOT require user permission.
They are best-effort — iOS may throttle delivery. A manual fetch on
`sceneDidBecomeActive` provides catch-up sync.

**Alternatives considered**:
- **Polling on a timer**: Simpler but wasteful and less responsive.
  Rejected in favor of push-based approach.

## R3: CloudKit Conflict Resolution

**Decision**: Use `.ifServerRecordUnchanged` save policy, catch
`CKError.serverRecordChanged`, resolve with timestamp comparison.

**Rationale**: When a save conflicts, CloudKit returns the client
record, server record, and ancestor record. For sleep/wake events
(which are immutable once created), conflicts are extremely rare.
When they do occur (e.g., two devices recording different events
simultaneously), we compare timestamps and re-save using the server
record instance (which has the correct `recordChangeTag`).

**Key implementation detail**: The local model must store the
`CKRecord` system fields as archived `Data` (via
`NSKeyedArchiver`). When saving back, unarchive to get a `CKRecord`
with the server's change tag. Without this, every save is treated
as a new record or causes a conflict.

## R4: CKRecord ↔ Typed Model Conversion

**Decision**: Protocol-based approach with `Sendable` structs.
Define a `CloudKitRecordable` protocol with `init(record:) throws`
and `toCKRecord() -> CKRecord`.

**Rationale**: Swift 6 strict concurrency requires `Sendable` types
at concurrency boundaries. Simple value-type structs (with `String`,
`Date`, `Int`, enum fields) are implicitly `Sendable`. `CKRecord`
is also `Sendable` in recent SDKs. A throwing initializer cleanly
handles missing or mistyped fields.

Enum fields use `String` raw values stored in `CKRecord` string
fields. The `systemFields` are archived as `Data` and stored in
SwiftData alongside the model for conflict-safe round-tripping.

## R5: Local Notification Scheduling

**Decision**: `UNTimeIntervalNotificationTrigger` for duration-based
alerts. Background `UNNotificationAction` for snooze.

**Rationale**: `UNTimeIntervalNotificationTrigger` takes a
`TimeInterval` (seconds from now), which maps directly to the
use case: "alert N seconds after the state transition." Simpler
than `UNCalendarNotificationTrigger`, which requires `DateComponents`
decomposition.

For snooze: a `UNNotificationAction` with identifier `"snooze"` and
no `.foreground` option (background action). When tapped, iOS
launches the app in the background to call
`userNotificationCenter(_:didReceive:)`, where the handler schedules
a new notification with the snooze interval. This works even when
the app is terminated.

**Key constraints**:
- iOS limits pending notifications to 64 per app (soonest-firing
  64 are kept, rest silently discarded). Well within our needs.
- Minimum interval for non-repeating triggers: any positive value.
  For repeating triggers: 60 seconds. Not relevant to our use case.

## R6: Notification Cancellation on State Change

**Decision**: Use structured notification identifiers with
`removePendingNotificationRequests(withIdentifiers:)`.

**Rationale**: Each notification identifier follows the pattern
`"state-{state}-rule-{ruleId}"` (or `"-snooze-{n}"` for snoozed
follow-ups). On state change, query pending requests with
`getPendingNotificationRequests()`, filter by identifier prefix for
the old state, and cancel them. This is more robust than tracking
identifiers in memory because it works after app termination.

## R7: Swift 6 Concurrency with UNUserNotificationCenterDelegate

**Decision**: Use isolated conformance (Swift 6.2 default with
Approachable Concurrency in Xcode 26).

**Rationale**: In Xcode 26, `InferIsolatedConformances` is enabled
by default. A `@MainActor` delegate class conforming to
`UNUserNotificationCenterDelegate` "just works" — the compiler
infers that the conformance is `@MainActor`-isolated. No
`@preconcurrency` annotation needed.

A dedicated `NotificationDelegate` class handles all notification
callbacks. It is set as the delegate on
`UNUserNotificationCenter.current()` in the app entry point.
