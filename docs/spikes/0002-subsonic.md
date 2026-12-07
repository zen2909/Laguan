# Spike 0002 — Subsonic

Status: verified against a local Navidrome on a physical device (2026-12-07).

## Server

- Navidrome 0.65.0 (`b2debbb3`), OpenSubsonic enabled
- Windows amd64 binary, no Docker on this machine
- Music: 3 generated 20 s WAV files; data in `D:\navidrome-test\data`
- Started with `ND_MUSICFOLDER`, `ND_DATAFOLDER`, `ND_PORT=4533`,
  `ND_DEVAUTOCREATEADMINUSERNAME`, `ND_DEVAUTOCREATEADMINPASSWORD`

## Network

Windows Firewall blocks inbound 4533 and the shell had no admin rights, so the device
reaches the server through `adb reverse tcp:4533 tcp:4533` and uses
`http://127.0.0.1:4533`. `adb reverse` only lives while the adb connection is up and must
be recreated after every reconnect.

## Client

`lib/sources/subsonic_client.dart`, built on `dart:io` (no extra dependency):

| Endpoint | Use |
| --- | --- |
| `ping.view` | reachability and server version |
| `search3.view` | song list (empty query) |
| `stream.view?id=` | audio URL handed to `just_audio` |

Auth is `u=` and `p=` in the query string. This is plaintext, marked in code as a
shortcut; move to `t`/`s` token auth before pointing at a non-local server.
Failures surface as `SubsonicException` (`Cannot reach <baseUrl>`, HTTP status, or the
server's error message).

## Findings

1. `dart:io` connects over cleartext HTTP, but `just_audio` did not play the stream and
   raised `(0) Source error`. Cause: ExoPlayer goes through `NetworkSecurityPolicy`, and
   Android 9+ blocks cleartext by default. Fix: `res/xml/network_security_config.xml`
   permitting cleartext for `127.0.0.1` and `localhost` only, referenced from
   `AndroidManifest.xml`. Playback works after that.
2. `stream.view` answers `200` with `Content-Length` and `Accept-Ranges: bytes`; a range
   request returns `206`. `just_audio` plays the Subsonic URL directly, so no local proxy
   is needed.
3. WAV streams correctly. MP3 and FLAC were not tested.

## Not verified

- `flutter_secure_storage` persistence of the server URL and credentials
- `t`/`s` token auth
- Scrobble submission
- Artist → album → track browsing (the spike shows one flat song list)
- Wrong password and offline server messaging (the `try/catch` exists, not exercised yet)

## Decision

`just_audio` handles Subsonic stream URLs directly. Keep the client minimal and expand it
in M2. Cleartext stays limited to loopback; real servers must use HTTPS, or the user
opts in explicitly later.
