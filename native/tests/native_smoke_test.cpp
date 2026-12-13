#include "offai_native.h"

#include <cstring>
#include <iostream>

int main() {
  if (offai_is_model_loaded(nullptr) != 0) return 1;
  if (offai_get_available_storage_bytes(nullptr) != -1) return 12;
  if (offai_get_available_storage_bytes(".") < 0) return 11;
  OffAiEngine* engine = offai_create();
  if (!engine) return 2;
  if (offai_is_model_loaded(engine) != 0) return 3;

  char output[32] = "not empty";
  if (offai_generate(engine, "Hello", 8, output,
                     static_cast<int32_t>(sizeof(output))) != -1) return 4;
  if (output[0] != '\0') return 5;

  if (offai_load_model(engine, "", 512, 2) != -1) return 6;
  if (std::strlen(offai_get_last_error(engine)) == 0) return 7;

  if (offai_load_model(engine, "/offai-test-model-does-not-exist.gguf",
                       512, 2) != -1) return 8;
  if (offai_is_model_loaded(engine) != 0) return 9;

  offai_unload_model(engine);
  if (offai_is_model_loaded(engine) != 0) return 10;
  offai_destroy(engine);
  offai_destroy(nullptr);
  std::cout << "OffAI native lifecycle smoke tests passed.\n";
  return 0;
}
