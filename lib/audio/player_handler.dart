import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// Owns the single audio player. UI and platform callbacks only talk to this.
class PlayerHandler extends BaseAudioHandler {
  // Lazy so widget tests can build a subclass without the audio plugin.
  late final AudioPlayer _player = AudioPlayer();

  PlayerHandler() {
    _player.playbackEventStream.map(_toPlaybackState).pipe(playbackState);
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) _player.pause();
    });
  }

  /// Plays a remote or local URL and publishes it as the current media item.
  Future<void> playUri(Uri uri, MediaItem item) async {
    mediaItem.add(item);
    await _player.setAudioSource(AudioSource.uri(uri, tag: item));
    await _player.setLoopMode(LoopMode.off);
    await play();
  }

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

  PlaybackState _toPlaybackState(PlaybackEvent event) => PlaybackState(
    controls: [if (_player.playing) MediaControl.pause else MediaControl.play],
    systemActions: const {MediaAction.seek},
    androidCompactActionIndices: const [0],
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
