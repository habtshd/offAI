import 'package:flutter_test/flutter_test.dart';
import 'package:offai/core/models/default_model_config.dart';

void main() {
  group('OffAI default model', () {
    test('uses the selected Qwen3 1.7B Q4_K_M artifact', () {
      expect(offAiDefaultModel.id, 'qwen3-1.7b-q4-k-m');
      expect(offAiDefaultModel.name, 'Qwen3 1.7B Q4_K_M');
      expect(offAiDefaultModel.fileName, 'Qwen3-1.7B-Q4_K_M.gguf');
      expect(offAiDefaultModel.expectedBytes, 1282439552);
      expect(offAiDefaultModel.architecture, 'qwen3');
      expect(offAiDefaultModel.parameterCount, 2030000000);
      expect(offAiDefaultModel.quantization, 'Q4_K_M');
      expect(offAiDefaultModel.contextLength, 2048);
      expect(
        offAiDefaultModel.uri.toString(),
        'https://huggingface.co/tauqir02/Qwen3-1.7B-GGUF/resolve/main/'
        'Qwen3-1.7B-Q4_K_M.gguf',
      );
    });

    test('has a valid HTTPS download manifest', () {
      expect(offAiDefaultModel.validate, returnsNormally);
    });
  });
}
