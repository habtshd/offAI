import 'package:flutter/material.dart';

import '../features/chat/presentation/chat_page.dart';

/// Browser-only UI preview. Native inference runs in the Android app.
class OffAiApp extends StatelessWidget {
  const OffAiApp({super.key, this.enableModelSetup = true});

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
      home: const ChatPage(),
    );
  }
}
