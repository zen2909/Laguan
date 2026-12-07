import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/player_handler.dart';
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
      home: SubsonicSpikePage(player: player),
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
