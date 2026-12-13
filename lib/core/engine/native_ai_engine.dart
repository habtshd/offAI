import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'ai_engine.dart';

/// Runs native model lifecycle calls on a dedicated isolate.
///
/// The native handle stays inside the worker isolate, so GGUF loading and
/// unloading do not block Flutter's UI isolate.
class NativeAiEngine implements AiEngine {
  NativeAiEngine._(this._isolate, this._commands, this._responses);

  final Isolate _isolate;
  final SendPort _commands;
  final ReceivePort _responses;
  final Map<int, Completer<void>> _pending = {};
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
      if (message is! Map) return;
      final id = message['id'];
      if (id is! int) return;
      final completer = _pending.remove(id);
      if (completer == null || completer.isCompleted) return;

      if (message['ok'] == true) {
        completer.complete();
      } else {
        completer.completeError(
          StateError(message['error']?.toString() ?? 'Native worker failed.'),
        );
      }
    });
  }

  Future<void> _request(String operation, [String? path, int? contextLength]) {
    if (_disposed) {
      return Future<void>.error(
        StateError('The OffAI native engine has already been disposed.'),
      );
    }
    final id = _nextRequestId++;
    final completer = Completer<void>();
    _pending[id] = completer;
    _commands.send({
      'id': id,
      'operation': operation,
      if (path != null) 'path': path,
      if (contextLength != null) 'contextLength': contextLength,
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
  Stream<String> generate(String prompt) async* {
    if (_disposed) throw StateError('The engine has been disposed.');
    if (!_loaded) throw StateError('Load a GGUF model before generating.');
    throw UnsupportedError(
      'Token generation is not available in this FFI milestone yet.',
    );
  }

  @override
  Future<void> unloadModel() async {
    await _request('unload');
    _loaded = false;
  }

  /// Releases native resources and stops the worker isolate.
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
      _pending.clear();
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
    final create = library.lookupFunction<_CreateNative, _CreateDart>(
      'offai_create',
    );
    final destroy = library.lookupFunction<_DestroyNative, _DestroyDart>(
      'offai_destroy',
    );
    final load = library.lookupFunction<_LoadNative, _LoadDart>(
      'offai_load_model',
    );
    final unload = library.lookupFunction<_UnloadNative, _UnloadDart>(
      'offai_unload_model',
    );
    final getError = library.lookupFunction<_ErrorNative, _ErrorDart>(
      'offai_get_last_error',
    );

    engine = create();
    if (engine == nullptr) {
      throw StateError('Could not create the OffAI native engine.');
    }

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
            if (path is! String || path.isEmpty) {
              throw ArgumentError('A non-empty model path is required.');
            }
            final nativePath = path.toNativeUtf8(allocator: malloc);
            try {
              final contextLength = message['contextLength'];
              if (contextLength is! int || contextLength < 128) {
                throw ArgumentError('A valid context length is required.');
              }
              final result = load(engine!, nativePath, contextLength, 2);
              if (result != 0) {
                final error = getError(engine!);
                throw StateError(
                  error == nullptr
                      ? 'Native model loading failed.'
                      : error.toDartString(),
                );
              }
            } finally {
              malloc.free(nativePath);
            }
            mainPort.send({'id': id, 'ok': true});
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
        mainPort.send({'id': id, 'ok': false, 'error': error.toString()});
      }
    });
  } catch (error) {
    mainPort.send({'startupError': error.toString()});
    commands.close();
  }
}
