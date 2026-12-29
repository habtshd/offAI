import 'package:flutter/material.dart';
import '../../../core/engine/ai_engine.dart';
import '../application/chat_prompt_builder.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, this.modelLoaded = false, this.engine});

  final bool modelLoaded;
  final AiEngine? engine;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocusNode = FocusNode();
  final List<Map<String, String>> _messages = [];
  bool _generating = false;
  String? _speed;

  static const List<String> _suggestions = [
    'Explain quantization simply',
    'ለፈተና እንዴት ልዘጋጅ?',
    'ስለ ቡና አጭር አንቀጽ ጻፍልኝ።',
  ];

  @override
  void dispose() {
    _messageController.dispose();
    _messageFocusNode.dispose();
    super.dispose();
  }

  void _useSuggestion(String suggestion) {
    _messageController
      ..text = suggestion
      ..selection = TextSelection.collapsed(offset: suggestion.length);
    _messageFocusNode.requestFocus();
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _generating) return;
    if (widget.engine == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The local AI runtime is not connected yet. Your message has not been sent.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _messages.add({'role': 'user', 'content': message});
      _messages.add({'role': 'assistant', 'content': ''});
      _messageController.clear();
      _generating = true;
      _speed = null;
    });

    final prompt = ChatPromptBuilder.build(_messages);
    final response = StringBuffer();
    final timer = Stopwatch()..start();
    int? firstTokenMs;
    var tokens = 0;
    try {
      await for (final chunk in widget.engine!.generate(prompt, maxTokens: 512)) {
        firstTokenMs ??= timer.elapsedMilliseconds;
        tokens++;
        response.write(chunk);
        if (!mounted) return;
        setState(() {
          _messages.last['content'] = response.toString();
        });
      }
      if (!mounted) return;
      if (response.isEmpty) {
        setState(() => _messages.last['content'] = '(No text was generated.)');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.last['content'] = response.isEmpty
            ? 'Generation error: $error'
            : '${response.toString()}\n\n[Generation error: $error]';
      });
    } finally {
      final firstMs = firstTokenMs;
      if (mounted) {
        setState(() {
          _generating = false;
          if (firstMs != null) {
            _speed = _describeSpeed(tokens, firstMs, timer.elapsedMilliseconds);
          }
        });
      }
    }
  }

  String _describeSpeed(int tokens, int firstMs, int totalMs) {
    final writingSeconds = (totalMs - firstMs) / 1000;
    final rate = writingSeconds > 0 ? (tokens - 1) / writingSeconds : 0.0;
    return 'Started in ${(firstMs / 1000).toStringAsFixed(1)} s, '
        '${rate.toStringAsFixed(1)} tokens/s '
        '(${widget.engine?.runtimeInfo ?? ''})';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                Icons.memory_rounded,
                color: colors.onPrimaryContainer,
                size: 21,
              ),
            ),
            const SizedBox(width: 11),
            const Text('OffAI', style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Clear conversation',
            onPressed: _generating || _messages.isEmpty
                ? null
                : () => setState(() {
                    _messages.clear();
                    _speed = null;
                  }),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: Center(
              child: _StatusPill(label: 'Offline', color: colors.tertiary),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 34, 22, 24),
                children: [
                  const SizedBox(height: 28),
                  Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: Icon(Icons.auto_awesome_rounded, size: 37, color: colors.primary),
                    ),
                  ),
                  const SizedBox(height: 25),
                  Text(
                    'Your AI. On your device.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700, letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Private, local AI is the goal. Your conversations will stay on your phone.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant, height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 30),
                  _ModelStatusCard(
                    title: widget.engine?.isLoaded == true || widget.modelLoaded
                        ? 'Model loaded' : 'No model loaded',
                    description: widget.engine?.isLoaded == true
                        ? 'Gemma 4 E2B is running locally. Ask in Amharic or English.'
                        : 'The chat interface is ready for a local model.',
                  ),
                  const SizedBox(height: 18),
                  ..._messages.map((message) => _MessageBubble(
                    text: message['content']!,
                    isUser: message['role'] == 'user',
                  )),
                  if (_generating && _messages.isNotEmpty && _messages.last['content']!.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Row(children: [
                        SizedBox(width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                        SizedBox(width: 10), Text('OffAI is thinking…'),
                      ]),
                    ),
                  if (_speed != null)
                    Text(
                      _speed!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 28),
                  Text(
                    'TRY ASKING',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700, letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._suggestions.map((suggestion) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _SuggestionTile(
                      text: suggestion, onTap: () => _useSuggestion(suggestion),
                    ),
                  )),
                ],
              ),
            ),
            _Composer(
              controller: _messageController,
              focusNode: _messageFocusNode,
              onSend: _sendMessage,
              isGenerating: _generating,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.text, required this.isUser});
  final String text;
  final bool isUser;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 620),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(
          color: isUser ? colors.primaryContainer : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(17),
        ),
        child: SelectableText(text, style: TextStyle(
          color: isUser ? colors.onPrimaryContainer : colors.onSurface,
          height: 1.45,
        )),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 7),
          Text(label, style: TextStyle(
            color: color, fontSize: 12, fontWeight: FontWeight.w600,
          )),
        ]),
      ),
    );
  }
}

class _ModelStatusCard extends StatelessWidget {
  const _ModelStatusCard({required this.title, required this.description});
  final String title;
  final String description;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.memory_rounded, color: colors.onSurfaceVariant),
        const SizedBox(width: 13),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 5),
            Text(description, style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant, height: 1.45,
            )),
          ],
        )),
      ]),
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: Row(children: [
            Icon(Icons.arrow_outward_rounded, size: 17, color: colors.onSurfaceVariant),
            const SizedBox(width: 11),
            Expanded(child: Text(text)),
            Icon(Icons.add_rounded, size: 18, color: colors.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller, required this.focusNode,
    required this.onSend, required this.isGenerating,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final bool isGenerating;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(15, 7, 7, 7),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: TextField(
            controller: controller, focusNode: focusNode,
            minLines: 1, maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Message OffAI...', border: InputBorder.none, isDense: true,
            ),
          )),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: isGenerating ? null : onSend,
            tooltip: 'Send message',
            icon: isGenerating
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.arrow_upward_rounded),
          ),
        ]),
      ),
    );
  }
}
