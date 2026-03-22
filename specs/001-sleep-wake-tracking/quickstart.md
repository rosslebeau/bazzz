# Quickstart: Sleep & Wake Tracking

**Feature Branch**: `001-sleep-wake-tracking`
**Date**: 2026-03-21

## Prerequisites

- Xcode 26 or later
- Apple Developer account (free or paid — required for CloudKit)
- iOS 26+ simulator or physical device
- iCloud signed in on the device/simulator

## Setup

### 1. Open the project

```bash
open Bazzz.xcodeproj
```

### 2. Configure signing

1. Select the `Bazzz` target in Xcode.
2. Under **Signing & Capabilities**, select your development team.
3. Ensure the bundle identifier is set
   (e.g., `com.bazzz.app`).

### 3. Enable capabilities

Verify these capabilities are present (should already be configured
in the project):

- **CloudKit** — with container `iCloud.com.bazzz.app`
- **Push Notifications** — required for CloudKit subscriptions
  (silent push)
- **Background Modes** — "Remote notifications" checked

### 4. CloudKit Dashboard setup (first time only)

1. Go to https://icloud.developer.apple.com
2. Select the `iCloud.com.bazzz.app` container.
3. The record types (`SleepWakeEvent`, `NotificationRule`,
   `NotificationSettings`) are created automatically on first save.
4. After first save, add indexes in the Dashboard:
   - `SleepWakeEvent.timestamp`: Sortable, Queryable
   - `SleepWakeEvent.eventType`: Queryable
5. Deploy the schema to Production when ready.

## Run

1. Build and run on a simulator or device (Cmd+R).
2. Grant notification permission when prompted.
3. On first launch, record an initial event ("Went to Sleep" or
   "Woke Up") to establish Baz's current state.

## Verify

### Basic event recording
1. Tap the primary action to record a state transition.
2. Verify the displayed state updates immediately.
3. Verify the event appears in the daily timeline.

### Cross-device sync
1. Run the app on a second device/simulator signed into the same
   or different iCloud account.
2. Record an event on device A.
3. Verify it appears on device B (may take a few seconds; bring
   app to foreground to trigger fetch).

### Notifications
1. Go to Settings, create a notification rule
   (e.g., "awake for 1 minute" for testing).
2. Record a "Woke Up" event.
3. Wait for the notification to fire.
4. Tap "Snooze" and verify the follow-up fires after the snooze
   interval.

### CloudKit Dashboard
1. Open the CloudKit Dashboard.
2. Navigate to Public Database > `SleepWakeEvent`.
3. Verify the records match what you recorded in the app.
