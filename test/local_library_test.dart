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

  test('folderLabel names the selected folder', () {
    expect(folderLabel('/storage/emulated/0/Music'), 'Music');
    expect(folderLabel('/storage/emulated/0'), 'All music');
    expect(folderLabel(null), 'All music');
    expect(folderLabel(''), 'All music');
  });

  test('Track reads year, track number and path', () {
    final track = Track.fromMap({
      'id': '5',
      'durationMs': 0,
      'uri': 'content://media/external/audio/media/5',
      'year': 1998,
      'track': 4,
      'path': '/storage/emulated/0/Music/Album/song.mp3',
    });

    expect(track.year, 1998);
    expect(track.trackNumber, 4);
    expect(track.path, '/storage/emulated/0/Music/Album/song.mp3');
    expect(track.albumLabel, 'Album');
    expect(track.artistLabel, 'Unknown artist');
  });

  test('folderName survives a path without folders', () {
    expect(folderName('/storage/emulated/0/Music/Album/song.mp3'), 'Album');
    expect(folderName('song.mp3'), '');
    expect(folderName(''), '');
  });

  Track track(
    String id, {
    String title = '',
    String artist = '',
    String album = '',
    int year = 0,
    String path = '',
  }) => Track.fromMap({
    'id': id,
    'title': title,
    'artist': artist,
    'album': album,
    'year': year,
    'path': path,
    'durationMs': 0,
    'uri': 'content://media/external/audio/media/$id',
  });

  test('refineTracks matches title, artist and album ignoring case', () {
    final tracks = [
      track('1', title: 'Low Tone', artist: 'Adele', album: '19'),
      track('2', title: 'Night Drive', artist: 'Band', album: 'Midnight'),
    ];

    expect(refineTracks(tracks, query: 'low').map((t) => t.id), ['1']);
    expect(refineTracks(tracks, query: 'ADELE').map((t) => t.id), ['1']);
    expect(refineTracks(tracks, query: 'midnight').map((t) => t.id), ['2']);
    expect(refineTracks(tracks, query: '  ').map((t) => t.id), ['1', '2']);
  });

  test('refineTracks sorts by title, artist, album and year', () {
    final tracks = [
      track('1', title: 'Beta', artist: 'Zed', album: 'Second', year: 2001),
      track('2', title: 'Alpha', artist: 'Amy', album: 'First', year: 1999),
      track('3', title: 'Gamma', artist: 'Mia', album: 'Third', year: 2005),
    ];

    List<String> ids(TrackSort sort) =>
        refineTracks(tracks, sort: sort).map((t) => t.id).toList();

    expect(ids(TrackSort.title), ['2', '1', '3']);
    expect(ids(TrackSort.artist), ['2', '3', '1']);
    expect(ids(TrackSort.album), ['2', '1', '3']);
    expect(ids(TrackSort.year), ['2', '1', '3']);
  });

  test('refineTracks filters by year and folder', () {
    final tracks = [
      track(
        '1',
        title: 'A',
        year: 1999,
        path: '/storage/emulated/0/Music/a.mp3',
      ),
      track(
        '2',
        title: 'B',
        year: 2005,
        path: '/storage/emulated/0/Download/b.mp3',
      ),
      track(
        '3',
        title: 'C',
        year: 1999,
        path: '/storage/emulated/0/Download/c.mp3',
      ),
    ];

    expect(refineTracks(tracks, year: 1999).map((t) => t.id), ['1', '3']);
    expect(refineTracks(tracks, folder: 'Download').map((t) => t.id), [
      '2',
      '3',
    ]);
    expect(
      refineTracks(tracks, year: 1999, folder: 'Download').map((t) => t.id),
      ['3'],
    );
  });

  test('refineTracks stays under the 200 ms target for 10.000 tracks', () {
    final tracks = [
      for (var i = 0; i < 10000; i++)
        track(
          '$i',
          title: i.isEven ? 'Song $i' : 'Track $i',
          artist: 'Artist ${i % 50}',
          album: 'Album ${i % 200}',
          year: 1980 + i % 40,
        ),
    ];

    final watch = Stopwatch()..start();
    final result = refineTracks(tracks, query: 'song', sort: TrackSort.artist);
    watch.stop();

    expect(result.length, 5000);
    expect(watch.elapsedMilliseconds, lessThan(200));
  });
}
