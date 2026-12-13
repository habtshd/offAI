#include "offai_native.h"

#include "llama.h"

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <new>
#include <string>
#include <vector>

struct OffAiEngine {
  llama_model* model = nullptr;
  llama_context* context = nullptr;
  std::string last_error;
};

namespace {

void release_runtime(llama_context*& context, llama_model*& model) {
  if (context != nullptr) {
    llama_free(context);
    context = nullptr;
  }
  if (model != nullptr) {
    llama_model_free(model);
    model = nullptr;
  }
}

}  // namespace

extern "C" {

OffAiEngine* offai_create(void) {
  return new (std::nothrow) OffAiEngine();
}

void offai_destroy(OffAiEngine* engine) {
  if (engine == nullptr) return;
  release_runtime(engine->context, engine->model);
  delete engine;
}

int32_t offai_load_model(
    OffAiEngine* engine,
    const char* model_path,
    uint32_t context_size,
    int32_t threads) {
  if (engine == nullptr) return -1;
  engine->last_error.clear();

  if (model_path == nullptr || model_path[0] == '\0') {
    engine->last_error = "A valid GGUF model path is required.";
    return -1;
  }

  llama_model_params model_params = llama_model_default_params();
  model_params.n_gpu_layers = 0;
  llama_model* next_model =
      llama_model_load_from_file(model_path, model_params);
  if (next_model == nullptr) {
    engine->last_error = "llama.cpp could not load the model file.";
    return -1;
  }

  llama_context_params context_params = llama_context_default_params();
  context_params.n_ctx = std::max<uint32_t>(context_size, 128);
  context_params.n_batch = std::min<uint32_t>(context_params.n_ctx, 128);
  const int32_t safe_threads = threads > 0 ? std::min(threads, 8) : 2;
  context_params.n_threads = safe_threads;
  context_params.n_threads_batch = safe_threads;

  llama_context* next_context =
      llama_init_from_model(next_model, context_params);
  if (next_context == nullptr) {
    llama_model_free(next_model);
    engine->last_error = "llama.cpp could not create the inference context.";
    return -1;
  }

  release_runtime(engine->context, engine->model);
  engine->model = next_model;
  engine->context = next_context;
  return 0;
}

int32_t offai_generate(
    OffAiEngine* engine,
    const char* prompt,
    int32_t max_tokens,
    char* output_buffer,
    int32_t output_capacity) {
  if (output_buffer != nullptr && output_capacity > 0) output_buffer[0] = '\0';
  if (engine == nullptr || engine->model == nullptr || engine->context == nullptr) {
    return -1;
  }
  engine->last_error.clear();
  if (prompt == nullptr || prompt[0] == '\0' ||
      output_buffer == nullptr || output_capacity < 2) {
    engine->last_error = "Prompt and a valid output buffer are required.";
    return -1;
  }
  if (max_tokens < 1 || max_tokens > 1024) {
    engine->last_error = "max_tokens must be between 1 and 1024.";
    return -1;
  }

  const llama_vocab* vocab = llama_model_get_vocab(engine->model);
  const int32_t prompt_length = static_cast<int32_t>(std::strlen(prompt));
  std::vector<llama_token> tokens(
      std::max<int32_t>(prompt_length + 8, 32));
  int32_t token_count = llama_tokenize(
      vocab, prompt, prompt_length, tokens.data(),
      static_cast<int32_t>(tokens.size()), true, true);
  if (token_count < 0) {
    tokens.resize(static_cast<size_t>(-token_count));
    token_count = llama_tokenize(
        vocab, prompt, prompt_length, tokens.data(),
        static_cast<int32_t>(tokens.size()), true, true);
  }
  if (token_count <= 0) {
    engine->last_error = "Could not tokenize the prompt.";
    return -1;
  }
  tokens.resize(static_cast<size_t>(token_count));

  const uint32_t context_limit = llama_n_ctx(engine->context);
  if (static_cast<uint32_t>(token_count) + 1 >= context_limit) {
    engine->last_error = "Prompt is too long for the current context window.";
    return -1;
  }

  // Each call starts a fresh turn so old KV-cache entries cannot leak into
  // another prompt. Multi-turn conversation history is added in a later phase.
  llama_memory_clear(llama_get_memory(engine->context), true);

  llama_batch batch = llama_batch_init(1, 0, 1);
  if (batch.token == nullptr || batch.pos == nullptr ||
      batch.n_seq_id == nullptr || batch.seq_id == nullptr ||
      batch.logits == nullptr) {
    llama_batch_free(batch);
    engine->last_error = "Could not allocate an inference batch.";
    return -1;
  }

  int32_t result = 0;
  for (int32_t i = 0; i < token_count; ++i) {
    batch.n_tokens = 1;
    batch.token[0] = tokens[static_cast<size_t>(i)];
    batch.pos[0] = i;
    batch.n_seq_id[0] = 1;
    batch.seq_id[0][0] = 0;
    batch.logits[0] = (i == token_count - 1);
    result = llama_decode(engine->context, batch);
    if (result != 0) {
      engine->last_error = "llama.cpp failed while evaluating the prompt.";
      llama_batch_free(batch);
      return -1;
    }
  }

  llama_sampler* sampler = llama_sampler_init_greedy();
  if (sampler == nullptr) {
    llama_batch_free(batch);
    engine->last_error = "Could not create the token sampler.";
    return -1;
  }

  int32_t written = 0;
  for (int32_t generated = 0; generated < max_tokens; ++generated) {
    const llama_token token =
        llama_sampler_sample(sampler, engine->context, -1);
    if (llama_vocab_is_eog(vocab, token)) break;

    char piece[256];
    const int32_t piece_size =
        llama_token_to_piece(vocab, token, piece, sizeof(piece), 0, false);
    if (piece_size < 0) {
      engine->last_error = "Could not decode a generated token.";
      result = -1;
      break;
    }
    if (piece_size > 0) {
      if (written + piece_size >= output_capacity) {
        engine->last_error = "Generated response exceeded the output limit.";
        result = -1;
        break;
      }
      std::memcpy(output_buffer + written, piece,
                  static_cast<size_t>(piece_size));
      written += piece_size;
      output_buffer[written] = '\0';
    }

    batch.n_tokens = 1;
    batch.token[0] = token;
    batch.pos[0] = token_count + generated;
    batch.n_seq_id[0] = 1;
    batch.seq_id[0][0] = 0;
    batch.logits[0] = true;
    result = llama_decode(engine->context, batch);
    if (result != 0) {
      engine->last_error = "llama.cpp failed during token generation.";
      result = -1;
      break;
    }
  }

  llama_sampler_free(sampler);
  llama_batch_free(batch);
  if (result < 0) return -1;
  return written;
}

void offai_unload_model(OffAiEngine* engine) {
  if (engine == nullptr) return;
  release_runtime(engine->context, engine->model);
  engine->last_error.clear();
}

int32_t offai_is_model_loaded(const OffAiEngine* engine) {
  return engine != nullptr && engine->model != nullptr &&
                 engine->context != nullptr
             ? 1
             : 0;
}

const char* offai_get_last_error(const OffAiEngine* engine) {
  if (engine == nullptr) return "Invalid OffAI engine handle.";
  return engine->last_error.c_str();
}

}  // extern "C"
