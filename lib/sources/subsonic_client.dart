import 'dart:convert';
import 'dart:io';

class SubsonicException implements Exception {
  SubsonicException(this.message);

  final String message;

  @override
  String toString() => message;
}

class Song {
  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
  });

  factory Song.fromJson(Map<String, dynamic> json) => Song(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    artist: json['artist'] as String? ?? '',
    album: json['album'] as String? ?? '',
    duration: Duration(seconds: (json['duration'] as num?)?.toInt() ?? 0),
  );

  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
}

/// Minimal Subsonic client for the M0 spike: ping, list songs, stream URL.
class SubsonicClient {
  SubsonicClient({
    required String baseUrl,
    required this.username,
    required this.password,
  }) : baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '');

  final String baseUrl;
  final String username;
  final String password;

  static const _apiVersion = '1.16.1';
  static const _clientName = 'laguan';

  // shortcut: plaintext password auth for the M0 spike; move to t/s token auth
  // before pointing this at a non-local server.
  Uri endpoint(String name, [Map<String, String> params = const {}]) =>
      Uri.parse('$baseUrl/rest/$name.view').replace(
        queryParameters: {
          'u': username,
          'p': password,
          'v': _apiVersion,
          'c': _clientName,
          'f': 'json',
          ...params,
        },
      );

  Uri streamUrl(String id) => endpoint('stream', {'id': id});

  Future<String> ping() async {
    final payload = await _get('ping');
    return payload['serverVersion'] as String? ?? 'unknown';
  }

  Future<List<Song>> songs({int limit = 50}) async {
    final payload = await _get('search3', {
      'query': '',
      'songCount': '$limit',
      'albumCount': '0',
      'artistCount': '0',
    });
    final result =
        payload['searchResult3'] as Map<String, dynamic>? ?? const {};
    final songs = result['song'] as List<dynamic>? ?? const [];
    return songs.map((e) => Song.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Map<String, dynamic>> _get(
    String name, [
    Map<String, String> params = const {},
  ]) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await http.getUrl(endpoint(name, params));
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw SubsonicException('Server returned HTTP ${response.statusCode}');
      }
      final envelope = jsonDecode(body) as Map<String, dynamic>;
      final payload = envelope['subsonic-response'] as Map<String, dynamic>;
      if (payload['status'] != 'ok') {
        final error = payload['error'];
        throw SubsonicException(
          error is Map ? '${error['message']}' : 'Request failed',
        );
      }
      return payload;
    } on SocketException {
      throw SubsonicException('Cannot reach $baseUrl');
    } finally {
      http.close(force: true);
    }
  }
}
