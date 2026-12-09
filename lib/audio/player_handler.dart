import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A playable entry: where the bytes come from plus what the UI and the
/// notification show.
class QueueEntry {
  const QueueEntry({required this.uri, required this.item});

  final Uri uri;
  final MediaItem item;
}

/// Saves the fields the mini player and notification need after a cold start.
Map<String, Object?> queueEntryToJson(QueueEntry entry) => {
  'uri': entry.uri.toString(),
  'id': entry.item.id,
  'title': entry.item.title,
  'artist': entry.item.artist,
  'album': entry.item.album,
  'durationMs': entry.item.duration?.inMilliseconds,
  'albumId': entry.item.extras?['albumId'],
};

/// Returns null for a saved entry that cannot be played back.
QueueEntry? queueEntryFromJson(Object? json) {
  if (json is! Map) return null;
  final rawUri = json['uri'];
  final id = json['id'] as String?;
  if (rawUri is! String || rawUri.isEmpty || id == null) return null;
  final uri = Uri.tryParse(rawUri);
  if (uri == null) return null;
  return QueueEntry(
    uri: uri,
    item: MediaItem(
      id: id,
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      album: json['album'] as String? ?? '',
      duration: Duration(
        milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0,
      ),
      extras: {'albumId': json['albumId'] as String? ?? ''},
    ),
  );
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
  SharedPreferences? _prefs;
  bool _restoring = false;
  bool _queueDirty = false;

  static const _queueKey = 'queue';
  static const _indexKey = 'queueIndex';
  static const _positionKey = 'queuePositionMs';

  PlayerHandler() {
    _player.playbackEventStream.map(_toPlaybackState).pipe(playbackState);
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) _player.pause();
    });
    _player.currentIndexStream.listen((index) {
      if (index == null || index >= _entries.length) return;
      mediaItem.add(_entries[index].item);
      unawaited(_save());
    });
    // A killed process never gets a last callback, so checkpoint while playing.
    // The timer lives as long as the process, so there is nothing to cancel.
    Timer.periodic(const Duration(seconds: 5), (_) {
      if (_player.playing) unawaited(_save());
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
    _queueDirty = true;
    queue.add([for (final entry in entries) entry.item]);
    await _player.setAudioSources([
      for (final entry in entries) AudioSource.uri(entry.uri, tag: entry.item),
    ], initialIndex: index);
    unawaited(_save());
    // play() completes only when playback stops, so do not block the caller.
    unawaited(play());
  }

  Future<void> playUri(Uri uri, MediaItem item) =>
      playQueue([QueueEntry(uri: uri, item: item)]);

  /// Swiping the app from recents stops playback and removes the notification.
  @override
  Future<void> onTaskRemoved() async {
    await _save();
    await _player.stop();
    await super.onTaskRemoved();
  }

  Future<SharedPreferences> _settings() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> _save() async {
    if (_entries.isEmpty || _restoring) return;
    final prefs = await _settings();
    try {
      // The queue only changes between tracks, so the big string is written
      // once instead of on every five second checkpoint.
      if (_queueDirty) {
        await prefs.setString(
          _queueKey,
          jsonEncode([for (final entry in _entries) queueEntryToJson(entry)]),
        );
        _queueDirty = false;
      }
      await prefs.setInt(_indexKey, _player.currentIndex ?? 0);
      await prefs.setInt(_positionKey, _player.position.inMilliseconds);
    } catch (error) {
      log('queue checkpoint failed: $error', name: 'laguan');
      _queueDirty = true;
    }
  }

  /// Puts the last queue back in a paused state after a cold start.
  Future<void> restore() async {
    final prefs = await _settings();
    final raw = prefs.getString(_queueKey);
    if (raw == null) return;
    final Object? saved;
    try {
      saved = jsonDecode(raw);
    } on FormatException {
      // A corrupt checkpoint must not stop the app from starting.
      return;
    }
    if (saved is! List) return;
    final entries = <QueueEntry>[
      for (final json in saved) ?queueEntryFromJson(json),
    ];
    if (entries.isEmpty) return;
    final index = (prefs.getInt(_indexKey) ?? 0)
        .clamp(0, entries.length - 1)
        .toInt();
    _restoring = true;
    _entries = entries;
    _queueDirty = false;
    queue.add([for (final entry in entries) entry.item]);
    try {
      await _player.setAudioSources(
        [
          for (final entry in entries)
            AudioSource.uri(entry.uri, tag: entry.item),
        ],
        initialIndex: index,
        initialPosition: Duration(
          milliseconds: prefs.getInt(_positionKey) ?? 0,
        ),
      );
      _publishState();
    } catch (error) {
      // One unreadable file must not erase the queue for the next launch.
      log('queue restore failed: $error', name: 'laguan');
    } finally {
      _restoring = false;
      mediaItem.add(entries[index].item);
    }
  }

  @override
  Future<void> play() {
    if (_player.audioSource == null && _entries.isNotEmpty) {
      return playQueue(_entries, index: _player.currentIndex ?? 0);
    }
    return _player.play();
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    await _save();
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
    unawaited(_save());
  }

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
