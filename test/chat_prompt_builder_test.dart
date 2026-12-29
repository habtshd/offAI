import 'package:flutter_test/flutter_test.dart';
import 'package:offai/features/chat/application/chat_prompt_builder.dart';

void main() {
  group('ChatPromptBuilder', () {
    test('includes recent turns in Qwen ChatML format', () {
      final prompt = ChatPromptBuilder.build([
        {'role': 'user', 'content': 'Hello'},
        {'role': 'assistant', 'content': 'Hi there'},
        {'role': 'user', 'content': 'How are you?'},
      ]);
      expect(prompt, contains('<|im_start|>user\nHello<|im_end|>'));
      expect(prompt, contains('<|im_start|>assistant\nHi there<|im_end|>'));
      expect(
        prompt,
        endsWith('<|im_start|>assistant\n<think>\n\n</think>\n\n'),
      );
    });

    test('keeps only the newest messages when message limit is reached', () {
      final prompt = ChatPromptBuilder.build([
        {'role': 'user', 'content': 'old question'},
        {'role': 'assistant', 'content': 'old answer'},
        {'role': 'user', 'content': 'new question'},
      ], maxMessages: 2);
      expect(prompt, isNot(contains('old question')));
      expect(prompt, contains('old answer'));
      expect(prompt, contains('new question'));
    });

    test('bounds conversation text by character budget', () {
      final prompt = ChatPromptBuilder.build([
        {'role': 'user', 'content': 'x' * 1000},
        {'role': 'assistant', 'content': 'y' * 1000},
        {'role': 'user', 'content': 'z' * 1000},
      ], maxCharacters: 300);
      const suffix = ChatPromptBuilder.assistantPrefix;
      expect(prompt.substring(0, prompt.length - suffix.length).length,
          lessThanOrEqualTo(300));
    });

    test('gives Amharic text a smaller character budget', () {
      final prompt = ChatPromptBuilder.build([
        {'role': 'user', 'content': 'ሀ' * 3000},
      ]);
      final letters = 'ሀ'.allMatches(prompt).length;
      expect(letters, greaterThan(400));
      expect(letters, lessThanOrEqualTo(500));
    });

    test('rejects invalid limits', () {
      expect(() => ChatPromptBuilder.build([], maxCharacters: 0),
          throwsArgumentError);
      expect(() => ChatPromptBuilder.build([], maxMessages: 0),
          throwsArgumentError);
    });
  });
}
