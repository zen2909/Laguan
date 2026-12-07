import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/player_handler.dart';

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
  await playerHandler.loadSpikeTone();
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
      home: HomePage(player: player),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.player});

  final PlayerHandler player;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laguan')),
      body: SpikeScreen(
        playbackState: player.playbackState,
        position: AudioService.position,
        onToggle: () =>
            player.playbackState.value.playing ? player.pause() : player.play(),
      ),
    );
  }
}

/// Spike A surface: play/pause plus elapsed time, wired to any playback source.
class SpikeScreen extends StatelessWidget {
  const SpikeScreen({
    super.key,
    required this.playbackState,
    required this.position,
    required this.onToggle,
  });

  final Stream<PlaybackState> playbackState;
  final Stream<Duration> position;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.graphic_eq, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('M0 spike A', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Background audio, lock screen, Bluetooth and call handling.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            StreamBuilder<PlaybackState>(
              stream: playbackState,
              builder: (context, snapshot) {
                final playing = snapshot.data?.playing ?? false;
                return IconButton.filled(
                  iconSize: 56,
                  tooltip: playing ? 'Pause' : 'Play',
                  onPressed: onToggle,
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                );
              },
            ),
            const SizedBox(height: 8),
            StreamBuilder<Duration>(
              stream: position,
              builder: (context, snapshot) =>
                  Text(_format(snapshot.data ?? Duration.zero)),
            ),
          ],
        ),
      ),
    );
  }

  static String _format(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
