# Tasks: Sleep & Wake Tracking

**Input**: Design documents from `/specs/001-sleep-wake-tracking/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/cloudkit-records.md

**Tests**: Included — constitution Principle I mandates unit tests for all significant functions, modules, and interfaces.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3, US4)
- Include exact file paths in descriptions

## Path Conventions

- **App source**: `Bazzz/Bazzz/` (Xcode app target)
- **Test source**: `Bazzz/BazzzTests/` (Xcode test target)
- **Project file**: `Bazzz/Bazzz.xcodeproj`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Create Xcode project and configure platform capabilities

- [x] T001 Create Xcode project with SwiftUI app template targeting iOS 26, Swift 6 strict concurrency enabled, in Bazzz/Bazzz.xcodeproj
- [x] T002 Configure CloudKit (container iCloud.com.bazzz.app), Push Notifications, and Background Modes (Remote notifications) capabilities in Bazzz/Bazzz.xcodeproj
- [x] T003 [P] Create AppLogger with subsystem "com.bazzz.app" and per-category loggers (cloudkit, notifications, timeline, sync, events) in Bazzz/Bazzz/Logging/AppLogger.swift

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core models, CloudKit infrastructure, and service layer that ALL user stories depend on

**CRITICAL**: No user story work can begin until this phase is complete

- [x] T004 [P] Create EventType enum with wentToSleep and wokeUp cases (String raw value) in Bazzz/Bazzz/Models/EventType.swift
- [x] T005 [P] Create CloudKitRecordable protocol with init(record:) throws and toCKRecord() -> CKRecord in Bazzz/Bazzz/CloudKit/CloudKitRecordable.swift
- [x] T006 [P] Create CKRecord system fields archiving/unarchiving extension (NSKeyedArchiver round-trip) in Bazzz/Bazzz/CloudKit/CKRecord+SystemFields.swift
- [x] T007 Create SleepWakeEvent as plain Sendable struct with CloudKitRecordable conformance (fields: id, timestamp, eventType, createdAt) and SleepWakeEventRecord SwiftData @Model with bidirectional mapping (including systemFields for CloudKit round-tripping) in Bazzz/Bazzz/Models/SleepWakeEvent.swift and Bazzz/Bazzz/Models/Records/SleepWakeEventRecord.swift (depends on T004, T005, T006)
- [x] T008 [P] Create CloudKitServiceProtocol defining save, fetch, delete, and conflict resolution methods in Bazzz/Bazzz/Services/Protocols/CloudKitServiceProtocol.swift
- [x] T009 [P] Create EventStoreProtocol defining add, edit, delete, fetchAll, fetchForDay, and currentState methods in Bazzz/Bazzz/Services/Protocols/EventStoreProtocol.swift
- [x] T010 Create CloudKitService implementing CloudKitServiceProtocol with CKDatabase save/fetch/delete, .ifServerRecordUnchanged conflict handling, and performance logging in Bazzz/Bazzz/Services/CloudKitService.swift (depends on T005, T006, T008)
- [x] T011 Create EventStore (@Observable) implementing EventStoreProtocol with SwiftData persistence via SleepWakeEventRecord, CloudKitService sync, and alternation invariant validation (FR-005). On every mutation re-fetch from SwiftData, convert to Sendable structs, and publish for immediate UI updates. In Bazzz/Bazzz/Services/EventStore.swift (depends on T007, T009, T010)
- [x] T012 Create CloudKitSubscriptionManager to register CKQuerySubscriptions for SleepWakeEvent, handle silent push, and trigger EventStore re-fetch in Bazzz/Bazzz/CloudKit/CloudKitSubscriptionManager.swift (depends on T010, T011)
- [x] T013 [P] Create MockCloudKitService conforming to CloudKitServiceProtocol in Bazzz/BazzzTests/Mocks/MockCloudKitService.swift (depends on T008)
- [x] T014 [P] Create MockEventStore conforming to EventStoreProtocol in Bazzz/BazzzTests/Mocks/MockEventStore.swift (depends on T009)
- [x] T015 Configure SwiftData ModelContainer, CloudKit container, and subscription manager initialization in Bazzz/Bazzz/BazzzApp.swift (depends on T007, T011, T012)
- [x] T016 [P] Write unit tests for SleepWakeEvent struct: init, CloudKitRecordable round-trip, and SleepWakeEventRecord bidirectional mapping in Bazzz/BazzzTests/Models/SleepWakeEventTests.swift (depends on T007)
- [x] T017 [P] Write unit tests for EventStore: add, fetch, alternation validation, edit, delete using MockCloudKitService in Bazzz/BazzzTests/Services/EventStoreTests.swift (depends on T011, T013)

**Checkpoint**: Foundation ready — SwiftData + CloudKit persistence and sync operational. User story implementation can now begin.

---

## Phase 3: User Story 1 — Record Sleep & Wake Events (Priority: P1) MVP

**Goal**: User can record sleep/wake state transitions with a single tap, see current state and elapsed duration, adjust timestamps, and edit/delete past events. Events sync across devices.

**Independent Test**: Record a sequence of sleep and wake events, verify they persist, display the current state correctly, and sync to another device.

### Tests for User Story 1

- [x] T018 [P] [US1] Write unit tests for SleepTrackingViewModel: current state derivation, event recording, timestamp adjustment, edit, delete, first-launch state in Bazzz/BazzzTests/ViewModels/SleepTrackingViewModelTests.swift

### Implementation for User Story 1

- [x] T019 [US1] Implement SleepTrackingViewModel (@Observable) with current state, elapsed duration timer, recordEvent, editEvent, deleteEvent, and first-launch dual-option state in Bazzz/Bazzz/ViewModels/SleepTrackingViewModel.swift (depends on T009)
- [x] T020 [US1] Implement SleepTrackingView with state transition action ("Went to Sleep"/"Woke Up"), current state display, live elapsed timer, and optional timestamp adjustment in Bazzz/Bazzz/Views/SleepTrackingView.swift (depends on T019)
- [x] T021 [US1] Add first-launch view showing both "Went to Sleep" and "Woke Up" options when no events exist in Bazzz/Bazzz/Views/SleepTrackingView.swift (depends on T020)
- [x] T022 [US1] Add event edit (timestamp modification) and delete (with confirmation) interactions to SleepTrackingView in Bazzz/Bazzz/Views/SleepTrackingView.swift (depends on T020)
- [x] T023 [US1] Add logging for event recording, editing, deleting, and sync status using AppLogger.events category in Bazzz/Bazzz/ViewModels/SleepTrackingViewModel.swift (depends on T019)

**Checkpoint**: User Story 1 fully functional — can record, edit, delete events with sync. App is usable as MVP.

---

## Phase 4: User Story 2 — Daily Timeline View (Priority: P2)

**Goal**: User sees today's sleep/wake periods in chronological order, each with its duration, plus total sleep and total wake time for the day. Ongoing periods show live-updating duration.

**Independent Test**: Pre-populate events for a day and verify the timeline displays correct periods, durations, and totals.

### Tests for User Story 2

- [x] T024 [P] [US2] Write unit tests for TimeCalculationService: period derivation, duration calculation, daily totals, ongoing period handling, empty day in Bazzz/BazzzTests/Services/TimeCalculationServiceTests.swift
- [x] T025 [P] [US2] Write unit tests for TimelineViewModel: period list, totals, live-updating duration, empty state in Bazzz/BazzzTests/ViewModels/TimelineViewModelTests.swift

### Implementation for User Story 2

- [x] T026 [US2] Implement TimeCalculationService with computePeriodsForDay (event pairs → periods with durations), dailyTotals (total sleep/wake), and ongoingPeriodDuration in Bazzz/Bazzz/Services/TimeCalculationService.swift (depends on T009)
- [x] T027 [US2] Implement TimelineViewModel (@Observable) with periods list, daily totals, live-updating timer for ongoing period, and empty state in Bazzz/Bazzz/ViewModels/TimelineViewModel.swift (depends on T026)
- [x] T028 [US2] Implement TimelineView showing chronological period list with durations ("Asleep: 2h 15m"), daily summary header with total sleep and wake time, and empty state message in Bazzz/Bazzz/Views/TimelineView.swift (depends on T027)
- [x] T029 [US2] Add performance logging for timeline computation duration using AppLogger.timeline category in Bazzz/Bazzz/Services/TimeCalculationService.swift (depends on T026)

**Checkpoint**: User Story 2 fully functional — today's timeline displays with accurate periods, durations, and totals.

---

## Phase 5: User Story 3 — Historical Day Browsing (Priority: P3)

**Goal**: User can navigate to any previous day to see its timeline. Periods spanning midnight display correctly on each day.

**Independent Test**: Pre-populate events across multiple days and verify navigation shows the correct timeline for each selected day, including midnight-spanning periods.

### Tests for User Story 3

- [x] T030 [P] [US3] Write unit tests for midnight-spanning period splitting in TimeCalculationService in Bazzz/BazzzTests/Services/TimeCalculationServiceTests.swift
- [x] T031 [P] [US3] Write unit tests for date navigation (forward, backward, jump to date, boundary handling) in TimelineViewModel in Bazzz/BazzzTests/ViewModels/TimelineViewModelTests.swift

### Implementation for User Story 3

- [x] T032 [US3] Add midnight-spanning period splitting to TimeCalculationService: split periods that cross midnight into per-day portions with correct durations in Bazzz/Bazzz/Services/TimeCalculationService.swift (depends on T026)
- [x] T033 [US3] Extend TimelineViewModel with selectedDate property, navigateForward, navigateBackward, and jumpToDate methods (clamped to today as max) in Bazzz/Bazzz/ViewModels/TimelineViewModel.swift (depends on T027)
- [x] T034 [US3] Implement DayNavigationView with date display, forward/back buttons, and date picker for jumping to a specific day in Bazzz/Bazzz/Views/DayNavigationView.swift (depends on T033)
- [x] T035 [US3] Integrate DayNavigationView as header in TimelineView and connect to TimelineViewModel date navigation in Bazzz/Bazzz/Views/TimelineView.swift (depends on T028, T034)

**Checkpoint**: User Stories 1, 2, and 3 all functional — full event recording, today's timeline, and historical browsing with midnight-spanning support.

---

## Phase 6: User Story 4 — Duration Notifications with Snooze (Priority: P4)

**Goal**: User configures notification rules (state + duration threshold). System delivers local notifications when thresholds are reached. Snooze action reschedules notification. State changes cancel pending notifications.

**Independent Test**: Record an event, configure a short notification threshold, wait for it to fire, verify the notification appears, exercise snooze, verify state change cancels pending notifications.

### Tests for User Story 4

- [x] T036 [P] [US4] Write unit tests for NotificationRule model and CloudKitRecordable conformance in Bazzz/BazzzTests/Models/NotificationRuleTests.swift
- [x] T037 [P] [US4] Write unit tests for NotificationService: schedule, cancel on state change, snooze rescheduling, identifier management using mock UNUserNotificationCenter in Bazzz/BazzzTests/Services/NotificationServiceTests.swift
- [x] T038 [P] [US4] Write unit tests for NotificationSettingsViewModel: rule CRUD, snooze interval update, enabled/disabled toggle in Bazzz/BazzzTests/ViewModels/NotificationSettingsViewModelTests.swift

### Implementation for User Story 4

- [x] T039 [P] [US4] Create NotificationRule as plain Sendable struct with CloudKitRecordable conformance (fields: id, monitoredState, durationThreshold, isEnabled) and NotificationRuleRecord SwiftData @Model with bidirectional mapping (including systemFields) in Bazzz/Bazzz/Models/NotificationRule.swift and Bazzz/Bazzz/Models/Records/NotificationRuleRecord.swift (depends on T005, T006)
- [x] T040 [P] [US4] Create NotificationSettings as plain Sendable struct with CloudKitRecordable conformance (fields: id fixed "default", defaultSnoozeInterval) and NotificationSettingsRecord SwiftData @Model with bidirectional mapping (including systemFields) in Bazzz/Bazzz/Models/NotificationSettings.swift and Bazzz/Bazzz/Models/Records/NotificationSettingsRecord.swift (depends on T005, T006)
- [x] T041 [P] [US4] Create NotificationServiceProtocol defining rescheduleForStateChange, cancelAll, and requestPermission methods in Bazzz/Bazzz/Services/Protocols/NotificationServiceProtocol.swift
- [x] T042 [P] [US4] Create MockNotificationService conforming to NotificationServiceProtocol in Bazzz/BazzzTests/Mocks/MockNotificationService.swift (depends on T041)
- [x] T043 [US4] Implement NotificationService with UNTimeIntervalNotificationTrigger scheduling, structured identifiers ("state-{state}-rule-{ruleId}"), cancellation via getPendingNotificationRequests + filter, and permission request in Bazzz/Bazzz/Services/NotificationService.swift (depends on T039, T040, T041)
- [x] T044 [US4] Implement NotificationDelegate (@MainActor, UNUserNotificationCenterDelegate) handling snooze action: schedule follow-up notification with configurable snooze interval in Bazzz/Bazzz/Notifications/NotificationDelegate.swift (depends on T040, T043)
- [x] T045 [US4] Register UNNotificationCategory with snooze UNNotificationAction (background, no .foreground) in Bazzz/Bazzz/Notifications/NotificationDelegate.swift (depends on T044)
- [x] T046 [US4] Implement NotificationSettingsViewModel (@Observable) with rule CRUD, snooze interval configuration, enabled/disabled toggle, and CloudKit sync (save/fetch/delete NotificationRule and NotificationSettings via CloudKitService, re-fetch from SwiftData on mutation for immediate UI updates) in Bazzz/Bazzz/ViewModels/NotificationSettingsViewModel.swift (depends on T039, T040, T043)
- [x] T047 [US4] Implement NotificationSettingsView with rule list, add rule form (state picker + duration picker), enable/disable toggle, snooze interval setting, and delete in Bazzz/Bazzz/Views/NotificationSettingsView.swift (depends on T046)
- [x] T048 [US4] Add CKQuerySubscriptions for NotificationRule and NotificationSettings record types to CloudKitSubscriptionManager in Bazzz/Bazzz/CloudKit/CloudKitSubscriptionManager.swift (depends on T012, T039, T040)
- [x] T049 [US4] Update SwiftData ModelContainer to include NotificationRuleRecord and NotificationSettingsRecord, register NotificationDelegate, request notification permission, and wire notification settings sync in Bazzz/Bazzz/BazzzApp.swift (depends on T039, T040, T044, T048)
- [x] T050 [US4] Hook NotificationService.rescheduleForStateChange into EventStore so notifications are rescheduled whenever a new event is recorded or synced in Bazzz/Bazzz/Services/EventStore.swift (depends on T011, T043)
- [x] T051 [US4] Add logging for notification scheduling, cancellation, snooze, and permission status using AppLogger.notifications category in Bazzz/Bazzz/Services/NotificationService.swift (depends on T043)

**Checkpoint**: All 4 user stories fully functional — event recording, timeline, history, and notifications with snooze.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Improvements that affect multiple user stories

- [x] T052 Edge case hardening: sync conflict resolution in CloudKitService (compare timestamps, re-save on server record) in Bazzz/Bazzz/Services/CloudKitService.swift
- [x] T053 [P] Edge case hardening: re-sort events and re-validate alternation after timestamp edit in Bazzz/Bazzz/Services/EventStore.swift
- [x] T054 [P] Add foreground re-fetch on sceneDidBecomeActive as sync fallback in Bazzz/Bazzz/BazzzApp.swift
- [x] T055 Run quickstart.md validation: full end-to-end walkthrough on device in specs/001-sleep-wake-tracking/quickstart.md

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion — BLOCKS all user stories
- **User Stories (Phase 3-6)**: All depend on Foundational phase completion
  - US1 (Phase 3): No dependency on other user stories
  - US2 (Phase 4): No dependency on other user stories (can run parallel to US1)
  - US3 (Phase 5): Depends on US2 (extends TimelineViewModel and TimeCalculationService)
  - US4 (Phase 6): No dependency on US2/US3 (can run parallel to them, only needs Foundational)
- **Polish (Phase 7)**: Depends on all user stories being complete

### User Story Dependencies

- **User Story 1 (P1)**: Can start after Phase 2 — no dependencies on other stories
- **User Story 2 (P2)**: Can start after Phase 2 — no dependencies on other stories, can run parallel to US1
- **User Story 3 (P3)**: Depends on US2 completion (extends TimelineViewModel and TimeCalculationService)
- **User Story 4 (P4)**: Can start after Phase 2 — no dependencies on US2/US3, only needs EventStore from Phase 2

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models before services
- Services before ViewModels
- ViewModels before Views
- Core implementation before integration
- Story complete before moving to next priority

### Parallel Opportunities

- Phase 1: T003 can run parallel to T001/T002
- Phase 2: T004, T005, T006 all parallel; T008, T009 all parallel; T013, T014 parallel; T016, T017 parallel
- Phase 3-6: US1, US2, US4 can all start in parallel after Phase 2; US3 waits for US2
- Within each story: Test tasks marked [P] can run in parallel; model tasks marked [P] can run in parallel

---

## Parallel Example: Phase 2 Foundational

```text
# Parallel batch 1 (no dependencies):
T004: EventType enum
T005: CloudKitRecordable protocol
T006: CKRecord+SystemFields extension
T008: CloudKitServiceProtocol
T009: EventStoreProtocol

# Parallel batch 2 (depends on batch 1):
T007: SleepWakeEvent model
T010: CloudKitService

# Sequential (depends on batch 2):
T011: EventStore (depends on T007, T009, T010)
T012: CloudKitSubscriptionManager (depends on T010, T011)

# Parallel batch 3 (depends on protocols from batch 1):
T013: MockCloudKitService
T014: MockEventStore

# Final:
T015: BazzzApp configuration (depends on T007, T011, T012)
T016: SleepWakeEvent tests (depends on T007)
T017: EventStore tests (depends on T011, T013)
```

---

## Parallel Example: User Stories After Phase 2

```text
# Can run in parallel after Phase 2:
Developer A: US1 (T018-T023) — event recording
Developer B: US2 (T024-T029) — daily timeline
Developer C: US4 (T036-T051) — notifications

# Must wait for US2:
US3 (T030-T035) — historical browsing (extends timeline)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL — blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Record events, verify state display, test sync
5. App is usable as MVP

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → MVP!
3. Add User Story 2 → Test independently → Timeline visible
4. Add User Story 3 → Test independently → Historical browsing
5. Add User Story 4 → Test independently → Notifications active
6. Polish phase → Edge cases hardened, quickstart validated

---

## Notes

- [P] tasks = different files, no dependencies on incomplete tasks
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Tests MUST be written and FAIL before implementation
- Commit after each task or logical group
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
