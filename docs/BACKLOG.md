# Backlog

Issue-sized tasks derived from [PRD.md](../PRD.md). When `gh` is installed and authenticated, these become GitHub Issues; until then this file is the source of truth.

**Definition of done for every item:** acceptance criteria in the PRD pass, tests cover new logic, `flutter analyze` is clean, and no telemetry or proprietary dependency is added.

## M0 — Foundation and spikes (2 weeks)

- [x] Install Flutter stable, Android SDK, and a physical Android test device
- [x] Generate platform folders: `flutter create . --org com.github.zen2909 --project-name laguan --platforms=android,ios`
- [x] CI green on GitHub (format, analyze, test)
- [ ] Spike: `audio_service` background playback
  - [ ] 60 minutes with screen off
  - [ ] Lock-screen controls and artwork
  - [ ] Bluetooth disconnect pauses playback
  - [ ] Incoming call pauses and resumes
  - [x] App swiped from recents stops playback (decision changed from "keeps playing")
- [ ] Spike: Subsonic against Navidrome
  - [x] Connect with URL + credentials
  - [ ] Browse artists, albums, tracks
  - [x] Stream a track
  - [ ] Handle server offline without freezing
- [x] Record spike results in `docs/spikes/`
- [ ] Create GitHub Issues from this backlog

## M1 — Local player (8 weeks, v0.1)

- [ ] FR-01 Local scan: Android MediaStore + SAF folder picker
  - [x] MediaStore query and audio permission (Android 13+)
  - [ ] SAF folder picker with a persisted folder
  - [ ] 10.000 track scan under 30 s, corrupt files skipped
- [ ] FR-02 iOS import: document picker + security-scoped bookmarks (blocked: no macOS/Xcode here)
- [ ] FR-03 Metadata and artwork: embedded tags, folder fallback
  - [x] Year, track number and folder path from MediaStore
  - [ ] Album art in the list and Now Playing, cached per track (needs a tagged test file)
- [x] FR-04 Search, filter, sort
  - [x] Search title/artist/album, sort title/artist/album/year
  - [x] Filter by year and folder
  - [x] 10.000 track target measured under 200 ms
- [ ] FR-05 Playback: queue, shuffle, repeat, seek, gapless, sleep timer
  - [x] Queue with next, previous and seek
  - [x] Shuffle and repeat
  - [ ] Gapless
  - [x] Sleep timer
  - [x] Queue and position restored after the app is killed
- [ ] FR-06 Background, lock screen, Bluetooth, audio focus
  - [x] Foreground service, media notification, stop on task removal
  - [ ] 60 minutes screen off (60 s smoke passed), Bluetooth disconnect, incoming call on device
- [ ] FR-07 Playlists and favorites
- [ ] FR-08 M3U import/export
- [ ] FR-13 Backup and restore
- [ ] FR-14 Settings and themes
- [ ] FR-15 String extraction for `id` and `en`
- [ ] v0.1 release on GitHub

## M2 — Subsonic and offline (4 weeks, v0.5 beta)

- [ ] FR-09 Subsonic adapter (Navidrome, Airsonic, Gonic)
- [ ] FR-12 Offline cache: per track, album, playlist
- [ ] Cache limits, Wi-Fi-only toggle, retry, storage-full handling
- [ ] Source adapter tests with recorded fixtures
- [ ] v0.5 beta release

## M3 — Jellyfin and Plex (4 weeks, v0.8 beta)

- [ ] FR-10 Jellyfin adapter: login, browse, stream
- [ ] FR-11 Plex adapter: PIN login, server discovery, browse, stream
- [ ] Plex permission checks (`canDownload`, library sections)
- [ ] Plex shared library best-effort tests with a second account
- [ ] v0.8 beta release

## M4 — Equalizer and lyrics (3 weeks, v0.9)

- [ ] FR-16 Android 5-band equalizer with presets
- [ ] FR-17 LRCLIB lyrics: fetch, cache, synced highlight, not-found state
- [ ] v0.9 release

## M5 — Release (3 weeks, v1.0)

- [ ] FR-15 Accessibility audit: TalkBack, VoiceOver, dynamic type, contrast
- [ ] Performance pass: cold start, 10k-track list, battery
- [ ] F-Droid metadata and reproducible build check
- [ ] Privacy policy and license audit
- [ ] Docs: README screenshots, server setup guides
- [ ] v1.0 release on GitHub and F-Droid

## Phase 2

- [ ] FR-18 Scrobbling (Last.fm, ListenBrainz), opt-in
- [ ] FR-19 Android Auto and CarPlay
- [ ] FR-20 CC catalog: Audius, Jamendo, Internet Archive
- [ ] Equalizer on iOS via native `AVAudioEngine`
- [ ] Home-screen widgets
- [ ] Tag editing
- [ ] Plex shared-library full parity
