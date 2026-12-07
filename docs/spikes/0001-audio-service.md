# Spike 0001 — background audio

Status: partially verified on a physical device (2026-12-07).

## Environment

- Device: vivo V2247, Android 15 (API 35)
- Flutter 3.50.1, Dart 3.14.0
- `audio_service` 0.18.19, `just_audio` 0.10.6, `audio_session` 0.2.4
- Debug APK, installed over wireless adb

## What was built

One `PlayerHandler extends BaseAudioHandler` owns a single `AudioPlayer` and exposes
`playUri(Uri, MediaItem)`. `main()` configures `AudioSessionConfiguration.music()` and
starts the service with `AudioService.init`, channel
`com.github.zen2909.laguan.playback`, `androidNotificationOngoing: true`.

## Verified

| Check | Result |
| --- | --- |
| Debug APK builds, installs, launches | yes |
| Foreground service | `dumpsys activity services` reports `isForeground=true`, `types=0x2` (mediaPlayback) |
| Media notification | channel `com.github.zen2909.laguan.playback`, `category=transport`, flags `ONGOING_EVENT\|NO_CLEAR\|FOREGROUND_SERVICE` |
| Playback through the handler | yes, a remote HTTP stream plays |
| Playback survives screen off and background | yes, the foreground service keeps running |
| Swipe app from recents | stops playback and removes the notification (after the fix below) |

## Findings

1. `BaseAudioHandler.onTaskRemoved` is a no-op and `MediaBrowserServiceCompat` does not
   stop the service when the task is removed, so the music kept playing after a swipe
   from recents. Overriding `onTaskRemoved` with `_player.stop()` fixes it: the handler
   reports `processingState == idle`, and `AudioService.java` reacts by calling
   `stopSelf()` and dropping the notification.
2. Calls and headset unplug are covered by `just_audio` with its default
   `handleInterruptions: true`: it pauses on a pause-type interruption and resumes when
   the interruption ends, and pauses on the becoming-noisy event.
3. `androidNotificationOngoing: true` makes the notification non-dismissible, so playback
   cannot be stopped by accidentally swiping the notification.

## Not verified

- 60 minutes with the screen off, battery drain, OEM background kill
- Lock-screen controls and the notification pause/resume buttons
- Bluetooth headset disconnect
- A real incoming call (pause and resume)
- Behaviour when the app is swiped from recents while paused

## Decision

`audio_service` + `just_audio` is sufficient for M1. No custom foreground service yet;
revisit only if a target OEM kills playback in the long run.
