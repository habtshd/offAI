cmake_minimum_required(VERSION 3.22.1)

project(offai_native LANGUAGES C CXX)

include(CTest)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/llama.cpp/CMakeLists.txt")
  message(FATAL_ERROR
    "llama.cpp source not found. Clone https://github.com/ggml-org/llama.cpp "
    "into native/llama.cpp. See native/README.md.")
endif()

set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(GGML_LLAMAFILE OFF CACHE BOOL "" FORCE)
set(LLAMA_OPENSSL OFF CACHE BOOL "" FORCE)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

add_subdirectory(llama.cpp EXCLUDE_FROM_ALL)

add_library(offai_native SHARED src/offai_native.cpp)
target_include_directories(offai_native PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/include)
target_link_libraries(offai_native PRIVATE llama)
target_compile_features(offai_native PRIVATE cxx_std_17)
# Android packages one library per CPU level; see native_library_name.dart.
set(OFFAI_LIBRARY_SUFFIX "" CACHE STRING "Suffix for the library file name")
set_target_properties(offai_native PROPERTIES
  OUTPUT_NAME "offai_native${OFFAI_LIBRARY_SUFFIX}")
if(GGML_CPU_ARM_ARCH)
  target_compile_options(offai_native PRIVATE "-march=${GGML_CPU_ARM_ARCH}")
endif()
set_target_properties(offai_native PROPERTIES
  CXX_VISIBILITY_PRESET hidden
  VISIBILITY_INLINES_HIDDEN YES
)

if(BUILD_TESTING AND NOT ANDROID)
  add_executable(offai_native_smoke_test tests/native_smoke_test.cpp)
  target_link_libraries(offai_native_smoke_test PRIVATE offai_native)
  target_compile_features(offai_native_smoke_test PRIVATE cxx_std_17)
  add_test(NAME offai_native_smoke_test COMMAND offai_native_smoke_test)

  # Needs a real GGUF model, so it is run by hand or by the model-check workflow.
  add_executable(offai_model_check tests/model_check.cpp)
  target_link_libraries(offai_model_check PRIVATE offai_native)
  target_compile_features(offai_model_check PRIVATE cxx_std_17)
endif()
