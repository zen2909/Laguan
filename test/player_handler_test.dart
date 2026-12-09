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
}
