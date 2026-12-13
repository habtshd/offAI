/// Builds a bounded Qwen3 ChatML prompt from recent conversation messages.
class ChatPromptBuilder {
  ChatPromptBuilder._();

  /// Character count is an approximation of token usage, not an exact token count.
  static String build(
    List<Map<String, String>> messages, {
    int maxCharacters = 3000,
    int maxMessages = 8,
  }) {
    if (maxCharacters < 1) {
      throw ArgumentError.value(maxCharacters, 'maxCharacters');
    }
    if (maxMessages < 1) {
      throw ArgumentError.value(maxMessages, 'maxMessages');
    }

    final selected = <Map<String, String>>[];
    var remaining = maxCharacters;

    for (final message in messages.reversed) {
      if (selected.length >= maxMessages || remaining <= 0) break;
      final role = message['role'];
      final content = message['content'];
      if ((role != 'user' && role != 'assistant') ||
          content == null ||
          content.isEmpty) {
        continue;
      }

      final prefix = '<|im_start|>$role\\n';
      const suffix = '<|im_end|>\\n';
      final overhead = prefix.length + suffix.length;
      if (remaining <= overhead) break;

      final available = remaining - overhead;
      final boundedContent = content.length > available
          ? content.substring(content.length - available)
          : content;
      selected.add({'role': role!, 'content': boundedContent});
      remaining -= prefix.length + boundedContent.length + suffix.length;
    }

    final prompt = StringBuffer();
    for (final message in selected.reversed) {
      prompt
        ..write('<|im_start|>${message['role']}\\n')
        ..write(message['content'])
        ..write('<|im_end|>\\n');
    }
    prompt.write('<|im_start|>assistant\\n');
    return prompt.toString();
  }
}
