import 'dart:io';

import 'local_model.dart';
import 'model_catalog.dart';

/// Copies a user-selected GGUF file into OffAI-managed storage.
///
/// This service accepts a filesystem path. An Android Storage Access
/// Framework picker must first provide a readable source stream or local file.
class LocalModelImporter {
  const LocalModelImporter({required this.modelsDirectoryPath});

  final String modelsDirectoryPath;

  Future<LocalModel> importFile({
    required String sourcePath,
    required String displayName,
    required LocalModelKind kind,
    required ModelCatalog catalog,
    String? architecture,
    int? parameterCount,
    String? quantization,
    int? contextLength,
  }) async {
    if (!sourcePath.toLowerCase().endsWith('.gguf')) {
      throw const FormatException('Only .gguf model files can be imported.');
    }
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw FileSystemException('The selected model file does not exist.', sourcePath);
    }
    final sourceLength = await source.length();
    if (sourceLength <= 0) {
      throw FormatException('The selected model file is empty: $sourcePath');
    }

    final directory = Directory(modelsDirectoryPath);
    await directory.create(recursive: true);
    final segments = source.uri.pathSegments;
    final originalName = segments.isEmpty
        ? 'model.gguf'
        : Uri.decodeComponent(segments.last);
    final safeName = originalName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final fileName = safeName.isEmpty || safeName == '.gguf'
        ? 'model.gguf'
        : safeName;
    final destination = await _availableDestination(directory, fileName);

    try {
      await source.copy(destination.path);
      final copiedLength = await destination.length();
      if (copiedLength != sourceLength) {
        throw FileSystemException(
          'The copied model size does not match the source file.',
          destination.path,
        );
      }

      final now = DateTime.now();
      final model = LocalModel(
        id: 'model-${now.microsecondsSinceEpoch}',
        name: displayName.trim().isEmpty ? fileName : displayName.trim(),
        filePath: destination.path,
        fileSizeBytes: copiedLength,
        kind: kind,
        architecture: architecture,
        parameterCount: parameterCount,
        quantization: quantization,
        contextLength: contextLength,
        addedAt: now,
      );
      catalog.addOrUpdate(model);
      return model;
    } on Object {
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
  }

  Future<File> _availableDestination(Directory directory, String fileName) async {
    final dot = fileName.lastIndexOf('.');
    final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
    final extension = dot > 0 ? fileName.substring(dot) : '';
    var candidate = File('${directory.path}/$fileName');
    var suffix = 1;
    while (await candidate.exists()) {
      candidate = File('${directory.path}/${stem}_$suffix$extension');
      suffix++;
    }
    return candidate;
  }
}
