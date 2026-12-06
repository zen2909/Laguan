# PRD — Laguan

**Open-source music player: lokal + server pribadi**
Versi 1.2 · 6 Desember 2026 · Status: final untuk M0
Lisensi: GPL-3.0-or-later · Distribusi: F-Droid + GitHub Releases

## 0. Keputusan final

| Aspek | Keputusan |
|---|---|
| Nama | **Laguan** |
| Repo | `github.com/zen2909/laguan` |
| applicationId / bundle ID | `com.github.zen2909.laguan` |
| Framework | Flutter + `just_audio` / `audio_service` |
| Sumber musik | Lokal, Subsonic-compatible, Jellyfin, Plex |
| Plex shared library | Best-effort (server sendiri dijamin) |
| Fitur v1.0 | Background playback, cache offline, EQ Android, lirik LRCLIB, playlist, M3U, backup |
| EQ iOS | 1.0.x (tidak menahan v1.0) |
| OS minimum | Android 8+ (API 26) / iOS 15+ |
| Tim | Solo, rilis bertahap |
| Telemetri | Nol |
| Lisensi | GPL-3.0-or-later |

## 1. Ringkasan & visi

Laguan memutar musik milik pengguna: file di perangkat, server Subsonic/Navidrome, Jellyfin, atau Plex. Tanpa iklan, akun, langganan, atau telemetri. Musik tetap jalan saat layar mati, koleksi bisa diunduh untuk offline, dan playlist bisa diekspor.

**Prinsip:** local-first · privacy-first · no ads · no account · no vendor lock-in · GPL-3.0.

## 2. Problem statement

Layanan musik populer penuh iklan, membatasi background playback, dan mengunci koleksi pengguna di balik langganan. Pengguna yang sudah punya file musik sendiri atau server pribadi kesulitan menemukan pemutar yang cepat, rapi, dan menghormati privasi. Laguan mengisi celah itu.

## 3. Goals & non-goals

**Goals**

| Goal | Metrik |
|---|---|
| Pemutaran lokal andal | Playback start < 300 ms; crash-free ≥ 99,5% |
| Background benar-benar jalan | 60 menit layar mati tanpa putus > 99% |
| Offline penuh | Cache remote diputar di mode pesawat 100% berhasil |
| Library besar tetap mulus | 10.000 track: scan < 30 detik, scroll 60 fps |
| Adopsi OSS | Masuk F-Droid ≤ 1 bulan dari v1.0; 1.000 install dalam 6 bulan |

**Non-goals (v1.0)**

Akun cloud milik kami, sinkronisasi lewat backend kami, feed sosial, podcast, iklan, langganan, DRM, katalog berlisensi berbayar, upload ke server publik, desktop/web.

## 4. Persona

1. **Kolektor lokal** — punya ribuan MP3/FLAC di HP/SD card, ingin player cepat dan rapi.
2. **Self-hoster** — menjalankan Navidrome di rumah, ingin streaming + cache offline dari HP.
3. **Commuter** — butuh kontrol lockscreen, Bluetooth, dan hemat baterai.

## 5. Lingkup rilis

| v1.0 (Must) | Phase 2 |
|---|---|
| Library lokal + import iOS | Katalog CC (Audius/Jamendo/Internet Archive) |
| Player + queue + gapless + sleep timer | Scrobbling Last.fm/ListenBrainz |
| Background, lockscreen, Bluetooth, audio focus | Android Auto / CarPlay |
| Playlist, favorit, M3U import/export | Widget home screen |
| Pencarian, filter, sort | Tag editing |
| Subsonic + Jellyfin + Plex | Plex shared-library edge cases |
| Cache offline semua sumber remote | |
| Equalizer Android | Equalizer iOS |
| Lirik LRCLIB (tersinkron + cache) | |
| Backup/restore, tema, ID/EN, aksesibilitas | |

## 6. User stories (inti)

1. Sebagai kolektor, saya ingin aplikasi memindai musik di HP agar koleksi langsung muncul.
2. Sebagai self-hoster, saya ingin menghubungkan server Navidrome agar bisa streaming di mana saja.
3. Sebagai commuter, saya ingin musik tetap jalan saat layar mati dan headset Bluetooth tersambung.
4. Sebagai traveler, saya ingin lagu yang sudah di-cache diputar di mode pesawat.
5. Sebagai pengguna, saya ingin membuat playlist dan mengekspornya ke M3U agar tidak terkunci di aplikasi.
6. Sebagai pengguna, saya ingin mencari berdasarkan judul, artis, album, dan folder dengan cepat.
7. Sebagai pengguna iOS, saya ingin mengimpor file dari Files/AirDrop karena iOS tidak mengizinkan scan galeri.

## 7. Functional requirements

| ID | Fitur | Prioritas | Kriteria terima |
|---|---|---|---|
| FR-01 | Scan library lokal (Android MediaStore + folder SAF) | Must | 10.000 track terindeks < 30 s; file rusak dilewati tanpa crash |
| FR-02 | Import file iOS via document picker + bookmark folder | Must | File tetap bisa diakses setelah app restart |
| FR-03 | Metadata & artwork (embedded tag, fallback folder/online) | Must | Judul/artis/album/durasi benar; artwork tampil tanpa flicker |
| FR-04 | Pencarian, filter, sort (judul/artis/album/tahun/folder) | Must | Hasil < 200 ms untuk 10.000 track |
| FR-05 | Playback: play/pause, next/prev, seek, shuffle, repeat, gapless, sleep timer | Must | Aksi < 100 ms; gapless tanpa jeda di album |
| FR-06 | Background & lockscreen: media notification, kontrol, Bluetooth, audio focus | Must | 60 menit layar mati tanpa putus; pause saat telepon lalu resume; headset putus → pause |
| FR-07 | Playlist & favorit | Must | Playlist 1.000 track tetap responsif; urutan bisa diubah |
| FR-08 | M3U import/export | Must | Playlist 1.000 entri bolak-balik tanpa kehilangan urutan |
| FR-09 | Subsonic-compatible (Navidrome/Airsonic/Gonic) | Must | Browse + stream + scrobble; error server jelas |
| FR-10 | Jellyfin | Must | Login user/password atau API key; browse + stream; sesi bertahan |
| FR-11 | Plex (server sendiri + shared best-effort) | Must | Login via PIN plex.tv; pilih server; browse + stream; permission dihormati |
| FR-12 | Cache offline semua sumber remote | Must | Diputar di mode pesawat; progres bertahan saat jaringan putus; batas storage |
| FR-13 | Backup/restore (JSON playlist + pengaturan) | Must | Restore di perangkat lain menghasilkan playlist identik |
| FR-14 | Pengaturan: tema, bahasa, kualitas stream, batas cache | Must | Perubahan langsung berlaku |
| FR-15 | i18n ID/EN + aksesibilitas | Must | Semua layar terbaca screen reader; kontras ≥ 4,5:1 |
| FR-16 | Equalizer (Android 5-band) | Must | Preset tersimpan; tidak merusak gapless |
| FR-17 | Lirik LRCLIB | Must | Lirik tersinkron dengan highlight; cache offline; fallback "tidak ditemukan" |
| FR-18 | Scrobbling Last.fm/ListenBrainz | Should | Opt-in, hanya setelah token dimasukkan |
| FR-19 | Android Auto / CarPlay | Phase 2 | Browse + play dari head unit |
| FR-20 | Katalog CC (Audius/Jamendo/Internet Archive) | Phase 2 | Atribusi lisensi tampil; sumber bisa dimatikan |

**Edge case wajib**

- Telepon masuk → pause, lanjut setelah selesai.
- Bluetooth putus → pause, bukan pindah ke speaker.
- Storage penuh saat cache → berhenti bersih, tidak ada file korup.
- Server offline saat browse → tampilkan cache + pesan jelas, app tidak freeze.
- File dihapus dari storage → tandai "unavailable", jangan crash.
- Rotasi layar / app di-kill OS → queue dan posisi pulih.
- Plex shared user tanpa izin download → tombol download disembunyikan.

## 8. Non-functional requirements

| Kategori | Target |
|---|---|
| Performa | Cold start < 2 s (mid-range); 10k track 60 fps; playback lokal < 300 ms; stream < 1,5 s |
| Baterai | < 3%/jam lokal; < 5%/jam streaming |
| Ukuran | APK/AAB < 30 MB |
| Keandalan | Crash-free ≥ 99,5%; ANR < 0,5% |
| Privasi | Nol telemetri, tanpa Firebase/Play Services; log diagnostik hanya lokal dan diekspor manual |
| Keamanan | Token server di Keychain/Keystore; TLS; tidak ada data keluar tanpa aksi user |
| Aksesibilitas | WCAG 2.2 AA setara mobile; target sentuh ≥ 48 dp |
| OS | Android 8+ (API 26), iOS 15+ |
| i18n | ID + EN saat rilis; siap ditambah via Weblate |
| Offline-first | Semua fitur inti berfungsi tanpa internet |

## 9. Arsitektur

- **Klien:** Flutter 3.x, Drift/SQLite, `flutter_secure_storage`.
- **Audio:** `just_audio` + `audio_service` + `audio_session` (background, MediaSession, foreground service Android, Now Playing iOS).
- **Adapter sumber** (justified karena ada 4 sumber):

```dart
abstract class MusicSource {
  Future<List<Track>> browse(String parentId);
  Uri streamUri(Track track);
  Future<void> scrobble(Track track);
  Future<void> download(Track track, String path);
}
```

Implementasi: `LocalSource`, `SubsonicSource`, `JellyfinSource`, `PlexSource`. Model `Track/Album/Artist/Playlist` dipetakan ke satu skema DB.

- **Equalizer:** Android `AndroidEqualizer` di `just_audio`; iOS menyusul via modul native `AVAudioEngine` (1.0.x).
- **Lirik:** LRCLIB `GET /api/get` → simpan `.lrc` di DB; render sinkron.
- **Plex auth:** PIN flow plex.tv, simpan token; Jellyfin: `AuthenticateByName` atau API key; permission per user dihormati.
- **Tanpa backend.** Semua kredensial dan cache di perangkat.
- **Diagnostik:** logger lokal + tombol "Export log" (tidak otomatis terkirim).

## 10. Open source & distribusi

- GPL-3.0-or-later; teks lisensi di root repo.
- Repo: README (screenshot + build guide), CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, issue/PR template, CHANGELOG, SemVer.
- CI: analyze, test, build APK; iOS build di runner macOS.
- Rilis: GitHub Releases (APK + checksum), F-Droid (fastlane metadata, tanpa anti-feature).
- Terjemahan via Weblate; tidak ada API key rahasia di repo.
- Kriteria merge: tanpa tracking, tanpa dependensi proprietary.

## 11. Metrik keberhasilan

| Metrik | Target |
|---|---|
| Install (GitHub + F-Droid) | 1.000 dalam 6 bulan |
| D30 retention | ≥ 25% |
| Crash-free | ≥ 99,5% |
| Respons issue pertama | < 72 jam |
| Kontributor eksternal tahun 1 | ≥ 5 |
| Masuk F-Droid | ≤ 1 bulan setelah v1.0 |
| Insiden privasi | 0 |

## 12. Risiko & mitigasi

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Scope solo (3 server + EQ iOS) melebihi 3–4 bulan | Rilis molor | Beta per sumber; Plex/EQ iOS boleh jadi v1.1 |
| EQ iOS (`just_audio` pakai AVPlayer) | Fitur tidak bisa di iOS | Modul native AVAudioEngine; rilis Android dulu, iOS di 1.0.x |
| Plex auth & discovery paling rumit | Bug login | Pakai PIN flow resmi; uji server sendiri + akun kedua |
| API Plex tidak resmi + permission shared | Bug/akses salah | Hanya endpoint yang terbukti; cek permission; fallback pesan jelas |
| Beda format 3 API | Regresi | Contract test per adapter + fixture respons |
| OEM Android membunuh background | Musik berhenti | Foreground service + panduan battery optimization |
| Dependensi proprietary lolos | Ditolak F-Droid | Audit dependensi di CI |
| Import file iOS merepotkan | Pengguna iOS sedikit | Subsonic sebagai jalur utama iOS; dokumentasikan import |
| Nama "Laguan" | Merek | Cek sebelum rilis; applicationId sudah dikunci |
| Maintainer burnout | Proyek mati | Scope ketat, dokumentasi, cari co-maintainer |

## 13. Roadmap

| Milestone | Isi | Estimasi |
|---|---|---|
| M0 | Repo, desain, spike `audio_service` + Subsonic | 2 minggu |
| M1 | Player lokal + library + playlist + background (v0.1) | 8 minggu |
| M2 | Subsonic + cache offline (v0.5 beta) | 4 minggu |
| M3 | Jellyfin + Plex (v0.8 beta) | 4 minggu |
| M4 | EQ Android + lirik (v0.9) | 3 minggu |
| M5 | i18n, a11y, polish, F-Droid (v1.0) | 3 minggu |

Total ~24 minggu (6 bulan). Jalur cepat 4 bulan: Plex dan EQ iOS digeser ke v1.1.

**Kriteria rilis v1.0:**

- Semua FR Must lulus.
- Crash-free beta ≥ 99%.
- Tidak ada bug P0/P1.
- Server sendiri (Subsonic/Jellyfin/Plex) lulus; shared library cukup berfungsi untuk kasus umum.
- Build F-Droid sukses.
- Dokumen lisensi dan privasi lengkap.

## 14. Catatan implementasi

- applicationId tidak boleh berubah setelah rilis pertama.
- Tidak ada analytics SDK. Crash report hanya lewat ekspor log manual.
- Semua dependensi harus FOSS dan kompatibel F-Droid.
- Kode sumber memakai header lisensi GPL-3.0-or-later.
