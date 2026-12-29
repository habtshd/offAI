// Runs prompts through a real model and prints a Markdown report.
// Usage: offai_model_check MODEL.gguf PROMPTS.txt [threads]
#include "offai_native.h"

#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>

namespace {
const std::string kSystem =
    "<|turn>system\nAnswer briefly and clearly, in the language the user writes "
    "in.<turn|>\n";
void count_token(const char*, int32_t, void* data) { ++*static_cast<int*>(data); }
}

int main(int argc, char** argv) {
  if (argc < 3) { std::cerr << "Usage: model_check MODEL PROMPTS [threads]\n"; return 2; }
  std::ifstream prompts(argv[2]);
  if (!prompts) { std::cerr << "Could not open the prompts file.\n"; return 2; }
  OffAiEngine* engine = offai_create();
  if (!engine) return 2;
  if (offai_load_model(engine, argv[1], 2048, argc > 3 ? std::atoi(argv[3]) : 2) != 0) {
    std::cerr << offai_get_last_error(engine) << "\n";
    offai_destroy(engine);
    return 1;
  }
  int failures = 0, asked = 0, total_tokens = 0;
  double total_seconds = 0;
  std::string line;
  while (std::getline(prompts, line)) {
    if (line.empty() || line[0] == '#') continue;
    ++asked;
    // Keep in step with ChatPromptBuilder in the Flutter app.
    const std::string prompt = kSystem + "<|turn>user\n" + line +
        "<turn|>\n<|turn>model\n";
    std::vector<char> output(32768);
    int tokens = 0;
    const auto start = std::chrono::steady_clock::now();
    const int32_t written = offai_generate_stream(
        engine, prompt.c_str(), 512, output.data(),
        static_cast<int32_t>(output.size()), count_token, &tokens);
    const double seconds = std::chrono::duration<double>(
        std::chrono::steady_clock::now() - start).count();
    total_tokens += tokens; total_seconds += seconds;
    std::cout << "### " << line << "\n\n";
    if (written <= 0) {
      ++failures;
      std::cout << "FAILED: " << offai_get_last_error(engine) << "\n\n";
      continue;
    }
    std::cout << output.data() << "\n\n_" << tokens << " tokens, "
              << seconds << " s including reading the prompt_\n\n" << std::flush;
  }
  // A follow-up should read only the new text, not the whole conversation.
  std::string chat = kSystem;
  for (const char* turn : {"የኢትዮጵያ ዋና ከተማ ማን ናት?", "ስለ እሷ በአንድ ዓረፍተ ነገር ንገረኝ።"}) {
    chat += std::string("<|turn>user\n") + turn + "<turn|>\n<|turn>model\n";
    std::vector<char> output(32768);
    if (offai_generate(engine, chat.c_str(), 128, output.data(),
                       static_cast<int32_t>(output.size())) <= 0) ++failures;
    std::cout << "### Conversation: " << turn << "\n\n" << output.data() << "\n\n";
    chat += std::string(output.data()) + "<turn|>\n";
  }
  std::cout << "Total: " << total_tokens << " tokens in " << total_seconds << " s ("
            << total_tokens / total_seconds << " tokens/s). Runtime: "
            << offai_get_runtime_info(engine) << "\n";
  offai_destroy(engine);
  return failures || !asked ? 1 : 0;
}
