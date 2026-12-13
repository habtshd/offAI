import 'package:flutter/material.dart';

import '../features/chat/presentation/chat_page.dart';

class OffAiApp extends StatelessWidget {
  const OffAiApp({super.key});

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
