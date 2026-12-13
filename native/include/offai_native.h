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

OFFAI_API OffAiEngine* offai_create(void);
OFFAI_API void offai_destroy(OffAiEngine* engine);
OFFAI_API int32_t offai_load_model(
    OffAiEngine* engine,
    const char* model_path,
    uint32_t context_size,
    int32_t threads);
OFFAI_API void offai_unload_model(OffAiEngine* engine);
OFFAI_API int32_t offai_is_model_loaded(const OffAiEngine* engine);
OFFAI_API const char* offai_get_last_error(const OffAiEngine* engine);

// Runs one prompt and writes UTF-8 output into output_buffer.
// Returns the number of bytes written, or -1 on failure.
// The output is always null-terminated when output_capacity is positive.
OFFAI_API int32_t offai_generate(
    OffAiEngine* engine,
    const char* prompt,
    int32_t max_tokens,
    char* output_buffer,
    int32_t output_capacity);

#ifdef __cplusplus
}
#endif
