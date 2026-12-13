import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offai/core/models/file_model_catalog_store.dart';
import 'package:offai/core/models/local_model.dart';
import 'package:offai/core/models/local_model_importer.dart';
import 'package:offai/core/models/model_catalog.dart';

void main() {
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('offai-models-');
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('persists and restores the catalogue and selected model', () async {
    final catalog = ModelCatalog();
    final model = LocalModel(
      id: 'test-model',
      name: 'Test model',
      filePath: '/private/models/test.gguf',
      fileSizeBytes: 1024,
      kind: LocalModelKind.chat,
    );
    catalog
      ..addOrUpdate(model)
      ..select(model.id);

    final store = FileModelCatalogStore(
      filePath: '${temporaryDirectory.path}/catalog/models.json',
    );
    await store.save(catalog);
    final restored = await store.load();

    expect(restored.models.single.id, model.id);
    expect(restored.selectedModelId, model.id);
    expect(restored.selectedModel, isNotNull);
  });

  test('returns an empty catalogue when no saved file exists', () async {
    final store = FileModelCatalogStore(
      filePath: '${temporaryDirectory.path}/missing/catalog.json',
    );
    final catalog = await store.load();
    expect(catalog.models, isEmpty);
    expect(catalog.selectedModel, isNull);
  });

  test('imports a GGUF file into managed storage', () async {
    final source = File('${temporaryDirectory.path}/source-model.gguf');
    await source.writeAsBytes(List<int>.generate(4096, (index) => index % 256));
    final catalog = ModelCatalog();
    final importer = LocalModelImporter(
      modelsDirectoryPath: '${temporaryDirectory.path}/managed',
    );

    final imported = await importer.importFile(
      sourcePath: source.path,
      displayName: 'Imported test model',
      kind: LocalModelKind.chat,
      catalog: catalog,
      architecture: 'test-arch',
      quantization: 'Q4_K_M',
    );

    expect(await File(imported.filePath).exists(), isTrue);
    expect(await File(imported.filePath).length(), 4096);
    expect(imported.name, 'Imported test model');
    expect(imported.kind, LocalModelKind.chat);
    expect(catalog.models.single.id, imported.id);
    expect(imported.filePath, isNot(source.path));
  });

  test('rejects non-GGUF and missing source files', () async {
    final importer = LocalModelImporter(
      modelsDirectoryPath: '${temporaryDirectory.path}/managed',
    );
    final catalog = ModelCatalog();

    expect(
      () => importer.importFile(
        sourcePath: '${temporaryDirectory.path}/model.bin',
        displayName: 'Invalid',
        kind: LocalModelKind.chat,
        catalog: catalog,
      ),
      throwsFormatException,
    );
    expect(
      () => importer.importFile(
        sourcePath: '${temporaryDirectory.path}/missing.gguf',
        displayName: 'Missing',
        kind: LocalModelKind.chat,
        catalog: catalog,
      ),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('uses unique managed filenames for repeated imports', () async {
    final source = File('${temporaryDirectory.path}/duplicate.gguf');
    await source.writeAsString('gguf test content');
    final catalog = ModelCatalog();
    final importer = LocalModelImporter(
      modelsDirectoryPath: '${temporaryDirectory.path}/managed',
    );

    final first = await importer.importFile(
      sourcePath: source.path,
      displayName: 'First',
      kind: LocalModelKind.chat,
      catalog: catalog,
    );
    final second = await importer.importFile(
      sourcePath: source.path,
      displayName: 'Second',
      kind: LocalModelKind.chat,
      catalog: catalog,
    );

    expect(first.filePath, isNot(second.filePath));
    expect(catalog.models, hasLength(2));
  });
}
