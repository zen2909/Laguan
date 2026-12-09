import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// A playable entry: where the bytes come from plus what the UI and the
/// notification show.
class QueueEntry {
  const QueueEntry({required this.uri, required this.item});

  final Uri uri;
  final MediaItem item;
}

/// Controls offered for a given playback position.
List<MediaControl> playbackControls({
  required bool playing,
  required bool hasPrevious,
  required bool hasNext,
}) => [
  if (hasPrevious) MediaControl.skipToPrevious,
  playing ? MediaControl.pause : MediaControl.play,
  if (hasNext) MediaControl.skipToNext,
];

LoopMode loopModeFor(AudioServiceRepeatMode mode) => switch (mode) {
  AudioServiceRepeatMode.one => LoopMode.one,
  AudioServiceRepeatMode.all => LoopMode.all,
  _ => LoopMode.off,
};

AudioServiceRepeatMode repeatModeFor(LoopMode mode) => switch (mode) {
  LoopMode.one => AudioServiceRepeatMode.one,
  LoopMode.all => AudioServiceRepeatMode.all,
  LoopMode.off => AudioServiceRepeatMode.none,
};

/// Toggle order for the repeat button: off, all, one, off.
AudioServiceRepeatMode nextRepeatMode(AudioServiceRepeatMode mode) =>
    switch (mode) {
      AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
      AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
      _ => AudioServiceRepeatMode.none,
    };

/// Owns the single audio player. UI and platform callbacks only talk to this.
class PlayerHandler extends BaseAudioHandler {
  // Lazy so widget tests can build a subclass without the audio plugin.
  // Corrupt tracks skip to the next one instead of stopping the queue.
  late final AudioPlayer _player = AudioPlayer(maxSkipsOnError: 3);
  List<QueueEntry> _entries = const [];

  PlayerHandler() {
    _player.playbackEventStream.map(_toPlaybackState).pipe(playbackState);
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) _player.pause();
    });
    _player.currentIndexStream.listen((index) {
      if (index == null || index >= _entries.length) return;
      mediaItem.add(_entries[index].item);
    });
  }

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<MediaItem?> get mediaItemStream => mediaItem.stream;
  bool get hasNext => _player.hasNext;
  bool get hasPrevious => _player.hasPrevious;

  /// Replaces the queue and starts playing at [index].
  Future<void> playQueue(List<QueueEntry> entries, {int index = 0}) async {
    _entries = entries;
    queue.add([for (final entry in entries) entry.item]);
    await _player.setAudioSources([
      for (final entry in entries) AudioSource.uri(entry.uri, tag: entry.item),
    ], initialIndex: index);
    // play() completes only when playback stops, so do not block the caller.
    unawaited(play());
  }

  Future<void> playUri(Uri uri, MediaItem item) =>
      playQueue([QueueEntry(uri: uri, item: item)]);

  /// Swiping the app from recents stops playback and removes the notification.
  @override
  Future<void> onTaskRemoved() async {
    await _player.stop();
    await super.onTaskRemoved();
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() => _player.seekToNext();

  @override
  Future<void> skipToPrevious() => _player.seekToPrevious();

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    await _player.setLoopMode(loopModeFor(repeatMode));
    _publishState();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    await _player.setShuffleModeEnabled(
      shuffleMode != AudioServiceShuffleMode.none,
    );
    _publishState();
  }

  void _publishState() =>
      playbackState.add(_toPlaybackState(_player.playbackEvent));

  PlaybackState _toPlaybackState(PlaybackEvent event) {
    final controls = playbackControls(
      playing: _player.playing,
      hasPrevious: _player.hasPrevious,
      hasNext: _player.hasNext,
    );
    return PlaybackState(
      controls: controls,
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: [
        for (var i = 0; i < controls.length; i++) i,
      ],
      shuffleMode: _player.shuffleModeEnabled
          ? AudioServiceShuffleMode.all
          : AudioServiceShuffleMode.none,
      repeatMode: repeatModeFor(_player.loopMode),
      processingState: switch (_player.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }
}
