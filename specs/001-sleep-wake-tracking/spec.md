# Feature Specification: Sleep & Wake Tracking

**Feature Branch**: `001-sleep-wake-tracking`
**Created**: 2026-03-21
**Status**: Draft
**Input**: User description: "Build the initial features of the app: the ability to track when Baz went to sleep and woke up. Inputting the sleep and wake times should be extremely easy and simple. there should be a clean way to see a daily timeline showing wake times, sleep times, lengths of each, along with a summary of total sleep and total wake for the day. there should be a way to see this for today and all historical days. the app must support local notifications to alert the user when baz has been awake or asleep for a certain period of time (configurable in app UI). the notification system must support a 'snooze' function, letting the user dismiss the notification and set another one for a period of time in the future (also configurable, but say 10 minutes is the default)"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Record Sleep & Wake Events (Priority: P1)

The user opens the app and immediately sees Baz's current state
(awake or asleep) and how long he has been in that state. A single
prominent action records the transition to the opposite state —
"Went to Sleep" if Baz is currently awake, or "Woke Up" if currently
asleep. The timestamp defaults to now. The user can optionally
adjust the timestamp before confirming if the transition happened
earlier.

**Why this priority**: This is the core data-entry function. Every
other feature (timeline, notifications) depends on recorded events.
Without this, the app has no data.

**Independent Test**: Can be fully tested by recording a sequence of
sleep and wake events and verifying they persist and display the
current state correctly.

**Acceptance Scenarios**:

1. **Given** Baz is currently awake (last recorded event was
   "Woke Up"), **When** the user taps the primary action, **Then**
   a "Went to Sleep" event is recorded with the current timestamp
   and Baz's displayed state changes to asleep.
2. **Given** Baz is currently asleep, **When** the user taps the
   primary action, **Then** a "Woke Up" event is recorded with the
   current timestamp and Baz's displayed state changes to awake.
3. **Given** the user is recording an event, **When** they adjust
   the timestamp to an earlier time before confirming, **Then** the
   event is recorded with the adjusted timestamp.
4. **Given** no events have ever been recorded, **When** the user
   opens the app for the first time, **Then** the app presents both
   options ("Went to Sleep" and "Woke Up") so the user can establish
   the initial state.
5. **Given** an event was recorded on one device, **When** the user
   opens the app on another device, **Then** the event appears and
   the current state reflects it.

---

### User Story 2 - Daily Timeline View (Priority: P2)

The user views a timeline for the current day showing all sleep and
wake periods in chronological order. Each period displays its
duration (e.g., "Asleep: 2h 15m"). At the top or bottom of the
timeline, a summary shows total sleep time and total wake time for
the day.

**Why this priority**: Viewing recorded data is the natural
complement to recording it. The timeline gives the user the primary
insight they need — a clear picture of Baz's sleep patterns for the
day.

**Independent Test**: Can be fully tested by pre-populating events
for a day and verifying the timeline displays correct periods,
durations, and totals.

**Acceptance Scenarios**:

1. **Given** multiple sleep and wake events exist for today,
   **When** the user views the daily timeline, **Then** each sleep
   and wake period is shown in chronological order with its duration.
2. **Given** events exist for today, **When** the user views the
   daily timeline, **Then** a summary shows total sleep time and
   total wake time for the day.
3. **Given** Baz is currently in a state (e.g., asleep since
   2:00 PM), **When** the user views the timeline, **Then** the
   current ongoing period shows an elapsed duration that updates as
   time passes.
4. **Given** no events exist for today, **When** the user views the
   daily timeline, **Then** the timeline is empty with an
   appropriate message.

---

### User Story 3 - Historical Day Browsing (Priority: P3)

The user can navigate away from today's timeline to view any
previous day. The historical day view shows the same timeline
format — periods with durations and daily totals. The user can
browse backward and forward through dates.

**Why this priority**: Historical data is valuable for spotting
trends and recalling past patterns, but it depends on having the
daily timeline view (US2) in place first.

**Independent Test**: Can be fully tested by pre-populating events
across multiple days and verifying navigation shows the correct
timeline for each selected day.

**Acceptance Scenarios**:

1. **Given** the user is viewing today's timeline, **When** they
   navigate to a previous day, **Then** the timeline for that day
   is displayed with its periods, durations, and totals.
2. **Given** the user is viewing a historical day, **When** they
   navigate forward, **Then** the next day's timeline is displayed,
   up to and including today.
3. **Given** the user navigates to a day with no recorded events,
   **When** the timeline loads, **Then** it is empty with an
   appropriate message.
4. **Given** a sleep period started on one day and ended the next,
   **When** the user views either day, **Then** the portion of the
   period falling on that day is shown with its duration on each
   respective day.

---

### User Story 4 - Duration Notifications with Snooze (Priority: P4)

The user configures notification rules in the app's settings. Each
rule specifies a state to monitor (awake or asleep) and a duration
threshold (e.g., "alert me when Baz has been awake for 2 hours").
When the threshold is reached, the app delivers a local
notification. The notification includes a snooze action — tapping
snooze dismisses the alert and schedules a follow-up notification
after a configurable interval (default: 10 minutes). The user can
configure the default snooze interval in settings.

**Why this priority**: Notifications are a key quality-of-life
feature but depend on accurate event recording (US1). They can be
built and tested independently of the timeline views.

**Independent Test**: Can be fully tested by recording an event,
configuring a short notification threshold, waiting for it to fire,
verifying the notification appears, and exercising the snooze
function.

**Acceptance Scenarios**:

1. **Given** the user has configured a rule "alert when awake for
   2 hours," **When** Baz has been awake for 2 hours (based on
   recorded events), **Then** a local notification is delivered with
   a message indicating the duration.
2. **Given** a notification has fired, **When** the user taps the
   snooze action, **Then** the notification is dismissed and a
   follow-up notification is scheduled for the configured snooze
   interval later (default: 10 minutes).
3. **Given** the user has set the default snooze interval to
   15 minutes, **When** they snooze a notification, **Then** the
   follow-up fires 15 minutes later.
4. **Given** the user records a state change (e.g., Baz wakes up)
   before a pending "asleep duration" notification fires, **When**
   the state changes, **Then** the pending notification for the
   previous state is cancelled.
5. **Given** the user has configured multiple notification rules,
   **When** each threshold is reached independently, **Then** each
   rule fires its own notification.
6. **Given** the app is not in the foreground, **When** a
   notification threshold is reached, **Then** the notification
   still delivers (within system scheduling constraints).

---

### Edge Cases

- What happens if the user accidentally double-taps? The system
  MUST prevent recording two consecutive events of the same type.
  An undo or edit mechanism MUST allow correcting accidental
  entries.
- What happens if a sleep period spans midnight? The timeline for
  each day MUST show the portion of the period that falls on that
  day, with accurate per-day duration totals.
- What happens if an event's timestamp is edited to be out of
  chronological order with adjacent events? The system MUST re-sort
  events chronologically and recalculate all derived periods and
  durations.
- What happens if a snoozed notification's follow-up fires but
  Baz's state has since changed? The follow-up MUST be cancelled
  if the monitored state is no longer active.
- What happens if the device restarts or the app is terminated?
  Pending scheduled notifications MUST survive app termination and
  device restart (within OS capabilities).
- What happens if sync delivers a conflicting event from another
  device? The system MUST resolve conflicts and present a
  consistent event sequence.

## Clarifications

### Session 2026-03-21

- Q: Canonical label for the sleep transition event? → A: "Went to Sleep" (not "Fell Asleep")

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Users MUST be able to record a sleep event ("Baz went
  to sleep") with a timestamp.
- **FR-002**: Users MUST be able to record a wake event ("Baz woke
  up") with a timestamp.
- **FR-003**: The default timestamp for a new event MUST be the
  current time, with the option to adjust it to an earlier time.
- **FR-004**: The app MUST display Baz's current state (awake or
  asleep) and elapsed time in that state.
- **FR-005**: The app MUST prevent recording two consecutive events
  of the same type.
- **FR-006**: Users MUST be able to edit the timestamp of a
  previously recorded event.
- **FR-007**: Users MUST be able to delete a previously recorded
  event.
- **FR-008**: The app MUST display a daily timeline showing all
  sleep and wake periods for a given day in chronological order.
- **FR-009**: Each period on the timeline MUST display its duration.
- **FR-010**: The daily timeline MUST display total sleep time and
  total wake time for the day.
- **FR-011**: An ongoing period (Baz is currently in a state) MUST
  display a live-updating elapsed duration.
- **FR-012**: Users MUST be able to navigate to any historical day
  to view its timeline.
- **FR-013**: Users MUST be able to configure notification rules
  specifying a state (awake or asleep) and a duration threshold.
- **FR-014**: The system MUST deliver a local notification when Baz
  has been in the configured state for the configured duration.
- **FR-015**: Notifications MUST include a snooze action that
  schedules a follow-up notification after a configurable interval.
- **FR-016**: The default snooze interval MUST be 10 minutes,
  configurable by the user in settings.
- **FR-017**: Pending notifications for a state MUST be cancelled
  when Baz transitions out of that state.
- **FR-018**: All recorded events MUST sync across devices.
- **FR-019**: Notification rules and settings MUST sync across
  devices.

### Key Entities

- **Sleep/Wake Event**: A recorded moment when Baz transitioned
  between sleeping and waking. Key attributes: timestamp, event
  type (went to sleep or woke up). Events are ordered chronologically
  and form alternating pairs that define sleep and wake periods.
- **Notification Rule**: A user-configured alert trigger. Key
  attributes: monitored state (awake or asleep), duration threshold,
  enabled/disabled status. Multiple rules can be active
  simultaneously.
- **Notification Settings**: App-wide notification preferences. Key
  attributes: default snooze interval.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can record a sleep or wake event in 2 taps or
  fewer from the app's main screen.
- **SC-002**: The daily timeline accurately reflects all recorded
  events with correct durations within 1 second of the computed
  values.
- **SC-003**: Navigation between historical days is instant (no
  perceptible loading delay).
- **SC-004**: Notifications fire within 1 minute of the configured
  duration threshold being reached.
- **SC-005**: Snoozed notifications re-fire within 1 minute of the
  configured snooze interval.
- **SC-006**: Events recorded on one device appear on all other
  devices within the sync provider's normal propagation time.
- **SC-007**: All recorded data survives app termination, device
  restart, and app updates without loss.

## Assumptions

- Baz is either awake or asleep at any given time. There is no
  concept of multiple concurrent sleep states.
- The first-ever use of the app requires the user to establish
  Baz's initial state manually (there is no assumed default).
- Edit and delete of past events (FR-006, FR-007) are included as
  essential for data correction, even though not explicitly
  requested.
- "Day" for timeline purposes is defined as midnight-to-midnight in
  the device's local time zone.
- Notification delivery timing is subject to OS scheduling
  constraints (the app cannot guarantee exact-second precision).
