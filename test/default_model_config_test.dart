import 'package:flutter_test/flutter_test.dart';
import 'package:offai/core/models/default_model_config.dart';

void main() {
  group('OffAI default model', () {
    test('uses the selected Gemma 4 E2B artifact', () {
      expect(offAiDefaultModel.id, 'gemma-4-e2b-it-qat-q4');
      expect(offAiDefaultModel.name, 'Gemma 4 E2B');
      expect(offAiDefaultModel.fileName, 'gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf');
      expect(offAiDefaultModel.expectedBytes, 2620370976);
      expect(offAiDefaultModel.architecture, 'gemma4');
      expect(offAiDefaultModel.contextLength, 2048);
      expect(
        offAiDefaultModel.uri.toString(),
        'https://huggingface.co/unsloth/gemma-4-E2B-it-qat-GGUF/resolve/'
        '66a399f68ddd113b06dff02fca9523e55465d11d/gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf',
      );
    });

    test('has a valid HTTPS download manifest', () {
      expect(offAiDefaultModel.validate, returnsNormally);
    });
  });
}
