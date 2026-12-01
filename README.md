# <img src="site/assets/logo.png" width="42" alt=""> Yusriva

**Progress, made simple.** · **التقدّم، ببساطة.**

Yusriva gives personal projects a place in your week. Pick your work days and times, get local reminders, and log what you did in seconds.

**[Download for Android](https://github.com/mohammedhassan2/yusriva/releases/latest/download/Yusriva-Android.apk)** · **[Download for Windows](https://github.com/mohammedhassan2/yusriva/releases/latest/download/Yusriva-Windows-Setup.exe)** · [Windows portable ZIP](https://github.com/mohammedhassan2/yusriva/releases/latest/download/Yusriva-Windows-Portable.zip)

[Official website](https://mohammedhassan2.github.io/yusriva/) · [All releases](https://github.com/mohammedhassan2/yusriva/releases) · [SHA-256 checksums](https://github.com/mohammedhassan2/yusriva/releases/latest/download/SHA256SUMS.txt)

<img src="site/assets/desktop.png" width="640" alt="Yusriva Today view at desktop size, with work in progress and the next session.">
<img src="site/assets/mobile.png" width="220" alt="Yusriva Today view at mobile size, showing a session in progress.">

Install the APK on **Android 7.0 or later**. On **Windows 10 or 11 x64**, run the installer or extract the entire portable ZIP and open `yusriva.exe`. Windows packages are unsigned. Updates from the official Android release use the same signing key. [Installation and platform notes](docs/platforms.md)

The app is available in Arabic, English, Spanish, French, Simplified Chinese, and Hindi.

- **Today** brings together today’s sessions, the next session, and recent sessions awaiting a log.
- **Projects** turn calendar days and work windows into a schedule. Each session can have its own plan, outcome, rating, or replacement time.
- **Reports** give you a workspace overview or a focused view of one project, with ratings over time, logging streaks, and suggested next steps. Open a specific report from the project’s actions.
- **Settings** include six languages, light and dark themes, five accent palettes, individual reminder controls, and local backup and restore.

Yusriva runs offline. Projects, settings, and session records live in the app’s local SQLite database. A backup is a JSON file you export through the system file dialog. Restoring first validates the file, then replaces local data in one transaction after confirmation. Backup files are readable JSON, so store them where you keep your other personal files. [Privacy policy](PRIVACY.md)

## Getting started

Install the [Flutter stable SDK](https://docs.flutter.dev/install) with Dart 3.14 or later. The minimum Flutter version is 3.50.1. From this directory:

```sh
flutter doctor
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

For Android, connect an Android device or start an emulator and run `flutter run -d DEVICE_ID`. Find its identifier with `flutter devices`. Press **Ctrl+N** or **⌘N** in the desktop app to create a project.

## Build and install

| Target | Build command | Output |
| --- | --- | --- |
| Android | `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |
| Windows x64 | `flutter build windows --release` | `build/windows/x64/runner/Release/` |
| iOS | `flutter build ipa` | Signed archive and IPA on macOS with Xcode and a configured signing identity |
| macOS | `flutter build macos --release` | `build/macos/Build/Products/Release/Yusriva.app` |
| Linux | `flutter build linux --release` | `build/linux/x64/release/bundle/` |

Install Android SDK Platform 37 to compile the notification plugin. For a local Android development build, install the APK with `adb install -r build/app/outputs/flutter-apk/app-release.apk` or open it on the device. Official Android releases use the permanent release key. [Release instructions](docs/releasing.md)

On Windows, extract the entire release folder and open `yusriva.exe`. Visual Studio’s Desktop development with C++ workload is required to build. Windows may need the matching [Visual C++ Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist). See [platform notes](docs/platforms.md) for notification behavior and MSIX packaging.

## How the schedule works

A project’s start day counts as its first calendar day. Its final day is inclusive. Changing the schedule updates eligible future sessions while keeping past sessions, recorded sessions, and independently moved sessions. Rescheduling preserves the original window and defaults to keeping its length. A time window can cross midnight. An explicit review time is the first occurrence of that time at or after the end of the session.

Logging with no details is valid. The report distinguishes unlogged, logged without a rating, 0%, and positive ratings. Values over 100% count as exceeding the plan. The mean uses entered ratings, including zero. Planned hours sum the original windows. The logging streak counts consecutive recorded sessions. The achievement streak counts consecutive ratings of 100% or more. Both follow the effective schedule, including alternate dates.

## Contributing

See the [contribution guide](CONTRIBUTING.md), [AGENTS.md](AGENTS.md), and [platform notes](docs/platforms.md) for project conventions and notification testing. Add or edit translations in the six ARB files under `lib/l10n/`, then run `flutter gen-l10n`. Chinese uses Simplified Chinese in its `zh` catalog.

Yusriva code and original app artwork are available under the [MIT License](LICENSE). [Third-party notices](THIRD_PARTY_NOTICES.md) describe dependencies and redistributed components.

