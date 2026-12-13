import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'ai_engine.dart';

/// Runs native model operations on a dedicated isolate.
class NativeAiEngine implements AiEngine {
  NativeAiEngine._(this._isolate, this._commands, this._responses);

  final Isolate _isolate;
  final SendPort _commands;
  final ReceivePort _responses;
  final Map<int, Completer<void>> _pending = {};
  final Map<int, Completer<String>> _pendingText = {};
  int _nextRequestId = 0;
  bool _loaded = false;
  bool _disposed = false;

  static Future<NativeAiEngine> open() async {
    final responses = ReceivePort();
    final ready = Completer<SendPort>();
    late final StreamSubscription<Object?> subscription;
    subscription = responses.listen((message) {
      if (message is Map && message['startupError'] is String) {
        if (!ready.isCompleted) {
          ready.completeError(StateError(message['startupError'] as String));
        }
      } else if (message is SendPort && !ready.isCompleted) {
        ready.complete(message);
      }
    });

    Isolate? isolate;
    try {
      isolate = await Isolate.spawn<SendPort>(
        _nativeEngineWorker, responses.sendPort, errorsAreFatal: true);
      final commands = await ready.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw TimeoutException(
          'The native inference worker did not start.'));
      await subscription.cancel();
      final engine = NativeAiEngine._(isolate, commands, responses);
      engine._listenForResponses();
      return engine;
    } catch (_) {
      await subscription.cancel();
      responses.close();
      isolate?.kill(priority: Isolate.immediate);
      rethrow;
    }
  }

  void _listenForResponses() {
    _responses.listen((message) {
      if (message is! Map || message['id'] is! int) return;
      final id = message['id'] as int;
      if (message.containsKey('text')) {
        final completer = _pendingText.remove(id);
        if (completer == null || completer.isCompleted) return;
        if (message['ok'] == true) {
          completer.complete(message['text'] as String);
        } else {
          completer.completeError(StateError(
            message['error']?.toString() ?? 'Native generation failed.'));
        }
        return;
      }
      final completer = _pending.remove(id);
      if (completer == null || completer.isCompleted) return;
      if (message['ok'] == true) {
        completer.complete();
      } else {
        completer.completeError(StateError(
          message['error']?.toString() ?? 'Native worker failed.'));
      }
    });
  }

  Future<void> _request(String operation,
      [String? path, int? contextLength]) {
    if (_disposed) {
      return Future<void>.error(
        StateError('The OffAI native engine has already been disposed.'));
    }
    final id = _nextRequestId++;
    final completer = Completer<void>();
    _pending[id] = completer;
    _commands.send({
      'id': id, 'operation': operation,
      if (path != null) 'path': path,
      if (contextLength != null) 'contextLength': contextLength,
    });
    return completer.future;
  }

  Future<String> _requestGeneration(String prompt, int maxTokens) {
    if (_disposed) {
      return Future<String>.error(
        StateError('The OffAI native engine has already been disposed.'));
    }
    final id = _nextRequestId++;
    final completer = Completer<String>();
    _pendingText[id] = completer;
    _commands.send({
      'id': id, 'operation': 'generate',
      'prompt': prompt, 'maxTokens': maxTokens,
    });
    return completer.future;
  }

  @override
  bool get isLoaded => _loaded;

  @override
  Future<void> loadModel(String modelPath, {int contextLength = 512}) async {
    if (modelPath.trim().isEmpty) {
      throw ArgumentError.value(modelPath, 'modelPath', 'Path cannot be empty.');
    }
    if (contextLength < 128) {
      throw ArgumentError.value(contextLength, 'contextLength');
    }
    await _request('load', modelPath, contextLength);
    _loaded = true;
  }

  @override
  Stream<String> generate(String prompt, {int maxTokens = 256}) async* {
    if (_disposed) throw StateError('The engine has been disposed.');
    if (!_loaded) throw StateError('Load a GGUF model before generating.');
    if (prompt.trim().isEmpty) throw ArgumentError('Prompt cannot be empty.');
    if (maxTokens < 1 || maxTokens > 1024) {
      throw ArgumentError.value(maxTokens, 'maxTokens', 'Use 1 to 1024.');
    }
    final response = await _requestGeneration(prompt, maxTokens);
    if (response.isNotEmpty) yield response;
  }

  @override
  Future<void> unloadModel() async {
    await _request('unload');
    _loaded = false;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    try {
      await _request('dispose');
    } finally {
      _disposed = true;
      _responses.close();
      _isolate.kill(priority: Isolate.immediate);
      for (final completer in _pending.values) {
        if (!completer.isCompleted) {
          completer.completeError(StateError('Native worker stopped.'));
        }
      }
      for (final completer in _pendingText.values) {
        if (!completer.isCompleted) {
          completer.completeError(StateError('Native worker stopped.'));
        }
      }
      _pending.clear();
      _pendingText.clear();
    }
  }
}

typedef _CreateNative = Pointer<Opaque> Function();
typedef _CreateDart = Pointer<Opaque> Function();
typedef _DestroyNative = Void Function(Pointer<Opaque>);
typedef _DestroyDart = void Function(Pointer<Opaque>);
typedef _LoadNative = Int32 Function(
    Pointer<Opaque>, Pointer<Utf8>, Uint32, Int32);
typedef _LoadDart = int Function(
    Pointer<Opaque>, Pointer<Utf8>, int, int);
typedef _GenerateNative = Int32 Function(
    Pointer<Opaque>, Pointer<Utf8>, Int32, Pointer<Utf8>, Int32);
typedef _GenerateDart = int Function(
    Pointer<Opaque>, Pointer<Utf8>, int, Pointer<Utf8>, int);
typedef _UnloadNative = Void Function(Pointer<Opaque>);
typedef _UnloadDart = void Function(Pointer<Opaque>);
typedef _ErrorNative = Pointer<Utf8> Function(Pointer<Opaque>);
typedef _ErrorDart = Pointer<Utf8> Function(Pointer<Opaque>);

void _nativeEngineWorker(SendPort mainPort) {
  final commands = ReceivePort();
  DynamicLibrary? library;
  Pointer<Opaque>? engine;
  try {
    library = DynamicLibrary.open('liboffai_native.so');
    final create = library.lookupFunction<_CreateNative, _CreateDart>('offai_create');
    final destroy = library.lookupFunction<_DestroyNative, _DestroyDart>('offai_destroy');
    final load = library.lookupFunction<_LoadNative, _LoadDart>('offai_load_model');
    final generate = library.lookupFunction<_GenerateNative, _GenerateDart>('offai_generate');
    final unload = library.lookupFunction<_UnloadNative, _UnloadDart>('offai_unload_model');
    final getError = library.lookupFunction<_ErrorNative, _ErrorDart>('offai_get_last_error');

    engine = create();
    if (engine == nullptr) throw StateError('Could not create the OffAI native engine.');
    mainPort.send(commands.sendPort);

    commands.listen((message) {
      if (message is! Map) return;
      final id = message['id'];
      final operation = message['operation'];
      if (id is! int || operation is! String) return;
      try {
        switch (operation) {
          case 'load':
            final path = message['path'];
            final contextLength = message['contextLength'];
            if (path is! String || path.isEmpty ||
                contextLength is! int || contextLength < 128) {
              throw ArgumentError('A valid model path and context length are required.');
            }
            final nativePath = path.toNativeUtf8(allocator: malloc);
            try {
              if (load(engine!, nativePath, contextLength, 2) != 0) {
                final error = getError(engine!);
                throw StateError(error == nullptr
                    ? 'Native model loading failed.' : error.toDartString());
              }
            } finally {
              malloc.free(nativePath);
            }
            mainPort.send({'id': id, 'ok': true});
            break;
          case 'generate':
            final prompt = message['prompt'];
            final maxTokens = message['maxTokens'];
            if (prompt is! String || maxTokens is! int) {
              throw ArgumentError('A prompt and token limit are required.');
            }
            final nativePrompt = prompt.toNativeUtf8(allocator: malloc);
            final output = calloc<Uint8>(32768).cast<Utf8>();
            try {
              final count = generate(engine!, nativePrompt, maxTokens, output, 32768);
              if (count < 0) {
                final error = getError(engine!);
                throw StateError(error == nullptr
                    ? 'Native text generation failed.' : error.toDartString());
              }
              mainPort.send({'id': id, 'ok': true, 'text': output.toDartString()});
            } finally {
              malloc.free(nativePrompt);
              calloc.free(output);
            }
            break;
          case 'unload':
            unload(engine!);
            mainPort.send({'id': id, 'ok': true});
            break;
          case 'dispose':
            unload(engine!);
            destroy(engine!);
            engine = null;
            mainPort.send({'id': id, 'ok': true});
            commands.close();
            break;
          default:
            throw UnsupportedError('Unknown operation: $operation');
        }
      } catch (error) {
        mainPort.send({'id': id, 'ok': false, 'error': error.toString(),
          if (operation == 'generate') 'text': ''});
      }
    });
  } catch (error) {
    mainPort.send({'startupError': error.toString()});
    commands.close();
  }
}
