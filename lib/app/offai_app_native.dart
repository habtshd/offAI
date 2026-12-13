import 'package:flutter/material.dart';

import '../features/chat/presentation/chat_page.dart';
import 'model_setup_page.dart';

class OffAiApp extends StatelessWidget {
  const OffAiApp({super.key, this.enableModelSetup = true});

  /// Disabled only by widget tests that exercise the chat presentation alone.
  final bool enableModelSetup;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OffAI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF536DFE),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: enableModelSetup ? const ModelSetupPage() : const ChatPage(),
    );
  }
}
