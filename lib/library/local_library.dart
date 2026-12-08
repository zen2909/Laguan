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
  });

  factory Track.fromMap(Map<Object?, Object?> map) => Track(
    id: map['id'] as String,
    title: map['title'] as String? ?? '',
    artist: map['artist'] as String? ?? '',
    album: map['album'] as String? ?? '',
    albumId: map['albumId'] as String? ?? '',
    duration: Duration(milliseconds: (map['durationMs'] as num?)?.toInt() ?? 0),
    uri: Uri.parse(map['uri'] as String),
  );

  final String id;
  final String title;
  final String artist;
  final String album;
  final String albumId;
  final Duration duration;
  final Uri uri;
}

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
}
