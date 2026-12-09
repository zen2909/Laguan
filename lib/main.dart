import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/player_handler.dart';
import 'library/album_art.dart';
import 'library/local_library.dart';
import 'sources/subsonic_client.dart';

late final PlayerHandler playerHandler;

String formatDuration(Duration d) {
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = await AudioSession.instance;
  // Music category: audio focus, pause on headset unplug, duck on calls.
  await session.configure(const AudioSessionConfiguration.music());
  playerHandler = await AudioService.init(
    builder: PlayerHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.github.zen2909.laguan.playback',
      androidNotificationChannelName: 'Playback',
      androidNotificationOngoing: true,
    ),
  );
  await playerHandler.restore();
  runApp(LaguanApp(player: playerHandler));
}

class LaguanApp extends StatelessWidget {
  const LaguanApp({super.key, required this.player});

  final PlayerHandler player;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF00695C);
    return MaterialApp(
      title: 'Laguan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: LibraryPage(player: player),
    );
  }
}

/// M1: local music from the device's MediaStore.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.player});

  final PlayerHandler player;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> with WidgetsBindingObserver {
  final _library = LocalLibrary();
  LibraryPermission _permission = LibraryPermission.denied;
  List<Track> _tracks = const [];
  String? _folder;
  String _query = '';
  TrackSort _sort = TrackSort.title;
  int? _year;
  String? _folderFilter;
  bool _loading = true;
  String? _playingId;
  StreamSubscription<MediaItem?>? _currentItem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentItem = widget.player.mediaItemStream.listen((item) {
      if (!mounted) return;
      setState(() => _playingId = item?.id);
    });
    _load();
  }

  @override
  void dispose() {
    _currentItem?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user may have granted access in the system settings.
    if (state == AppLifecycleState.resumed &&
        _permission != LibraryPermission.granted) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    if (!await _library.hasPermission()) {
      if (!mounted) return;
      setState(() {
        _permission = LibraryPermission.denied;
        _loading = false;
      });
      return;
    }
    final tracks = await _library.songs();
    final folder = await _library.folder();
    if (!mounted) return;
    setState(() {
      _permission = LibraryPermission.granted;
      _tracks = tracks;
      _folder = folder;
      _loading = false;
    });
  }

  Future<void> _request() async {
    final result = await _library.requestPermission();
    if (!mounted) return;
    if (result == LibraryPermission.granted) {
      await _load();
    } else {
      setState(() => _permission = result);
    }
  }

  Future<void> _pickFolder() async {
    final folder = await _library.pickFolder();
    if (!mounted) return;
    if (folder == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pick a folder on internal storage for now.'),
        ),
      );
      return;
    }
    if (folder.isEmpty) return;
    await _load();
  }

  Future<void> _clearFolder() async {
    await _library.clearFolder();
    await _load();
  }

  /// FR-04: narrow the list by tag year or containing folder.
  Future<void> _showFilters() async {
    var year = _year ?? 0;
    var folder = _folderFilter ?? '';
    final years = {
      for (final track in _tracks)
        if (track.year > 0) track.year,
    }.toList()..sort();
    final folders = {
      for (final track in _tracks)
        if (folderName(track.path).isNotEmpty) folderName(track.path),
    }.toList()..sort();
    final applied = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          final theme = Theme.of(context);
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Filter', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                Text('Year', style: theme.textTheme.labelLarge),
                DropdownButton<int>(
                  isExpanded: true,
                  value: year,
                  items: [
                    const DropdownMenuItem(value: 0, child: Text('All years')),
                    for (final value in years)
                      DropdownMenuItem(value: value, child: Text('$value')),
                  ],
                  onChanged: (value) => setSheetState(() => year = value ?? 0),
                ),
                const SizedBox(height: 8),
                Text('Folder', style: theme.textTheme.labelLarge),
                DropdownButton<String>(
                  isExpanded: true,
                  value: folder,
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('All folders'),
                    ),
                    for (final value in folders)
                      DropdownMenuItem(value: value, child: Text(value)),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => folder = value ?? ''),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setSheetState(() {
                        year = 0;
                        folder = '';
                      }),
                      child: const Text('Reset'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    if (applied != true || !mounted) return;
    setState(() {
      _year = year == 0 ? null : year;
      _folderFilter = folder.isEmpty ? null : folder;
    });
  }

  Future<void> _play(List<Track> tracks, int index) async {
    try {
      await widget.player.playQueue([
        for (final track in tracks)
          QueueEntry(
            uri: track.uri,
            item: MediaItem(
              id: track.id,
              title: track.title,
              artist: track.artistLabel,
              album: track.albumLabel,
              duration: track.duration,
              extras: {'albumId': track.albumId},
            ),
          ),
      ], index: index);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NowPlayingPage(player: widget.player),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Playback failed: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laguan'),
        actions: [
          PopupMenuButton<TrackSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => [
              for (final sort in TrackSort.values)
                CheckedPopupMenuItem(
                  value: sort,
                  checked: sort == _sort,
                  child: Text(
                    sort.name[0].toUpperCase() + sort.name.substring(1),
                  ),
                ),
            ],
          ),
          IconButton(
            tooltip: 'Filter',
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilters,
          ),
          PopupMenuButton<String>(
            tooltip: 'Music folder',
            icon: const Icon(Icons.folder_open),
            onSelected: (value) {
              if (value == 'pick') {
                _pickFolder();
              } else {
                _clearFolder();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'pick', child: Text('Choose folder')),
              PopupMenuItem(
                value: 'all',
                enabled: _folder != null,
                child: const Text('Use whole library'),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Server (spike)',
            icon: const Icon(Icons.dns),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SubsonicSpikePage(player: widget.player),
              ),
            ),
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_permission != LibraryPermission.granted) {
      final blocked = _permission == LibraryPermission.permanentlyDenied;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.library_music, size: 48),
              const SizedBox(height: 16),
              Text(
                blocked
                    ? 'Access is blocked. Enable music permission in the app settings.'
                    : 'Laguan needs access to the audio files on this device.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: blocked ? _library.openSettings : _request,
                child: Text(blocked ? 'Open settings' : 'Allow access'),
              ),
            ],
          ),
        ),
      );
    }
    if (_tracks.isEmpty) {
      return Center(
        child: Text(
          _folder == null
              ? 'No music found on this device.'
              : 'No music found in this folder.',
        ),
      );
    }
    final visible = refineTracks(
      _tracks,
      query: _query,
      sort: _sort,
      year: _year,
      folder: _folderFilter,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search title, artist or album',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            '${visible.length} songs - ${folderLabel(_folder)} - ${_sort.name}',
            style: theme.textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? Center(child: Text('No songs match "$_query".'))
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final track = visible[index];
                    return ListTile(
                      leading: track.id == _playingId
                          ? const Icon(Icons.graphic_eq)
                          : AlbumArt(id: track.id, albumId: track.albumId),
                      title: Text(track.title),
                      subtitle: Text(
                        '${track.artistLabel} - ${track.albumLabel}'
                        '${track.year > 0 ? ' (${track.year})' : ''}',
                      ),
                      trailing: Text(formatDuration(track.duration)),
                      onTap: () => _play(visible, index),
                    );
                  },
                ),
        ),
        MiniPlayer(player: widget.player),
      ],
    );
  }
}

/// Bottom bar with the current or restored track.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.player});

  final PlayerHandler player;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItemStream,
      builder: (context, snapshot) {
        final item = snapshot.data;
        if (item == null) return const SizedBox.shrink();
        return Material(
          color: theme.colorScheme.surfaceContainerHigh,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NowPlayingPage(player: player),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  AlbumArt(
                    id: item.id,
                    albumId: item.extras?['albumId'] as String? ?? '',
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${item.artist} - ${item.album}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  StreamBuilder<PlaybackState>(
                    stream: player.playbackState,
                    builder: (context, stateSnapshot) {
                      final playing = stateSnapshot.data?.playing ?? false;
                      return IconButton(
                        tooltip: playing ? 'Pause' : 'Play',
                        onPressed: playing ? player.pause : player.play,
                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// M1: full-screen player for the current queue.
class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({super.key, required this.player});

  final PlayerHandler player;

  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  double? _dragMs;
  Timer? _sleepTimer;
  DateTime? _sleepAt;

  @override
  void dispose() {
    _sleepTimer?.cancel();
    super.dispose();
  }

  void _setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    if (minutes == 0) {
      setState(() => _sleepAt = null);
      return;
    }
    final duration = Duration(minutes: minutes);
    setState(() => _sleepAt = DateTime.now().add(duration));
    _sleepTimer = Timer(duration, () {
      widget.player.pause();
      if (mounted) setState(() => _sleepAt = null);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Sleep timer set for $minutes minutes')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Now playing'),
        actions: [
          PopupMenuButton<int>(
            tooltip: 'Sleep timer',
            icon: Icon(
              _sleepAt == null ? Icons.bedtime_outlined : Icons.bedtime,
            ),
            onSelected: _setSleepTimer,
            itemBuilder: (context) => const [
              PopupMenuItem(value: 0, child: Text('Off')),
              PopupMenuItem(value: 15, child: Text('15 minutes')),
              PopupMenuItem(value: 30, child: Text('30 minutes')),
              PopupMenuItem(value: 60, child: Text('60 minutes')),
            ],
          ),
        ],
      ),
      body: StreamBuilder<MediaItem?>(
        stream: widget.player.mediaItemStream,
        builder: (context, itemSnapshot) {
          final item = itemSnapshot.data;
          return StreamBuilder<PlaybackState>(
            stream: widget.player.playbackState,
            builder: (context, stateSnapshot) {
              final state = stateSnapshot.data;
              final playing = state?.playing ?? false;
              final shuffle = state?.shuffleMode == AudioServiceShuffleMode.all;
              final repeat = state?.repeatMode ?? AudioServiceRepeatMode.none;
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Spacer(),
                    if (item == null)
                      const Icon(Icons.album, size: 120)
                    else
                      AlbumArt(
                        id: item.id,
                        albumId: item.extras?['albumId'] as String? ?? '',
                        size: 200,
                      ),
                    const SizedBox(height: 24),
                    Text(
                      item?.title ?? 'Nothing playing',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item == null ? '' : '${item.artist} - ${item.album}',
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    _seek(item),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          iconSize: 28,
                          tooltip: 'Shuffle',
                          color: shuffle ? theme.colorScheme.primary : null,
                          onPressed: () => widget.player.setShuffleMode(
                            shuffle
                                ? AudioServiceShuffleMode.none
                                : AudioServiceShuffleMode.all,
                          ),
                          icon: const Icon(Icons.shuffle),
                        ),
                        IconButton(
                          iconSize: 40,
                          tooltip: 'Previous',
                          onPressed: widget.player.hasPrevious
                              ? widget.player.skipToPrevious
                              : null,
                          icon: const Icon(Icons.skip_previous),
                        ),
                        IconButton(
                          iconSize: 72,
                          tooltip: playing ? 'Pause' : 'Play',
                          onPressed: playing
                              ? widget.player.pause
                              : widget.player.play,
                          icon: Icon(
                            playing
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_filled,
                          ),
                        ),
                        IconButton(
                          iconSize: 40,
                          tooltip: 'Next',
                          onPressed: widget.player.hasNext
                              ? widget.player.skipToNext
                              : null,
                          icon: const Icon(Icons.skip_next),
                        ),
                        IconButton(
                          iconSize: 28,
                          tooltip: 'Repeat',
                          color: repeat == AudioServiceRepeatMode.none
                              ? null
                              : theme.colorScheme.primary,
                          onPressed: () => widget.player.setRepeatMode(
                            nextRepeatMode(repeat),
                          ),
                          icon: Icon(
                            repeat == AudioServiceRepeatMode.one
                                ? Icons.repeat_one
                                : Icons.repeat,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _seek(MediaItem? item) {
    final totalMs = (item?.duration ?? Duration.zero).inMilliseconds.toDouble();
    return StreamBuilder<Duration>(
      stream: widget.player.positionStream,
      builder: (context, snapshot) {
        final positionMs = (snapshot.data ?? Duration.zero).inMilliseconds
            .toDouble();
        final value = (_dragMs ?? positionMs).clamp(0.0, totalMs);
        return Column(
          children: [
            Slider(
              value: totalMs <= 0 ? 0 : value,
              max: totalMs <= 0 ? 1 : totalMs,
              onChanged: totalMs <= 0
                  ? null
                  : (drag) => setState(() => _dragMs = drag),
              onChangeEnd: totalMs <= 0
                  ? null
                  : (drag) {
                      widget.player.seek(Duration(milliseconds: drag.round()));
                      setState(() => _dragMs = null);
                    },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDuration(Duration(milliseconds: value.round()))),
                Text(formatDuration(Duration(milliseconds: totalMs.round()))),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// M0 spike B: connect to a Subsonic server, browse songs, stream one.
class SubsonicSpikePage extends StatefulWidget {
  const SubsonicSpikePage({super.key, required this.player});

  final PlayerHandler player;

  @override
  State<SubsonicSpikePage> createState() => _SubsonicSpikePageState();
}

class _SubsonicSpikePageState extends State<SubsonicSpikePage> {
  // Prefilled for the local Navidrome used by the spike (see adb reverse note).
  final _server = TextEditingController(text: 'http://127.0.0.1:4533');
  final _username = TextEditingController(text: 'admin');
  final _password = TextEditingController(text: 'laguan123');

  SubsonicClient? _client;
  List<Song> _songs = const [];
  String _status = 'Not connected';
  bool _busy = false;

  @override
  void dispose() {
    _server.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final client = SubsonicClient(
      baseUrl: _server.text.trim(),
      username: _username.text.trim(),
      password: _password.text,
    );
    setState(() {
      _busy = true;
      _status = 'Connecting...';
      _songs = const [];
    });
    try {
      final version = await client.ping();
      final songs = await client.songs();
      if (!mounted) return;
      setState(() {
        _client = client;
        _songs = songs;
        _status = 'Navidrome $version, ${songs.length} songs';
      });
    } on SubsonicException catch (error) {
      if (!mounted) return;
      setState(() {
        _client = null;
        _status = error.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _play(Song song) async {
    final client = _client;
    if (client == null) return;
    try {
      await widget.player.playUri(
        client.streamUrl(song.id),
        MediaItem(
          id: song.id,
          title: song.title,
          artist: song.artist,
          album: song.album,
          duration: song.duration,
        ),
      );
      if (!mounted) return;
      setState(() => _status = 'Playing ${song.title}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = 'Playback failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Laguan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Subsonic spike', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            controller: _server,
            decoration: const InputDecoration(
              labelText: 'Server URL',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _username,
            decoration: const InputDecoration(
              labelText: 'Username',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _connect,
            child: Text(_busy ? 'Connecting...' : 'Connect'),
          ),
          const SizedBox(height: 12),
          Text(_status, style: theme.textTheme.bodyMedium),
          const Divider(height: 32),
          for (final song in _songs)
            ListTile(
              leading: const Icon(Icons.audiotrack),
              title: Text(song.title),
              subtitle: Text('${song.artist} - ${song.album}'),
              trailing: Text(formatDuration(song.duration)),
              onTap: () => _play(song),
            ),
        ],
      ),
    );
  }
}
