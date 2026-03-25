# Tasks: Subtle Sync Indicator

**Input**: Design documents from `/specs/003-subtle-sync-indicator/`
**Prerequisites**: plan.md (required), spec.md (required), research.md, data-model.md, contracts/sync-monitor-contract.md

**Tests**: Included — constitution principle I requires unit tests for all significant modules.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

---

## Phase 1: Foundational (Blocking Prerequisites)

**Purpose**: SyncMonitor infrastructure that ALL user stories depend on

**CRITICAL**: No user story work can begin until this phase is complete

- [x] T001 Define SyncPhase enum, SyncResult enum, and SyncMonitorProtocol with phase, lastResult, hasCompletedInitialFetch properties and trackSync method in Bazzz/Bazzz/Services/Protocols/SyncMonitorProtocol.swift
- [x] T002 [P] Implement SyncMonitor @Observable @MainActor class conforming to SyncMonitorProtocol with trackSync(), in-flight operation counter, and os.Logger lifecycle logging (sync start, complete, fail with durations) in Bazzz/Bazzz/Services/SyncMonitor.swift
- [x] T003 [P] Create MockSyncMonitor conforming to SyncMonitorProtocol with settable properties and trackSync that executes the closure directly in Bazzz/BazzzTests/Mocks/MockSyncMonitor.swift
- [x] T004 Write SyncMonitor unit tests covering idle-to-syncing-to-succeeded, idle-to-syncing-to-failed, concurrent tracking (multiple in-flight operations keep phase as syncing), and hasCompletedInitialFetch set on first completion in Bazzz/BazzzTests/Services/SyncMonitorTests.swift

**Checkpoint**: SyncMonitor fully tested and ready for integration — user story implementation can begin

---

## Phase 2: User Story 1 - Sync indicator visible during app launch sync (Priority: P1) MVP

**Goal**: When the app launches and fetches data from CloudKit, a subtle sync indicator is visible on all tabs until the fetch completes.

**Independent Test**: Launch app with cached data, verify indicator appears during initial fetch and disappears on completion. Verify indicator is visible regardless of which tab is selected.

### Implementation for User Story 1

- [x] T005 [P] [US1] Create SyncIndicatorState @Observable @MainActor class that observes SyncMonitor and manages derived display state (isVisible, displayMode: syncing/failed/hidden) with ~1s minimum display duration logic in Bazzz/Bazzz/Services/SyncIndicatorState.swift
- [x] T006 [P] [US1] Create SyncIndicatorView as a thin SwiftUI view that reads SyncIndicatorState.isVisible and displayMode to render the indicator with smooth appear/disappear animations in Bazzz/Bazzz/Views/SyncIndicatorView.swift
- [x] T007 [US1] Instantiate SyncMonitor and SyncIndicatorState as @State in BazzzApp, wrap initial fetch calls (eventStore.fetchAll and notificationSettingsVM.fetchFromCloudKit in .task block) in syncMonitor.trackSync {}, and add SyncIndicatorView as overlay on TabView in Bazzz/Bazzz/BazzzApp.swift
- [x] T008 [US1] Write SyncIndicatorState unit tests: indicator stays visible for ~1s minimum when sync completes instantly, indicator hides after minimum duration elapses, indicator stays visible for full sync duration when sync exceeds minimum in Bazzz/BazzzTests/Services/SyncIndicatorStateTests.swift

**Checkpoint**: Sync indicator appears on app launch during initial CloudKit fetch and disappears on completion — visible on all tabs, timing logic tested

---

## Phase 3: User Story 2 - Sync indicator on return from background (Priority: P2)

**Goal**: When the app returns to the foreground or receives a push notification, the sync indicator appears during the re-sync while existing content remains visible and interactive.

**Independent Test**: Background the app, return to it, verify the sync indicator appears during re-sync and disappears on completion. Verify overlapping syncs (foreground + push) keep indicator visible until all complete.

### Implementation for User Story 2

- [x] T009 [US2] Wrap foreground activation sync handler (onReceive for UIScene.didActivateNotification) in syncMonitor.trackSync {} in Bazzz/Bazzz/BazzzApp.swift
- [x] T010 [P] [US2] Accept SyncMonitor in CloudKitSubscriptionManager initializer, store as property, and wrap push notification sync (fetchAll call) in syncMonitor.trackSync {} in Bazzz/Bazzz/CloudKit/CloudKitSubscriptionManager.swift

**Checkpoint**: Sync indicator appears on foreground return and push notification syncs — all 3 sync triggers covered

---

## Phase 4: User Story 3 - Sync failure is communicated (Priority: P3)

**Goal**: When a sync fails, the indicator transitions to a brief failure state (~2-3s) before auto-dismissing, communicating that data may not be the latest without alarming the user.

**Independent Test**: Simulate sync failure (e.g., airplane mode), verify indicator transitions to failure appearance and auto-dismisses after ~2-3s. Verify subsequent successful sync clears the failure state.

### Implementation for User Story 3

- [x] T011 [P] [US3] Extend SyncIndicatorState to handle failure display mode when SyncMonitor.lastResult is .failed, with ~2-3s auto-dismiss timer, in Bazzz/Bazzz/Services/SyncIndicatorState.swift
- [x] T012 [P] [US3] Update SyncIndicatorView to render distinct failure appearance when SyncIndicatorState.displayMode is .failed in Bazzz/Bazzz/Views/SyncIndicatorView.swift
- [x] T013 [P] [US3] Add SyncMonitor unit tests for failure result tracking (operation throws → lastResult is .failed) and recovery (subsequent successful sync → lastResult becomes .succeeded) in Bazzz/BazzzTests/Services/SyncMonitorTests.swift
- [x] T014 [US3] Add SyncIndicatorState unit tests for failure auto-dismiss: failure mode activates on .failed result, auto-dismisses after ~2-3s, clears when next sync succeeds in Bazzz/BazzzTests/Services/SyncIndicatorStateTests.swift

**Checkpoint**: All user stories complete — sync indicator covers all sync triggers with success and failure states

---

## Phase 5: Polish & Cross-Cutting Concerns

**Purpose**: Build integration and final validation

- [x] T015 Regenerate xcodeproj to include all new source and test files using flowdeck
- [x] T016 Run full test suite and resolve any compiler warnings

---

## Dependencies & Execution Order

### Phase Dependencies

- **Foundational (Phase 1)**: No dependencies — can start immediately. BLOCKS all user stories.
- **US1 (Phase 2)**: Depends on Foundational completion
- **US2 (Phase 3)**: Depends on US1 completion (T009 modifies BazzzApp.swift after T007)
- **US3 (Phase 4)**: Depends on US1 completion (T011 modifies SyncIndicatorState.swift after T005)
- **Polish (Phase 5)**: Depends on all user stories being complete

### Within-Phase Dependencies

**Phase 1 (Foundational)**:
- T001 must complete first (protocol defines types used by T002, T003)
- T002 and T003 can run in parallel after T001 (different files)
- T004 depends on T002 (needs SyncMonitor to test)

**Phase 2 (US1)**:
- T005 and T006 can run in parallel (different files: SyncIndicatorState.swift, SyncIndicatorView.swift)
- T007 depends on T005 and T006 (BazzzApp references both)
- T008 depends on T005 (tests SyncIndicatorState)

**Phase 3 (US2)**:
- T009 and T010 can run in parallel (different files)

**Phase 4 (US3)**:
- T011, T012, T013 can run in parallel (different files: SyncIndicatorState.swift, SyncIndicatorView.swift, SyncMonitorTests.swift)
- T014 depends on T011 (tests SyncIndicatorState failure behavior)

### Parallel Opportunities

```text
After T001:
  T002 ─┐
        ├── parallel (different files)
  T003 ─┘

After T004 (foundational done):
  T005 ─┐
        ├── parallel (different files)
  T006 ─┘
  Then T007 → T008 (sequential, T008 tests T005's output)

After T007 (US1 done):
  T009 ─┐
        ├── parallel (different files)
  T010 ─┘

  T011 ─┐
  T012 ─┤ parallel (different files)
  T013 ─┘
  Then T014 (tests T011's output)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Foundational (T001-T004)
2. Complete Phase 2: User Story 1 (T005-T008)
3. **STOP and VALIDATE**: Sync indicator visible on app launch, timing logic tested
4. Demo if ready

### Incremental Delivery

1. Foundational (T001-T004) → SyncMonitor tested and ready
2. US1 (T005-T008) → Indicator on app launch with tested timing (MVP!)
3. US2 (T009-T010) → Indicator on foreground + push syncs
4. US3 (T011-T014) → Failure state communication with tested auto-dismiss
5. Polish (T015-T016) → Build verified, warnings resolved

---

## Notes

- [P] tasks = different files, no dependencies within phase
- [Story] label maps task to specific user story for traceability
- Commit after each task or logical group
- SyncMonitor logging (os.Logger) is included in T002 per constitution principle III — not deferred to polish
- Visual design of indicator deferred to design owner per constitution Design Ownership section
- SyncIndicatorState extracts timing logic (min display duration, failure auto-dismiss) from the view into a testable @Observable class
- SyncIndicatorView is a thin renderer: reads SyncIndicatorState.isVisible and displayMode, applies animations only
- SyncMonitor.hasCompletedInitialFetch property is built into foundational phase for 002-initial-load-state compatibility
