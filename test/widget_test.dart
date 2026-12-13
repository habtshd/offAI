import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offai/app/offai_app.dart';

void main() {
  testWidgets('shows the OffAI chat experience', (tester) async {
    await tester.pumpWidget(const OffAiApp(enableModelSetup: false));

    expect(find.text('OffAI'), findsOneWidget);
    expect(find.text('Your AI. On your device.'), findsOneWidget);
    expect(find.text('No model loaded'), findsOneWidget);
    expect(find.text('TRY ASKING'), findsOneWidget);
  });

  testWidgets('suggestion fills the message composer', (tester) async {
    await tester.pumpWidget(const OffAiApp(enableModelSetup: false));

    await tester.tap(find.text('Explain quantization simply'));
    await tester.pump();

    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.controller?.text, 'Explain quantization simply');
  });

  testWidgets('does not pretend to send without a local runtime',
      (tester) async {
    await tester.pumpWidget(const OffAiApp(enableModelSetup: false));

    await tester.enterText(find.byType(TextField), 'Hello OffAI');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();

    expect(
      find.text(
        'The local AI runtime is not connected yet. Your message has not been sent.',
      ),
      findsOneWidget,
    );
  });
}
