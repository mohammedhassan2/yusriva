# Yusriva developer guide

[← Yusriva downloads](../README.md)

## Getting started

Install the [Flutter stable SDK](https://docs.flutter.dev/install). This project requires Flutter 3.50.1 or later and Dart 3.14 or later. After cloning the repository, run these commands from its root.

```sh
cd app
flutter doctor
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

For Android, connect an Android device or start an emulator and run `flutter run -d DEVICE_ID`. Find its identifier with `flutter devices`. Press **Ctrl+N** or **⌘N** in the desktop app to create a project.

## Project layout

| Directory | Contents |
| --- | --- |
| [`lib/`](lib/) | Flutter screens, scheduling, persistence, and translations |
| [`test/`](test/) | Unit and widget tests |
| [`docs/`](docs/) | [Platform notes](docs/platforms.md), [release guide](docs/releasing.md), and [implementation plan](docs/implementation.md) |
| [`tool/`](tool/) | Build, packaging, and preview scripts |
| [`site/`](site/) | Official website styles, translations, and assets |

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

## App behavior

- **Today** shows ongoing and upcoming sessions and recent sessions awaiting a log.
- **Projects** turn calendar days and work windows into a schedule. Each session can have its own plan, outcome, rating, or replacement time.
- **Reports** show progress across the workspace or for one project, with ratings, streaks, and suggested next steps. The project actions menu opens its report directly.
- **Settings** include language, theme, accent color, reminders, and backup controls. The app supports Arabic, English, Spanish, French, Simplified Chinese, and Hindi.

Projects, settings, and session records live in a local SQLite database. Backups export as readable JSON through the system file dialog. Restore validates the file, then replaces local data in one transaction after confirmation. [Privacy policy](PRIVACY.md)

### Scheduling and reports

A project’s start day counts as its first calendar day. Its final day is inclusive. Changing the schedule updates eligible future sessions while keeping past sessions, recorded sessions, and independently moved sessions. Rescheduling preserves the original window and defaults to keeping its length. A time window can cross midnight. An explicit review time is the first occurrence of that time at or after the end of the session.

Logging with no details is valid. The report distinguishes unlogged, logged without a rating, 0%, and positive ratings. Values over 100% count as exceeding the plan. The mean uses entered ratings, including zero. Planned hours sum the original windows. The logging streak counts consecutive recorded sessions. The achievement streak counts consecutive ratings of 100% or more. Both follow the effective schedule, including alternate dates.

## Contributing

See the [contribution guide](../.github/CONTRIBUTING.md) and [platform notes](docs/platforms.md) for project conventions and notification testing. Add or edit translations in the six ARB files under `lib/l10n/`, then run `flutter gen-l10n`. Chinese uses Simplified Chinese in its `zh` catalog.

Yusriva code and original app artwork are available under the [MIT License](../LICENSE). [Third-party notices](THIRD_PARTY_NOTICES.md) describe dependencies and redistributed components.
