import 'package:flutter_test/flutter_test.dart';
import 'package:laguan/library/local_library.dart';

void main() {
  test('Track parses a MediaStore row', () {
    final track = Track.fromMap({
      'id': '42',
      'title': 'Song',
      'artist': 'Artist',
      'album': 'Album',
      'albumId': '7',
      'durationMs': 123000,
      'uri': 'content://media/external/audio/media/42',
    });

    expect(track.title, 'Song');
    expect(track.artist, 'Artist');
    expect(track.albumId, '7');
    expect(track.duration, const Duration(seconds: 123));
    expect(track.uri.scheme, 'content');
  });

  test('Track tolerates missing text columns', () {
    final track = Track.fromMap({
      'id': '1',
      'durationMs': 0,
      'uri': 'content://media/external/audio/media/1',
    });

    expect(track.title, '');
    expect(track.artist, '');
    expect(track.album, '');
    expect(track.duration, Duration.zero);
  });
}
