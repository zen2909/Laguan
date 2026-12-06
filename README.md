# Laguan

Open-source music player for Android and iOS. Plays your own library and your own server — local files, Subsonic/Navidrome, Jellyfin, and Plex. No ads, no account, no subscription, no telemetry.

> Status: M0 scaffold. The product spec is in [PRD.md](PRD.md). The first usable build (v0.1) targets local playback + background audio.

## Features (v1.0 target)

- Local library scan and import
- Subsonic-compatible, Jellyfin, and Plex streaming
- Background playback, lock-screen controls, Bluetooth, audio focus
- Offline cache for remote sources
- Playlists, favorites, M3U import/export
- Search, filter, sort
- Equalizer (Android)
- Synced lyrics via LRCLIB
- Backup/restore, light/dark/AMOLED themes, Indonesian and English
- Zero telemetry

## Tech stack

- Flutter 3.x / Dart 3
- `just_audio`, `audio_service`, `audio_session`
- Drift/SQLite for the local database
- `flutter_secure_storage` for server credentials

## Requirements

- Flutter stable (3.32 or newer; tested with 3.50)
- Android SDK for Android builds; Xcode 15+ for iOS
- Android 8+ (API 26), iOS 15+

## Getting started

The repository currently contains the product docs and the Dart app shell. Generate the platform folders once:

```sh
flutter create . --org com.github.zen2909 --project-name laguan --platforms=android,ios
flutter pub get
flutter run
```

`flutter create` may rewrite `README.md`, `.gitignore`, `analysis_options.yaml`, `pubspec.yaml`, or `lib/main.dart`. If that happens, restore the tracked versions:

```sh
git checkout -- README.md .gitignore analysis_options.yaml pubspec.yaml lib/main.dart
flutter pub get
```

Run checks:

```sh
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

## Project layout

```text
lib/            app code
test/           widget and unit tests
docs/           backlog, milestones, spike notes
.github/        CI and issue/PR templates
PRD.md          product requirements (Indonesian)
```

## Distribution

- GitHub Releases (APK + checksum)
- F-Droid (`com.github.zen2909.laguan`)
- Google Play / App Store: not targeted for v1.0

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md). By participating you agree to the [Code of Conduct](CODE_OF_CONDUCT.md). Security issues: see [SECURITY.md](SECURITY.md).

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
