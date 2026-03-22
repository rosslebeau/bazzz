# Data Model: Sleep & Wake Tracking

**Feature Branch**: `001-sleep-wake-tracking`
**Date**: 2026-03-21

## Entities

### SleepWakeEvent

A recorded moment when Baz transitioned between sleeping and
waking. Events are ordered chronologically and form alternating
pairs that define sleep and wake periods.

| Field | Type | Constraints |
|-------|------|-------------|
| id | UUID | Primary key, unique, generated on creation |
| timestamp | Date | Required. When the transition occurred. |
| eventType | EventType | Required. `.wentToSleep` or `.wokeUp` |
| createdAt | Date | Required. When the record was created (for conflict resolution ordering) |
| systemFields | Data? | Archived CKRecord system fields for CloudKit round-tripping |

**EventType enum**: `wentToSleep`, `wokeUp`
(Stored as `String` raw value in CloudKit: `"wentToSleep"`,
`"wokeUp"`)

**Validation rules**:
- `eventType` must alternate: no two consecutive events of the same
  type when sorted by `timestamp`.
- `timestamp` must not be in the future.
- After editing a timestamp, events must be re-sorted and the
  alternation invariant re-validated.

**Derived data** (computed, not stored):
- **Current state**: Determined by the most recent event's
  `eventType`. If `.wentToSleep`, Baz is asleep. If `.wokeUp`,
  Baz is awake.
- **Current state duration**: `Date.now - mostRecentEvent.timestamp`
- **Sleep/wake periods**: Adjacent event pairs define periods.
  Period duration = `nextEvent.timestamp - thisEvent.timestamp`.
- **Daily totals**: Sum of period durations by type within a
  midnight-to-midnight window (device local time zone).

### NotificationRule

A user-configured alert trigger. Multiple rules can be active
simultaneously.

| Field | Type | Constraints |
|-------|------|-------------|
| id | UUID | Primary key, unique, generated on creation |
| monitoredState | MonitoredState | Required. `.awake` or `.asleep` |
| durationThreshold | TimeInterval | Required. Must be > 0. Seconds. |
| isEnabled | Bool | Required. Default: `true` |
| systemFields | Data? | Archived CKRecord system fields |

**MonitoredState enum**: `awake`, `asleep`
(Stored as `String` raw value in CloudKit)

**Validation rules**:
- `durationThreshold` must be a positive value.

### NotificationSettings

App-wide notification preferences. Singleton record.

| Field | Type | Constraints |
|-------|------|-------------|
| id | String | Fixed value `"default"`. Singleton. |
| defaultSnoozeInterval | TimeInterval | Required. Must be > 0. Default: 600 (10 minutes). |
| systemFields | Data? | Archived CKRecord system fields |

**Validation rules**:
- `defaultSnoozeInterval` must be a positive value.

## State Transitions

```text
[No Events] ──(record "Went to Sleep")──► [Asleep]
[No Events] ──(record "Woke Up")────────► [Awake]

[Asleep] ──(record "Woke Up")──────────► [Awake]
[Awake]  ──(record "Went to Sleep")────► [Asleep]
```

Invalid transitions (blocked by alternation invariant):
- `[Asleep] → record "Went to Sleep"` (consecutive same type)
- `[Awake] → record "Woke Up"` (consecutive same type)

## Relationships

```text
SleepWakeEvent ──(ordered by timestamp)──► defines periods
NotificationRule ──(monitors state)──► triggers notifications
NotificationSettings ──(singleton)──► configures snooze interval
```

No foreign key relationships between entities. All entities are
independent top-level records in CloudKit. Relationships are
implicit: notification rules reference a `MonitoredState` value
that corresponds to a derived state from `SleepWakeEvent` data.

## Persistence Layer

Domain models (SleepWakeEvent, NotificationRule,
NotificationSettings) are plain `Sendable` value-type structs.
Persistence uses a separate layer of SwiftData `@Model` record
classes with bidirectional mapping.

| Domain Struct | SwiftData Record Class |
|---------------|------------------------|
| SleepWakeEvent | SleepWakeEventRecord |
| NotificationRule | NotificationRuleRecord |
| NotificationSettings | NotificationSettingsRecord |

Each record class provides:
- `init(from:)` — creates a record from a domain struct
- `toStruct()` — converts back to a domain struct

Each domain struct conforms to `CloudKitRecordable`:
- `init(record:) throws` — creates from a `CKRecord`
- `toCKRecord() -> CKRecord` — converts to a `CKRecord`

Stores (EventStore, etc.) are `@Observable` and hold arrays of
domain structs as their published state. On every mutation (local
save, CloudKit sync, edit, delete), the store re-fetches all
matching records from SwiftData, converts to structs, and
publishes — giving immediate UI updates to any observing view.

## Midnight-Spanning Periods

When a period (pair of events) crosses midnight:
- The period is logically split for display purposes.
- Day 1 shows the period from its start to 23:59:59 of that day.
- Day 2 shows the period from 00:00:00 to the ending event.
- Duration totals for each day count only the portion falling on
  that day.
- The underlying data is unchanged — only the view computation
  splits the period.
