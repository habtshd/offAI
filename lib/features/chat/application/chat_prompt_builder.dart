/// Builds a bounded Qwen3 ChatML prompt from recent conversation messages.
class ChatPromptBuilder {
  ChatPromptBuilder._();

  /// Budget units charged for each non-ASCII UTF-16 unit. Scripts such as
  /// Ethiopic can take up to three tokens per letter, while English averages
  /// about four letters per token.
  static const int _nonAsciiCost = 6;

  /// An empty think block turns off Qwen3's reasoning output, which would
  /// otherwise use up the short reply limit.
  static const String assistantPrefix =
      '<|im_start|>assistant\n<think>\n\n</think>\n\n';

  static int _cost(int codeUnit) => codeUnit < 128 ? 1 : _nonAsciiCost;

  /// Returns the longest ending of [text] that fits in [budget].
  static String _tailWithin(String text, int budget) {
    var used = 0;
    var start = text.length;
    while (start > 0) {
      final next = used + _cost(text.codeUnitAt(start - 1));
      if (next > budget) break;
      used = next;
      start--;
    }
    // Do not begin with the second half of a surrogate pair.
    if (start > 0 &&
        start < text.length &&
        (text.codeUnitAt(start) & 0xFC00) == 0xDC00) {
      start++;
    }
    return text.substring(start);
  }

  /// [maxCharacters] counts ASCII characters; other characters cost more. This
  /// approximates token usage and is not an exact token count.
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

      final prefix = '<|im_start|>$role\n';
      const suffix = '<|im_end|>\n';
      final overhead = prefix.length + suffix.length;
      if (remaining <= overhead) break;

      final available = remaining - overhead;
      final boundedContent = _tailWithin(content, available);
      if (boundedContent.isEmpty) break;
      selected.add({'role': role!, 'content': boundedContent});
      remaining -= overhead +
          boundedContent.codeUnits.fold<int>(0, (sum, unit) => sum + _cost(unit));
    }

    final prompt = StringBuffer();
    for (final message in selected.reversed) {
      prompt
        ..write('<|im_start|>${message['role']}\n')
        ..write(message['content'])
        ..write('<|im_end|>\n');
    }
    prompt.write(assistantPrefix);
    return prompt.toString();
  }
}
