import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'ai_engine.dart';
import 'native_library_name.dart';

class NativeAiEngine implements AiEngine {
  NativeAiEngine._(
    this._isolate,
    this._commands,
    this._responses,
    this._responseSubscription,
  );
  final Isolate _isolate;
  final SendPort _commands;
  final ReceivePort _responses;
  final StreamSubscription<Object?> _responseSubscription;
  final Map<int, Completer<void>> _pending = {};
  final Map<int, Completer<int>> _pendingStorage = {};
  final Map<int, StreamController<List<int>>> _pendingStreams = {};
  int _nextRequestId = 0;
  bool _loaded = false;
  String _runtimeInfo = '';
  bool _disposed = false;

  static Future<NativeAiEngine> open() async {
    final responses = ReceivePort();
    final ready = Completer<SendPort>();
    NativeAiEngine? engine;
    final subscription = responses.listen((message) {
      if (message is Map && message['startupError'] is String) {
        if (!ready.isCompleted) {
          ready.completeError(StateError(message['startupError'] as String));
        }
        return;
      }
      if (message is SendPort && !ready.isCompleted) {
        ready.complete(message);
        return;
      }
      // ReceivePort is single-subscription: keep this original listener and
      // route all post-startup messages through it.
      engine?._handleResponse(message);
    });
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn<SendPort>(
        _nativeEngineWorker,
        responses.sendPort,
        errorsAreFatal: true,
      );
      final commands = await ready.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw TimeoutException(
          'The native inference worker did not start.',
        ),
      );
      engine = NativeAiEngine._(
        isolate,
        commands,
        responses,
        subscription,
      );
      return engine;
    } catch (_) {
      await subscription.cancel();
      responses.close();
      isolate?.kill(priority: Isolate.immediate);
      rethrow;
    }
  }

  void _handleResponse(Object? message) {
      if (message is! Map || message['id'] is! int) return;
      final id = message['id'] as int;

      if (message['storageBytes'] is int) {
        final completer = _pendingStorage.remove(id);
        if (completer != null && !completer.isCompleted) {
          completer.complete(message['storageBytes'] as int);
        }
        return;
      }

      if (message['chunk'] is List<int>) {
        final controller = _pendingStreams[id];
        if (controller != null && !controller.isClosed) {
          controller.add(List<int>.from(message['chunk'] as List<int>));
        }
        return;
      }

      if (message['done'] == true) {
        final controller = _pendingStreams.remove(id);
        if (controller == null || controller.isClosed) return;
        if (message['ok'] == true) {
          controller.close();
        } else {
          controller.addError(StateError(message['error']?.toString() ?? 'Generation failed.'));
          controller.close();
        }
        return;
      }

      final storageCompleter = _pendingStorage.remove(id);
      if (storageCompleter != null && !storageCompleter.isCompleted) {
        storageCompleter.completeError(StateError(message['error']?.toString() ?? 'Storage check failed.'));
        return;
      }
      final completer = _pending.remove(id);
      if (completer == null || completer.isCompleted) return;
      if (message['ok'] == true) {
        if (message['runtimeInfo'] is String) {
          _runtimeInfo = message['runtimeInfo'] as String;
        }
        completer.complete();
      } else {
        completer.completeError(
          StateError(message['error']?.toString() ?? 'Native worker failed.'),
        );
      }
  }

  Future<void> _request(String operation, [String? path, int? contextLength]) {
    if (_disposed) return Future.error(StateError('The engine has been disposed.'));
    final id = _nextRequestId++;
    final completer = Completer<void>();
    _pending[id] = completer;
    _commands.send({'id': id, 'operation': operation,
      if (path != null) 'path': path, if (contextLength != null) 'contextLength': contextLength});
    return completer.future;
  }

  Stream<List<int>> _requestGeneration(String prompt, int maxTokens) {
    if (_disposed) return Stream.error(StateError('The engine has been disposed.'));
    final id = _nextRequestId++;
    late final StreamController<List<int>> controller;
    controller = StreamController<List<int>>(
      onCancel: () {
        _pendingStreams.remove(id);
      },
    );
    _pendingStreams[id] = controller;
    _commands.send({'id': id, 'operation': 'generate', 'prompt': prompt, 'maxTokens': maxTokens});
    return controller.stream;
  }

  @override
  bool get isLoaded => _loaded;

  @override
  String get runtimeInfo => _runtimeInfo;

  @override
  Future<void> loadModel(String modelPath, {int contextLength = 512}) async {
    if (modelPath.trim().isEmpty) throw ArgumentError.value(modelPath, 'modelPath', 'Path cannot be empty.');
    if (contextLength < 128) throw ArgumentError.value(contextLength, 'contextLength');
    await _request('load', modelPath, contextLength);
    _loaded = true;
  }

  @override
  Stream<String> generate(String prompt, {int maxTokens = 256}) {
    if (_disposed) return Stream.error(StateError('The engine has been disposed.'));
    if (!_loaded) return Stream.error(StateError('Load a GGUF model before generating.'));
    if (prompt.trim().isEmpty) return Stream.error(ArgumentError('Prompt cannot be empty.'));
    if (maxTokens < 1 || maxTokens > 1024) {
      return Stream.error(ArgumentError.value(maxTokens, 'maxTokens'));
    }
    // A reply can stop partway through a multi-byte character (common in
    // Amharic), so an incomplete ending must not throw.
    return _requestGeneration(prompt, maxTokens)
        .transform(const Utf8Decoder(allowMalformed: true));
  }

  @override
  Future<int> getAvailableStorageBytes(String path) async {
    if (_disposed) throw StateError('The engine has been disposed.');
    final id = _nextRequestId++;
    final completer = Completer<int>();
    _pendingStorage[id] = completer;
    _commands.send({'id': id, 'operation': 'storage', 'path': path});
    return completer.future;
  }

  Future<void> unloadModel() async { await _request('unload'); _loaded = false; }

  Future<void> dispose() async {
    if (_disposed) return;
    try { await _request('dispose'); }
    finally {
      _disposed = true;
      await _responseSubscription.cancel();
      _responses.close();
      _isolate.kill(priority: Isolate.immediate);
      for (final completer in _pending.values) {
        if (!completer.isCompleted) completer.completeError(StateError('Native worker stopped.'));
      }
      for (final controller in _pendingStreams.values) {
        if (!controller.isClosed) {
          controller.addError(StateError('Native worker stopped.'));
          controller.close();
        }
      }
      for (final completer in _pendingStorage.values) {
        if (!completer.isCompleted) completer.completeError(StateError('Native worker stopped.'));
      }
      _pending.clear(); _pendingStorage.clear(); _pendingStreams.clear();
    }
  }
}

typedef _StorageNative = Int64 Function(Pointer<Utf8>);
typedef _StorageDart = int Function(Pointer<Utf8>);
typedef _CreateNative = Pointer<Opaque> Function();
typedef _CreateDart = Pointer<Opaque> Function();
typedef _DestroyNative = Void Function(Pointer<Opaque>);
typedef _DestroyDart = void Function(Pointer<Opaque>);
typedef _LoadNative = Int32 Function(Pointer<Opaque>, Pointer<Utf8>, Uint32, Int32);
typedef _LoadDart = int Function(Pointer<Opaque>, Pointer<Utf8>, int, int);
typedef _TokenCallbackNative = Void Function(Pointer<Uint8>, Int32, Pointer<Void>);
typedef _GenerateStreamNative = Int32 Function(
    Pointer<Opaque>, Pointer<Utf8>, Int32, Pointer<Utf8>, Int32,
    Pointer<NativeFunction<_TokenCallbackNative>>, Pointer<Void>);
typedef _GenerateStreamDart = int Function(
    Pointer<Opaque>, Pointer<Utf8>, int, Pointer<Utf8>, int,
    Pointer<NativeFunction<_TokenCallbackNative>>, Pointer<Void>);
typedef _UnloadNative = Void Function(Pointer<Opaque>);
typedef _UnloadDart = void Function(Pointer<Opaque>);
typedef _ErrorNative = Pointer<Utf8> Function(Pointer<Opaque>);
typedef _ErrorDart = Pointer<Utf8> Function(Pointer<Opaque>);

DynamicLibrary _openLibrary() {
  try {
    final cpuInfo = File('/proc/cpuinfo').readAsStringSync();
    return DynamicLibrary.open(nativeLibraryName(cpuInfo));
  } catch (_) {
    // The faster engines are optional; every build packages the basic one.
    return DynamicLibrary.open('liboffai_native.so');
  }
}

void _nativeEngineWorker(SendPort mainPort) {
  final commands = ReceivePort();
  Pointer<Opaque>? engine;
  try {
    final lib = _openLibrary();
    final create = lib.lookupFunction<_CreateNative, _CreateDart>('offai_create');
    final destroy = lib.lookupFunction<_DestroyNative, _DestroyDart>('offai_destroy');
    final getStorage = lib.lookupFunction<_StorageNative, _StorageDart>('offai_get_available_storage_bytes');
    final load = lib.lookupFunction<_LoadNative, _LoadDart>('offai_load_model');
    final generate = lib.lookupFunction<_GenerateStreamNative, _GenerateStreamDart>('offai_generate_stream');
    final unload = lib.lookupFunction<_UnloadNative, _UnloadDart>('offai_unload_model');
    final getInfo = lib.lookupFunction<_ErrorNative, _ErrorDart>('offai_get_runtime_info');
    final getError = lib.lookupFunction<_ErrorNative, _ErrorDart>('offai_get_last_error');
    engine = create();
    if (engine == nullptr) throw StateError('Could not create the OffAI native engine.');
    mainPort.send(commands.sendPort);
    commands.listen((message) {
      if (message is! Map || message['id'] is! int || message['operation'] is! String) return;
      final id = message['id'] as int;
      final operation = message['operation'] as String;
      try {
        switch (operation) {
          case 'load':
            final path = message['path']; final ctx = message['contextLength'];
            if (path is! String || path.isEmpty || ctx is! int || ctx < 128) throw ArgumentError('A valid model path and context length are required.');
            final p = path.toNativeUtf8(allocator: malloc);
            try {
              if (load(engine!, p, ctx, 0) != 0) {
                final error = getError(engine!);
                throw StateError(error == nullptr ? 'Native model loading failed.' : error.toDartString());
              }
            } finally { malloc.free(p); }
            mainPort.send({'id': id, 'ok': true, 'runtimeInfo': getInfo(engine!).toDartString()});
            break;
          case 'storage':
            final path = message['path'];
            if (path is! String || path.isEmpty) throw ArgumentError('A valid storage path is required.');
            final nativePath = path.toNativeUtf8(allocator: malloc);
            try {
              mainPort.send({'id': id, 'storageBytes': getStorage(nativePath)});
            } finally { malloc.free(nativePath); }
            break;
          case 'generate':
            final prompt = message['prompt']; final max = message['maxTokens'];
            if (prompt is! String || max is! int) throw ArgumentError('A prompt and token limit are required.');
            final nativePrompt = prompt.toNativeUtf8(allocator: malloc);
            final output = calloc<Uint8>(32768).cast<Utf8>();
            final callback = NativeCallable<_TokenCallbackNative>.isolateLocal(
              (Pointer<Uint8> bytes, int length, Pointer<Void> userData) {
                if (length > 0) {
                  final copied = Uint8List.fromList(bytes.asTypedList(length));
                  mainPort.send({'id': id, 'chunk': copied});
                }
              },
            );
            try {
              final count = generate(
                engine!, nativePrompt, max, output, 32768,
                callback.nativeFunction, nullptr,
              );
              if (count < 0) {
                final error = getError(engine!);
                throw StateError(error == nullptr ? 'Native generation failed.' : error.toDartString());
              }
              mainPort.send({'id': id, 'done': true, 'ok': true});
            } finally {
              callback.close();
              malloc.free(nativePrompt);
              calloc.free(output);
            }
            break;
          case 'unload':
            unload(engine!); mainPort.send({'id': id, 'ok': true}); break;
          case 'dispose':
            unload(engine!); destroy(engine!); engine = null;
            mainPort.send({'id': id, 'ok': true}); commands.close(); break;
          default: throw UnsupportedError('Unknown operation: $operation');
        }
      } catch (error) {
        mainPort.send({
          'id': id,
          if (operation == 'generate') 'done': true,
          'ok': false,
          'error': error.toString(),
        });
      }
    });
  } catch (error) {
    mainPort.send({'startupError': error.toString()}); commands.close();
  }
}
