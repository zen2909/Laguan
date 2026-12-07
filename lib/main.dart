import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/player_handler.dart';
import 'library/local_library.dart';
import 'sources/subsonic_client.dart';

late final PlayerHandler playerHandler;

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
  bool _loading = true;
  String? _playingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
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
    if (!mounted) return;
    setState(() {
      _permission = LibraryPermission.granted;
      _tracks = tracks;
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

  Future<void> _play(Track track) async {
    try {
      await widget.player.playUri(
        track.uri,
        MediaItem(
          id: track.id,
          title: track.title,
          artist: track.artist,
          album: track.album,
          duration: track.duration,
        ),
      );
      if (!mounted) return;
      setState(() => _playingId = track.id);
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
      return const Center(child: Text('No music found on this device.'));
    }
    return ListView.builder(
      itemCount: _tracks.length,
      itemBuilder: (context, index) {
        final track = _tracks[index];
        return ListTile(
          leading: Icon(
            track.id == _playingId ? Icons.graphic_eq : Icons.audiotrack,
          ),
          title: Text(track.title),
          subtitle: Text('${track.artist} - ${track.album}'),
          trailing: Text(_format(track.duration)),
          onTap: () => _play(track),
        );
      },
    );
  }

  static String _format(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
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
              trailing: Text(_format(song.duration)),
              onTap: () => _play(song),
            ),
        ],
      ),
    );
  }

  static String _format(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
