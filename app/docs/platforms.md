# Reminders and platform verification

Yusriva schedules preparation, start, end, review, and work-day follow-ups. Review takes the place of an end alert when both are due at the same time and the session is still unlogged. Quiet hours suppress alerts during the selected interval, including across midnight. Follow-ups skip rest days. Moving, recording, pausing, finishing, deleting, restoring, or changing notification preferences reconciles the pending schedule.

| Platform | Scheduling and actions |
| --- | --- |
| Android | Android schedules alerts outside the Flutter UI. A manifest receiver restores pending alarms after reboot or app replacement. Android 13 and later require notification permission. Enable precise timing in Settings to request exact alarms. Timing otherwise depends on Android’s inexact alarm and idle rules. The 0% action writes to SQLite from a background Flutter isolate. |
| Windows | Windows schedules toasts. Opening a review toast goes to the session. Windows runs the 0% action through foreground activation. A portable build can remove pending toasts. Package identity is required to remove toasts from notification history, and standard Windows notification settings govern delivery. |
| iOS | iOS schedules local alerts and handles the actions. The 0% action uses the app’s background notification engine. The app caps pending notifications below iOS’s 64-alert limit. Notification access must be allowed in iOS settings. |
| macOS | macOS schedules notifications through UserNotifications. Both actions use foreground activation so the plugin can deliver responses on the main isolate. |
| Linux | The desktop notification service has no common API for future alerts. Yusriva schedules in-process timers, so delivery requires Yusriva to be running. Action availability depends on the notification server. |

A rolling queue prioritizes the next alerts across all projects. It refills when the app opens, resumes, or refreshes while running. A very long period without opening Yusriva can exhaust the queued alerts. The app checks the time zone when scheduling and rebuilds the queue on resume after travel. While the app remains closed, alert timing follows the operating system and the time zone in effect when queued. Android force-stop, operating-system Focus or Do Not Disturb, vendor battery controls, and denied permissions may delay or prevent delivery.

Windows applications intended for managed deployment can use an MSIX with a trusted signing identity. The package identity enables removal from Windows notification history. [Microsoft MSIX packaging](https://learn.microsoft.com/en-us/windows/msix/package/create-app-package-with-makeappx-tool) · [Flutter notification platform limitations](https://pub.dev/packages/flutter_local_notifications)

## Local Windows packages

After a Windows x64 release build, run `pwsh -File tool/package_windows.ps1` from `app/` to create the portable ZIP and a Windows 11 test MSIX under `build/distribution`. The portable ZIP opens directly after extraction. For the test MSIX, run the following from an elevated PowerShell on Windows 11. [Microsoft documentation on unsigned MSIX installation](https://learn.microsoft.com/windows/msix/package/unsigned-package)

```powershell
Add-AppxPackage -Path .\build\distribution\Yusriva-Windows-x64-test.msix -AllowUnsigned
```

Use a signed MSIX with your publisher identity for broader distribution. Export and restore a backup when moving between installations if Windows gives them separate application storage.

## Device acceptance checks

On each target with system scheduling, create two overlapping projects and a session starting soon. Check these on a physical device or desktop account with notification permission:

1. Close the UI. Confirm that the preparation, start, and combined end/review alerts arrive.
2. Move an upcoming session. Confirm the original alert is canceled and the replacement opens the same session.
3. Use the 0% action on a review, then reopen Yusriva. Confirm the session is rated at zero and its follow-ups are gone.
4. Reboot Android with a pending alert. Verify delivery, then repeat with the time zone changed and the app reopened.
5. Try the system sound and notification permission controls, quiet hours spanning midnight, and both app themes.
6. Export, edit a session, and restore the backup. Confirm the prior session state is restored and invalid backups leave current data intact.

