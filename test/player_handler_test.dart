import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laguan/audio/player_handler.dart';

void main() {
  List<MediaAction> actions({
    required bool playing,
    required bool hasPrevious,
    required bool hasNext,
  }) => playbackControls(
    playing: playing,
    hasPrevious: hasPrevious,
    hasNext: hasNext,
  ).map((control) => control.action).toList();

  test('middle track offers previous, pause and next', () {
    expect(actions(playing: true, hasPrevious: true, hasNext: true), [
      MediaAction.skipToPrevious,
      MediaAction.pause,
      MediaAction.skipToNext,
    ]);
  });

  test('first track hides previous', () {
    expect(actions(playing: false, hasPrevious: false, hasNext: true), [
      MediaAction.play,
      MediaAction.skipToNext,
    ]);
  });

  test('last track hides next', () {
    expect(actions(playing: true, hasPrevious: true, hasNext: false), [
      MediaAction.skipToPrevious,
      MediaAction.pause,
    ]);
  });

  test('repeat mode cycles off, all, one and back to off', () {
    expect(
      nextRepeatMode(AudioServiceRepeatMode.none),
      AudioServiceRepeatMode.all,
    );
    expect(
      nextRepeatMode(AudioServiceRepeatMode.all),
      AudioServiceRepeatMode.one,
    );
    expect(
      nextRepeatMode(AudioServiceRepeatMode.one),
      AudioServiceRepeatMode.none,
    );
  });

  test('repeat modes map to and from just_audio loop modes', () {
    for (final mode in [
      AudioServiceRepeatMode.none,
      AudioServiceRepeatMode.all,
      AudioServiceRepeatMode.one,
    ]) {
      expect(repeatModeFor(loopModeFor(mode)), mode);
    }
  });

  test('a queue entry survives a JSON round trip', () {
    final entry = QueueEntry(
      uri: Uri.parse('content://media/external/audio/media/7'),
      item: MediaItem(
        id: '7',
        title: 'Song',
        artist: 'Artist',
        album: 'Album',
        duration: const Duration(seconds: 123),
        extras: {'albumId': '3'},
      ),
    );

    final restored = queueEntryFromJson(
      jsonDecode(jsonEncode(queueEntryToJson(entry))),
    );

    expect(restored, isNotNull);
    expect(restored!.uri, entry.uri);
    expect(restored.item.id, '7');
    expect(restored.item.title, 'Song');
    expect(restored.item.duration, const Duration(seconds: 123));
    expect(restored.item.extras?['albumId'], '3');
  });

  test('saved entries without a uri or id are ignored', () {
    expect(queueEntryFromJson({'id': '7'}), isNull);
    expect(queueEntryFromJson({'uri': 'content://x'}), isNull);
    expect(queueEntryFromJson('nope'), isNull);
  });
}
