import 'package:flutter_test/flutter_test.dart';
import 'package:laguan/main.dart';

void main() {
  testWidgets('renders the M0 home screen', (tester) async {
    await tester.pumpWidget(const LaguanApp());

    expect(find.text('Laguan'), findsOneWidget);
    expect(find.text('M0 scaffold'), findsOneWidget);
  });
}
