#include "offai_native.h"
#include "llama.h"
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <new>
#include <string>
#include <thread>
#include <utility>
#include <vector>

#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <sys/statvfs.h>
#include <unistd.h>
#endif

struct OffAiEngine {
  llama_model* model = nullptr;
  llama_context* context = nullptr;
  std::string last_error;
  std::string runtime_info;
  // Tokens already held in the context, so a follow-up reads only new text.
  std::vector<llama_token> cached;
};
namespace {
void release_runtime(llama_context*& context, llama_model*& model) {
  if (context) { llama_free(context); context = nullptr; }
  if (model) { llama_model_free(model); model = nullptr; }
}

// Counts the fast cores. Slow cores hold the others back when they share work.
int32_t recommended_threads() {
  std::vector<long> speeds;
  for (int cpu = 0; cpu < 32; ++cpu) {
    std::ifstream file("/sys/devices/system/cpu/cpu" + std::to_string(cpu) +
                       "/cpufreq/cpuinfo_max_freq");
    long khz = 0;
    if (file >> khz && khz > 0) speeds.push_back(khz);
  }
  int32_t fast = 0;
  if (!speeds.empty()) {
    const long slowest = *std::min_element(speeds.begin(), speeds.end());
    for (const long khz : speeds) {
      if (khz > slowest || khz >= 2100000) ++fast;
    }
  }
  if (fast == 0) fast = static_cast<int32_t>(std::thread::hardware_concurrency() / 2);
  return std::max(2, std::min(fast, 6));
}

double total_memory_gb() {
#if defined(_WIN32)
  return 0;
#else
  return static_cast<double>(sysconf(_SC_PHYS_PAGES)) *
         static_cast<double>(sysconf(_SC_PAGESIZE)) / (1024.0 * 1024.0 * 1024.0);
#endif
}

const char* build_name() {
#if defined(__ARM_FEATURE_MATMUL_INT8)
  return "i8mm";
#elif defined(__ARM_FEATURE_DOTPROD)
  return "dotprod";
#else
  return "basic";
#endif
}
}
extern "C" {
OffAiEngine* offai_create(void) { return new (std::nothrow) OffAiEngine(); }
void offai_destroy(OffAiEngine* engine) {
  if (!engine) return;
  release_runtime(engine->context, engine->model);
  delete engine;
}
int64_t offai_get_available_storage_bytes(const char* path) {
  if (!path || !path[0]) return -1;
#if defined(_WIN32)
  ULARGE_INTEGER available;
  if (!GetDiskFreeSpaceExA(path, &available, nullptr, nullptr)) return -1;
  if (available.QuadPart > static_cast<ULONGLONG>(INT64_MAX)) return INT64_MAX;
  return static_cast<int64_t>(available.QuadPart);
#else
  struct statvfs info {};
  if (statvfs(path, &info) != 0) return -1;
  const uint64_t available = static_cast<uint64_t>(info.f_bavail) *
                             static_cast<uint64_t>(info.f_frsize);
  if (available > static_cast<uint64_t>(INT64_MAX)) return INT64_MAX;
  return static_cast<int64_t>(available);
#endif
}
int32_t offai_load_model(OffAiEngine* engine, const char* model_path,
                         uint32_t context_size, int32_t threads) {
  if (!engine) return -1;
  engine->last_error.clear();
  if (!model_path || !model_path[0]) {
    engine->last_error = "A valid GGUF model path is required."; return -1;
  }
  llama_model_params mp = llama_model_default_params();
  mp.n_gpu_layers = 0;
  // Rearranging weights is faster but needs a second copy in memory, which the
  // system cannot drop when a small phone runs short.
  const double memory_gb = total_memory_gb();
  mp.use_extra_bufts = memory_gb == 0 || memory_gb >= 7.0;
  llama_model* model = llama_model_load_from_file(model_path, mp);
  if (!model) { engine->last_error = "llama.cpp could not load the model file."; return -1; }
  llama_context_params cp = llama_context_default_params();
  cp.n_ctx = std::max<uint32_t>(context_size, 128);
  cp.n_batch = std::min<uint32_t>(cp.n_ctx, 128);
  const int32_t safe_threads = threads > 0 ? std::min(threads, 8) : recommended_threads();
  cp.n_threads = safe_threads;
  cp.n_threads_batch = safe_threads;
  llama_context* context = llama_init_from_model(model, cp);
  if (!context) {
    llama_model_free(model);
    engine->last_error = "llama.cpp could not create the inference context.";
    return -1;
  }
  release_runtime(engine->context, engine->model);
  engine->model = model; engine->context = context;
  engine->cached.clear();
  char info[96];
  std::snprintf(info, sizeof(info), "%s, %d threads, %.1f GB RAM", build_name(),
                static_cast<int>(safe_threads), memory_gb);
  engine->runtime_info = info;
  return 0;
}
int32_t offai_generate_stream(OffAiEngine* engine, const char* prompt,
                              int32_t max_tokens, char* output, int32_t capacity,
                              offai_token_callback callback, void* user_data) {
  if (output && capacity > 0) output[0] = '\0';
  if (!engine || !engine->model || !engine->context) return -1;
  engine->last_error.clear();
  if (!prompt || !prompt[0] || !output || capacity < 2) {
    engine->last_error = "Prompt and a valid output buffer are required."; return -1;
  }
  if (max_tokens < 1 || max_tokens > 1024) {
    engine->last_error = "max_tokens must be between 1 and 1024."; return -1;
  }
  const llama_vocab* vocab = llama_model_get_vocab(engine->model);
  const int32_t prompt_len = static_cast<int32_t>(std::strlen(prompt));
  std::vector<llama_token> tokens(std::max<int32_t>(prompt_len + 8, 32));
  int32_t n = llama_tokenize(vocab, prompt, prompt_len, tokens.data(),
                             static_cast<int32_t>(tokens.size()), true, true);
  if (n < 0) {
    tokens.resize(static_cast<size_t>(-n));
    n = llama_tokenize(vocab, prompt, prompt_len, tokens.data(),
                       static_cast<int32_t>(tokens.size()), true, true);
  }
  if (n <= 0) { engine->last_error = "Could not tokenize the prompt."; return -1; }
  tokens.resize(static_cast<size_t>(n));
  if (static_cast<uint32_t>(n) + 1 >= llama_n_ctx(engine->context)) {
    engine->last_error = "Prompt is too long for the current context window."; return -1;
  }
  // Keep the part of the conversation that the context has already read.
  std::vector<llama_token> cached;
  cached.swap(engine->cached);
  int32_t reused = 0;
  while (reused < n - 1 && static_cast<size_t>(reused) < cached.size() &&
         cached[static_cast<size_t>(reused)] == tokens[static_cast<size_t>(reused)]) {
    ++reused;
  }
  llama_memory_t memory = llama_get_memory(engine->context);
  if (reused == 0 || !llama_memory_seq_rm(memory, 0, reused, -1)) {
    llama_memory_clear(memory, true);
    reused = 0;
  }
  const int32_t batch_size =
      std::max<int32_t>(static_cast<int32_t>(llama_n_batch(engine->context)), 1);
  llama_batch batch = llama_batch_init(batch_size, 0, 1);
  if (!batch.token || !batch.pos || !batch.n_seq_id ||
      !batch.seq_id || !batch.logits) {
    llama_batch_free(batch);
    engine->last_error = "Could not allocate an inference batch."; return -1;
  }
  // Read the prompt in chunks, which is much faster than one token at a time.
  for (int32_t start = reused; start < n; start += batch_size) {
    batch.n_tokens = std::min(batch_size, n - start);
    for (int32_t j = 0; j < batch.n_tokens; ++j) {
      batch.token[j] = tokens[static_cast<size_t>(start + j)];
      batch.pos[j] = start + j; batch.n_seq_id[j] = 1; batch.seq_id[j][0] = 0;
      batch.logits[j] = (start + j == n - 1);
    }
    if (llama_decode(engine->context, batch) != 0) {
      llama_batch_free(batch);
      engine->last_error = "llama.cpp failed while evaluating the prompt."; return -1;
    }
  }
  // The settings used in the Amharic comparison. A low temperature keeps
  // replies factual without the repetition that greedy decoding can cause.
  llama_sampler* sampler =
      llama_sampler_chain_init(llama_sampler_chain_default_params());
  if (!sampler) {
    llama_batch_free(batch);
    engine->last_error = "Could not create the token sampler."; return -1;
  }
  llama_sampler_chain_add(sampler, llama_sampler_init_top_k(40));
  llama_sampler_chain_add(sampler, llama_sampler_init_top_p(0.9f, 1));
  llama_sampler_chain_add(sampler, llama_sampler_init_temp(0.3f));
  llama_sampler_chain_add(sampler, llama_sampler_init_dist(LLAMA_DEFAULT_SEED));
  int32_t written = 0;
  int32_t status = 0;
  for (int32_t i = 0; i < max_tokens; ++i) {
    const llama_token token = llama_sampler_sample(sampler, engine->context, -1);
    if (llama_vocab_is_eog(vocab, token)) break;
    char piece[256];
    const int32_t size = llama_token_to_piece(vocab, token, piece, sizeof(piece), 0, false);
    if (size < 0) { engine->last_error = "Could not decode a generated token."; status = -1; break; }
    if (size > 0) {
      if (written + size >= capacity) {
        engine->last_error = "Generated response exceeded the output limit."; status = -1; break;
      }
      std::memcpy(output + written, piece, static_cast<size_t>(size));
      written += size; output[written] = '\0';
      if (callback) callback(piece, size, user_data);
    }
    // End the reply cleanly when the context window is full.
    if (static_cast<uint32_t>(n + i) >= llama_n_ctx(engine->context)) break;
    batch.n_tokens = 1; batch.token[0] = token;
    batch.pos[0] = n + i; batch.n_seq_id[0] = 1;
    batch.seq_id[0][0] = 0; batch.logits[0] = true;
    if (llama_decode(engine->context, batch) != 0) {
      engine->last_error = "llama.cpp failed during token generation."; status = -1; break;
    }
    tokens.push_back(token);
  }
  llama_sampler_free(sampler);
  llama_batch_free(batch);
  if (status == 0) engine->cached = std::move(tokens);
  return status < 0 ? -1 : written;
}
int32_t offai_generate(OffAiEngine* engine, const char* prompt,
                       int32_t max_tokens, char* output, int32_t capacity) {
  return offai_generate_stream(engine, prompt, max_tokens, output, capacity,
                               nullptr, nullptr);
}
void offai_unload_model(OffAiEngine* engine) {
  if (!engine) return;
  release_runtime(engine->context, engine->model);
  engine->cached.clear();
  engine->runtime_info.clear();
  engine->last_error.clear();
}
int32_t offai_is_model_loaded(const OffAiEngine* engine) {
  return engine && engine->model && engine->context ? 1 : 0;
}
const char* offai_get_runtime_info(const OffAiEngine* engine) {
  return engine ? engine->runtime_info.c_str() : "";
}
const char* offai_get_last_error(const OffAiEngine* engine) {
  return engine ? engine->last_error.c_str() : "Invalid OffAI engine handle.";
}
}
