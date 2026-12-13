cmake_minimum_required(VERSION 3.22.1)

project(offai_native LANGUAGES C CXX)

# Keep llama.cpp as a separate dependency rather than copying it into this repo.
# Clone it into native/llama.cpp before configuring this project.
if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/llama.cpp/CMakeLists.txt")
  message(FATAL_ERROR
    "llama.cpp source not found. Clone https://github.com/ggml-org/llama.cpp "
    "into native/llama.cpp. See native/README.md.")
endif()

# Portable Android CPU build. ggml performs runtime CPU feature detection.
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(GGML_LLAMAFILE OFF CACHE BOOL "" FORCE)
set(LLAMA_OPENSSL OFF CACHE BOOL "" FORCE)

# Link llama.cpp and ggml into one distributable OffAI shared library.
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

add_subdirectory(llama.cpp EXCLUDE_FROM_ALL)

# Stable C ABI used by the Flutter/Dart FFI layer.
add_library(offai_native SHARED
  src/offai_native.cpp
)

target_include_directories(offai_native
  PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/include
)

target_link_libraries(offai_native
  PRIVATE llama
)

target_compile_features(offai_native PRIVATE cxx_std_17)
set_target_properties(offai_native PROPERTIES
  CXX_VISIBILITY_PRESET hidden
  VISIBILITY_INLINES_HIDDEN YES
)
