import 'default_model_downloader.dart';

/// OffAI's preselected model for the first public mobile build.
///
/// The SHA-256 and exact byte count are taken from the model publisher's
/// published file manifest. A changed upstream file will fail verification.
final DefaultModelDownloadSpec offAiDefaultModel =
    DefaultModelDownloadSpec(
  id: 'qwen3-1.7b-q4-k-m',
  name: 'Qwen3 1.7B Q4_K_M',
  uri: Uri.parse(
    'https://huggingface.co/tauqir02/Qwen3-1.7B-GGUF/resolve/main/Qwen3-1.7B-Q4_K_M.gguf',
  ),
  fileName: 'Qwen3-1.7B-Q4_K_M.gguf',
  expectedBytes: 1282439552,
  sha256: 'b7a7dfc98e59b4ceb2abaa822c683ec9c2471ff4c54db7536eaa5008c38432af',
  architecture: 'qwen3',
  parameterCount: 2030000000,
  quantization: 'Q4_K_M',
  contextLength: 2048,
);
