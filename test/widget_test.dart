import 'package:audio_service/audio_service.dart';
import 'package:laguan/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows pause control and elapsed time while playing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SpikeScreen(
          playbackState: Stream.value(PlaybackState(playing: true)),
          position: Stream.value(const Duration(seconds: 65)),
          onToggle: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('M0 spike A'), findsOneWidget);
    expect(find.byIcon(Icons.pause), findsOneWidget);
    expect(find.text('01:05'), findsOneWidget);
  });
}
