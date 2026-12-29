import 'default_model_downloader.dart';

/// OffAI's preselected model, chosen for its Amharic replies. See
/// docs/amharic-check/results.md for the comparison.
///
/// The URL is pinned to one revision. The SHA-256 and exact byte count come
/// from the publisher's file manifest, so a changed file fails verification.
final DefaultModelDownloadSpec offAiDefaultModel =
    DefaultModelDownloadSpec(
  id: 'gemma-4-e2b-it-qat-q4',
  name: 'Gemma 4 E2B',
  uri: Uri.parse(
    'https://huggingface.co/unsloth/gemma-4-E2B-it-qat-GGUF/resolve/66a399f68ddd113b06dff02fca9523e55465d11d/gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf',
  ),
  fileName: 'gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf',
  expectedBytes: 2620370976,
  sha256: 'e531007218dfab990486a5de7676a6932d6ea8dea233d1f698d7c21cf8a16889',
  architecture: 'gemma4',
  quantization: 'UD-Q4_K_XL',
  contextLength: 2048,
);
