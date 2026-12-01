# Third-party notices

The [MIT license](../LICENSE) covers original Yusriva code and artwork. Dependencies and redistributed binaries retain their respective licenses.

- Flutter, Dart, Material UI and the Dart bindings used by Yusriva include BSD-licensed components. Dependency versions are recorded in [pubspec.lock](pubspec.lock).
- The app uses Flutter’s Material Icons font. It is distributed under Apache License 2.0. [Material Icons license](https://github.com/google/material-design-icons/blob/master/LICENSE)
- The SQLite engine is in the public domain. The Dart `sqlite3` bindings use MIT. [SQLite copyright](https://www.sqlite.org/copyright.html) · [sqlite3 license](https://pub.dev/packages/sqlite3/license)
- Windows packages include redistributable Visual C++ runtime files under Microsoft’s terms. [Visual Studio redistributable files](https://learn.microsoft.com/en-us/visualstudio/releases/2026/redistribution)
- The Windows installer uses NSIS. [NSIS license](https://nsis.sourceforge.io/License)

Flutter generates the full merged dependency license texts as `flutter_assets/NOTICES.Z` in each application build. In the Windows ZIP this file is inside `data/flutter_assets`. In the APK it is inside `assets/flutter_assets`. The Windows distribution includes a readable copy.

