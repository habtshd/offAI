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
typedef void (*offai_token_callback)(const char* bytes, int32_t length,
                                     void* user_data);

OFFAI_API OffAiEngine* offai_create(void);
OFFAI_API void offai_destroy(OffAiEngine* engine);
OFFAI_API int64_t offai_get_available_storage_bytes(const char* path);
OFFAI_API int32_t offai_load_model(
    OffAiEngine* engine, const char* model_path,
    uint32_t context_size, int32_t threads);
OFFAI_API void offai_unload_model(OffAiEngine* engine);
OFFAI_API int32_t offai_is_model_loaded(const OffAiEngine* engine);
/* Describes the CPU build, thread count and device memory after loading. */
OFFAI_API const char* offai_get_runtime_info(const OffAiEngine* engine);
OFFAI_API const char* offai_get_last_error(const OffAiEngine* engine);
OFFAI_API int32_t offai_generate(
    OffAiEngine* engine, const char* prompt, int32_t max_tokens,
    char* output_buffer, int32_t output_capacity);
OFFAI_API int32_t offai_generate_stream(
    OffAiEngine* engine, const char* prompt, int32_t max_tokens,
    char* output_buffer, int32_t output_capacity,
    offai_token_callback callback, void* user_data);

#ifdef __cplusplus
}
#endif
