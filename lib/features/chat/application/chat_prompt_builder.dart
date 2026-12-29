/// Builds a bounded Gemma 4 chat prompt from recent conversation messages.
class ChatPromptBuilder {
  ChatPromptBuilder._();

  /// Budget units charged for each non-ASCII UTF-16 unit. Amharic uses about
  /// twice as many tokens per letter as English, so this leaves some room.
  static const int _nonAsciiCost = 3;

  /// Short replies matter because phones generate only a few tokens a second.
  static const String systemTurn = '<|turn>system\nAnswer briefly and clearly, '
      'in the language the user writes in.<turn|>\n';

  static const String assistantPrefix = '<|turn>model\n';

  static String _turnName(String role) =>
      role == 'assistant' ? 'model' : role;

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

      final prefix = '<|turn>${_turnName(role!)}\n';
      const suffix = '<turn|>\n';
      final overhead = prefix.length + suffix.length;
      if (remaining <= overhead) break;

      final available = remaining - overhead;
      final boundedContent = _tailWithin(content, available);
      if (boundedContent.isEmpty) break;
      selected.add({'role': role, 'content': boundedContent});
      remaining -= overhead +
          boundedContent.codeUnits.fold<int>(0, (sum, unit) => sum + _cost(unit));
    }

    final prompt = StringBuffer(systemTurn);
    for (final message in selected.reversed) {
      prompt
        ..write('<|turn>${_turnName(message['role']!)}\n')
        ..write(message['content'])
        ..write('<turn|>\n');
    }
    prompt.write(assistantPrefix);
    return prompt.toString();
  }
}
