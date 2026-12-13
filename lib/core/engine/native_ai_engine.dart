import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'ai_engine.dart';

typedef _CreateNative = Pointer<Opaque> Function();
typedef _CreateDart = Pointer<Opaque> Function();

typedef _DestroyNative = Void Function(Pointer<Opaque>);
typedef _DestroyDart = void Function(Pointer<Opaque>);

typedef _LoadModelNative = Int32 Function(
  Pointer<Opaque>,
  Pointer<Utf8>,
  Uint32,
  Int32,
);
typedef _LoadModelDart = int Function(
  Pointer<Opaque>,
  Pointer<Utf8>,
  int,
  int,
);

typedef _UnloadNative = Void Function(Pointer<Opaque>);
typedef _UnloadDart = void Function(Pointer<Opaque>);

typedef _IsLoadedNative = Int32 Function(Pointer<Opaque>);
typedef _IsLoadedDart = int Function(Pointer<Opaque>);

typedef _GetErrorNative = Pointer<Utf8> Function(Pointer<Opaque>);
typedef _GetErrorDart = Pointer<Utf8> Function(Pointer<Opaque>);

/// llama.cpp engine accessed through OffAI's stable C ABI.
///
/// This first FFI milestone covers native engine and model lifecycle only.
/// Token generation will be added after the native generation API is ready.
class NativeAiEngine implements AiEngine {
  NativeAiEngine._(DynamicLibrary library)
      : _create = library.lookupFunction<_CreateNative, _CreateDart>(
          'offai_create',
        ),
        _destroy = library.lookupFunction<_DestroyNative, _DestroyDart>(
          'offai_destroy',
        ),
        _loadModel = library.lookupFunction<_LoadModelNative, _LoadModelDart>(
          'offai_load_model',
        ),
        _unload = library.lookupFunction<_UnloadNative, _UnloadDart>(
          'offai_unload_model',
        ),
        _isLoaded = library.lookupFunction<_IsLoadedNative, _IsLoadedDart>(
          'offai_is_model_loaded',
        ),
        _getError = library.lookupFunction<_GetErrorNative, _GetErrorDart>(
          'offai_get_last_error',
        ) {
    _handle = _create();
    if (_handle == nullptr) {
      throw StateError('Could not create the OffAI native engine.');
    }
  }

  factory NativeAiEngine.open() {
    if (!Platform.isAndroid) {
      throw UnsupportedError('The native OffAI engine currently targets Android.');
    }

    return NativeAiEngine._(DynamicLibrary.open('liboffai_native.so'));
  }

  final _CreateDart _create;
  final _DestroyDart _destroy;
  final _LoadModelDart _loadModel;
  final _UnloadDart _unload;
  final _IsLoadedDart _isLoaded;
  final _GetErrorDart _getError;

  late final Pointer<Opaque> _handle;
  bool _disposed = false;

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError('The OffAI native engine has already been disposed.');
    }
  }

  @override
  bool get isLoaded {
    _ensureNotDisposed();
    return _isLoaded(_handle) == 1;
  }

  @override
  Future<void> loadModel(String modelPath) async {
    _ensureNotDisposed();

    if (modelPath.trim().isEmpty) {
      throw ArgumentError.value(modelPath, 'modelPath', 'Path cannot be empty.');
    }

    final nativePath = modelPath.toNativeUtf8(allocator: malloc);
    try {
      final result = _loadModel(_handle, nativePath, 512, 2);
      if (result != 0) {
        throw StateError(_readLastError());
      }
    } finally {
      malloc.free(nativePath);
    }
  }

  @override
  Stream<String> generate(String prompt) async* {
    _ensureNotDisposed();
    if (!isLoaded) {
      throw StateError('Load a GGUF model before generating a response.');
    }
    throw UnsupportedError(
      'Token generation is not available in this FFI milestone yet.',
    );
  }

  @override
  Future<void> unloadModel() async {
    _ensureNotDisposed();
    _unload(_handle);
  }

  /// Releases the native handle. Call this when the engine is no longer used.
  void dispose() {
    if (_disposed) return;
    _destroy(_handle);
    _disposed = true;
  }

  String _readLastError() {
    final errorPointer = _getError(_handle);
    if (errorPointer == nullptr) return 'Unknown native inference error.';
    return errorPointer.toDartString();
  }
}
