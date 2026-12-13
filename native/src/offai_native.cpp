#include "offai_native.h"

#include "llama.h"

#include <algorithm>
#include <cstdint>
#include <new>
#include <string>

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

  // Build the replacement runtime first. A failed load does not discard the
  // model that is already active in this engine.
  llama_model_params model_params = llama_model_default_params();
  model_params.n_gpu_layers = 0;  // Portable CPU-first Android baseline.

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
