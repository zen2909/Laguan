import 'package:flutter/services.dart';

/// A track found in the device's MediaStore.
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.duration,
    required this.uri,
    this.year = 0,
    this.trackNumber = 0,
    this.path = '',
  });

  factory Track.fromMap(Map<Object?, Object?> map) => Track(
    id: map['id'] as String,
    title: map['title'] as String? ?? '',
    artist: map['artist'] as String? ?? '',
    album: map['album'] as String? ?? '',
    albumId: map['albumId'] as String? ?? '',
    duration: Duration(milliseconds: (map['durationMs'] as num?)?.toInt() ?? 0),
    uri: Uri.parse(map['uri'] as String),
    year: (map['year'] as num?)?.toInt() ?? 0,
    trackNumber: (map['track'] as num?)?.toInt() ?? 0,
    path: map['path'] as String? ?? '',
  );

  final String id;
  final String title;
  final String artist;
  final String album;
  final String albumId;
  final Duration duration;
  final Uri uri;
  final int year;
  final int trackNumber;
  final String path;

  String get artistLabel => artist.isEmpty ? 'Unknown artist' : artist;

  /// Embedded album tag first, then the containing folder (FR-03).
  String get albumLabel {
    if (album.isNotEmpty) return album;
    final folder = folderName(path);
    return folder.isEmpty ? 'Unknown album' : folder;
  }
}

/// Folder containing a MediaStore path, or an empty string.
String folderName(String path) {
  final slash = path.lastIndexOf('/');
  if (slash <= 0) return '';
  final parts = path
      .substring(0, slash)
      .split('/')
      .where((part) => part.isNotEmpty);
  return parts.isEmpty ? '' : parts.last;
}

enum TrackSort { title, artist, album, year }

/// Filters the library by [query] across title, artist and album, then sorts.
List<Track> refineTracks(
  List<Track> tracks, {
  String query = '',
  TrackSort sort = TrackSort.title,
}) {
  final needle = query.trim().toLowerCase();
  final matches = needle.isEmpty
      ? [...tracks]
      : [
          for (final track in tracks)
            if (track.title.toLowerCase().contains(needle) ||
                track.artistLabel.toLowerCase().contains(needle) ||
                track.albumLabel.toLowerCase().contains(needle))
              track,
        ];
  int compare(Track a, Track b) => switch (sort) {
    TrackSort.title => _compareText(a.title, b.title),
    TrackSort.artist => _compareText(a.artistLabel, b.artistLabel),
    TrackSort.album => _compareText(a.albumLabel, b.albumLabel),
    TrackSort.year => a.year.compareTo(b.year),
  };
  matches.sort((a, b) {
    final order = compare(a, b);
    // Title breaks ties so the list stays stable while scrolling.
    return order != 0 ? order : _compareText(a.title, b.title);
  });
  return matches;
}

int _compareText(String a, String b) =>
    a.toLowerCase().compareTo(b.toLowerCase());

enum LibraryPermission { granted, denied, permanentlyDenied }

/// Short label for the selected folder, e.g. `/…/Music` becomes `Music`.
String folderLabel(String? prefix) {
  if (prefix == null || prefix.isEmpty || prefix == '/storage/emulated/0') {
    return 'All music';
  }
  final parts = prefix.split('/').where((part) => part.isNotEmpty);
  return parts.isEmpty ? 'All music' : parts.last;
}

/// Reads the device's audio library through the Android MediaStore channel.
class LocalLibrary {
  static const _channel = MethodChannel(
    'com.github.zen2909.laguan/media_store',
  );

  Future<bool> hasPermission() async =>
      await _channel.invokeMethod<bool>('hasPermission') ?? false;

  Future<LibraryPermission> requestPermission() async {
    final value = await _channel.invokeMethod<String>('requestPermission');
    return switch (value) {
      'granted' => LibraryPermission.granted,
      'permanentlyDenied' => LibraryPermission.permanentlyDenied,
      _ => LibraryPermission.denied,
    };
  }

  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');

  Future<String?> folder() => _channel.invokeMethod<String>('folder');

  /// Returns the chosen folder prefix, an empty string when the user cancels,
  /// or null when the location cannot be indexed yet.
  Future<String?> pickFolder() => _channel.invokeMethod<String>('pickFolder');

  Future<void> clearFolder() => _channel.invokeMethod<void>('clearFolder');

  Future<List<Track>> songs() async {
    final rows =
        await _channel.invokeListMethod<Map<Object?, Object?>>('songs') ??
        const [];
    return rows.map(Track.fromMap).toList();
  }

  /// Embedded artwork as PNG bytes, or null when the file has none.
  static Future<Uint8List?> artwork({
    required String id,
    required String albumId,
    required int size,
  }) => _channel.invokeMethod<Uint8List>('artwork', {
    'id': id,
    'albumId': albumId,
    'size': size,
  });
}
