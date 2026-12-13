#pragma once

#include <stdint.h>

#if defined(__GNUC__)
#define OFFAI_API __attribute__((visibility("default")))
#else
#define OFFAI_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OffAiEngine OffAiEngine;

// Creates an empty engine handle. Returns NULL if allocation fails.
OFFAI_API OffAiEngine* offai_create(void);

// Releases the model, context, and engine handle.
OFFAI_API void offai_destroy(OffAiEngine* engine);

// Loads a GGUF model from an absolute device path.
// context_size is clamped to a safe minimum; threads <= 0 uses a small default.
// Returns 0 on success and -1 on failure.
OFFAI_API int32_t offai_load_model(
    OffAiEngine* engine,
    const char* model_path,
    uint32_t context_size,
    int32_t threads);

// Unloads the current model and releases its context.
OFFAI_API void offai_unload_model(OffAiEngine* engine);

// Returns 1 when a model and context are ready, otherwise 0.
OFFAI_API int32_t offai_is_model_loaded(const OffAiEngine* engine);

// Returns the last error for this engine. The pointer remains valid until the
// next operation on this engine or until the engine is destroyed.
OFFAI_API const char* offai_get_last_error(const OffAiEngine* engine);

#ifdef __cplusplus
}
#endif
