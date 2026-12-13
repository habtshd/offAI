import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../engine/native_ai_engine.dart';
import 'default_model_config.dart';
import 'default_model_downloader.dart';
import 'file_model_catalog_store.dart';
import 'local_model.dart';
import 'model_storage_preflight.dart';

/// Installs (or reuses) the verified default model and loads it into llama.cpp.
class DefaultModelSetupService {
  DefaultModelSetupService({
    ModelStoragePreflight storagePreflight = const ModelStoragePreflight(),
  }) : _storagePreflight = storagePreflight;

  final ModelStoragePreflight _storagePreflight;

  Future<NativeAiEngine> initialize({
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    // Fail early if the native library is not packaged.
    final engine = await NativeAiEngine.open();
    final downloader = DefaultModelDownloader();
    try {
      final supportDirectory = await getApplicationSupportDirectory();
      final modelsDirectory = Directory(
        '${supportDirectory.path}${Platform.pathSeparator}models',
      );
      await modelsDirectory.create(recursive: true);

      final modelFile = File(
        '${modelsDirectory.path}${Platform.pathSeparator}${offAiDefaultModel.fileName}',
      );

      if (await _isVerified(modelFile)) {
        onProgress?.call(
          offAiDefaultModel.expectedBytes,
          offAiDefaultModel.expectedBytes,
        );
      } else {
        if (await modelFile.exists()) await modelFile.delete();

        final partialFile = File('${modelFile.path}.part');
        final partialBytes =
            await partialFile.exists() ? await partialFile.length() : 0;
        final availableBytes =
            await engine.getAvailableStorageBytes(modelsDirectory.path);

        _storagePreflight.check(
          availableBytes: availableBytes,
          modelBytes: offAiDefaultModel.expectedBytes,
          existingPartialBytes: partialBytes,
        );

        await downloader.download(
          spec: offAiDefaultModel,
          modelsDirectory: modelsDirectory,
          onProgress: onProgress,
        );
      }

      final catalogStore = FileModelCatalogStore(
        filePath: '${supportDirectory.path}${Platform.pathSeparator}model_catalog.json',
      );
      final catalog = await catalogStore.load();
      catalog.addOrUpdate(
        LocalModel(
          id: offAiDefaultModel.id,
          name: offAiDefaultModel.name,
          filePath: modelFile.path,
          fileSizeBytes: offAiDefaultModel.expectedBytes,
          kind: LocalModelKind.chat,
          architecture: offAiDefaultModel.architecture,
          parameterCount: offAiDefaultModel.parameterCount,
          quantization: offAiDefaultModel.quantization,
          contextLength: offAiDefaultModel.contextLength,
          addedAt: DateTime.now(),
        ),
      );
      catalog.select(offAiDefaultModel.id);
      await catalogStore.save(catalog);

      await engine.loadModel(
        modelFile.path,
        contextLength: offAiDefaultModel.contextLength ?? 2048,
      );
      return engine;
    } catch (_) {
      await engine.dispose();
      rethrow;
    } finally {
      downloader.close();
    }
  }

  Future<bool> _isVerified(File file) async {
    if (!await file.exists()) return false;
    if (await file.length() != offAiDefaultModel.expectedBytes) return false;
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase() ==
        offAiDefaultModel.sha256.toLowerCase();
  }
}
