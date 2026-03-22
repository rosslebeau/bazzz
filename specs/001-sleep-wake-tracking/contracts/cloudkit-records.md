# CloudKit Record Schemas

**Feature Branch**: `001-sleep-wake-tracking`
**Date**: 2026-03-21
**Database**: Public

These record types define the shape of data in the CloudKit public
database. All devices read and write these records. The schemas
below are the authoritative contract for cross-device data exchange.

## Record Type: `SleepWakeEvent`

| Field | CKRecord Type | Description |
|-------|---------------|-------------|
| `id` | `String` | UUID string. Used as `CKRecord.ID.recordName`. |
| `timestamp` | `Date` | When the state transition occurred. |
| `eventType` | `String` | `"wentToSleep"` or `"wokeUp"` |
| `createdAt` | `Date` | When this record was first created. |

**Indexes** (configured in CloudKit Dashboard):
- `timestamp` (sortable, queryable) — primary ordering for queries
- `eventType` (queryable) — for filtered queries

**Subscriptions**:
- `CKQuerySubscription` on `SleepWakeEvent` with
  `NSPredicate(value: true)`, firing on creation, update, and
  deletion. Silent push with `shouldSendContentAvailable = true`.

## Record Type: `NotificationRule`

| Field | CKRecord Type | Description |
|-------|---------------|-------------|
| `id` | `String` | UUID string. Used as `CKRecord.ID.recordName`. |
| `monitoredState` | `String` | `"awake"` or `"asleep"` |
| `durationThreshold` | `Double` | Seconds. Must be > 0. |
| `isEnabled` | `Int64` | `1` = enabled, `0` = disabled |

**Subscriptions**:
- `CKQuerySubscription` on `NotificationRule` with
  `NSPredicate(value: true)`, firing on creation, update, and
  deletion. Silent push.

## Record Type: `NotificationSettings`

| Field | CKRecord Type | Description |
|-------|---------------|-------------|
| `id` | `String` | Fixed value `"default"`. Singleton. Used as `CKRecord.ID.recordName`. |
| `defaultSnoozeInterval` | `Double` | Seconds. Default: 600. |

**Subscriptions**:
- `CKQuerySubscription` on `NotificationSettings` with
  `NSPredicate(value: true)`, firing on update. Silent push.

## Conflict Resolution Policy

All record saves use `CKModifyRecordsOperation` with
`savePolicy = .ifServerRecordUnchanged`.

On `CKError.serverRecordChanged`:
1. Compare `createdAt` (for events) or `modifiedDate` system field
   (for rules/settings) between client and server records.
2. Take the server record instance (which has the current
   `recordChangeTag`), overwrite its fields with the winning
   values, and re-save.
3. Update the local SwiftData store with the resolved record.

## Container

- **Container identifier**: `iCloud.com.bazzz.app`
  (configurable in Xcode Signing & Capabilities)
- **Database scope**: Public
