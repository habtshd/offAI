import 'package:flutter_test/flutter_test.dart';
import 'package:offai/app/offai_app.dart';

void main() {
  testWidgets('shows the OffAI application shell', (tester) async {
    await tester.pumpWidget(const OffAiApp());

    expect(find.text('OffAI'), findsOneWidget);
    expect(find.text('Your AI. On your device.'), findsOneWidget);
  });
}
