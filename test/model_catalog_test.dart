import 'package:flutter_test/flutter_test.dart';
import 'package:offai/core/models/local_model.dart';
import 'package:offai/core/models/model_catalog.dart';

LocalModel makeModel({
  String id = 'qwen-small',
  String path = '/models/qwen-small-q4.gguf',
  LocalModelKind kind = LocalModelKind.chat,
  String name = 'Qwen Small Q4',
}) {
  return LocalModel(
    id: id,
    name: name,
    filePath: path,
    fileSizeBytes: 1400000000,
    kind: kind,
    architecture: 'qwen3',
    parameterCount: 1700000000,
    quantization: 'Q4_K_M',
    contextLength: 2048,
    addedAt: DateTime.utc(2026, 12, 13),
  );
}

void main() {
  group('LocalModel', () {
    test('round-trips metadata through JSON', () {
      final model = makeModel();
      final restored = LocalModel.fromJson(model.toJson());
      expect(restored.id, model.id);
      expect(restored.filePath, model.filePath);
      expect(restored.fileSizeBytes, model.fileSizeBytes);
      expect(restored.kind, model.kind);
      expect(restored.architecture, model.architecture);
      expect(restored.parameterCount, model.parameterCount);
      expect(restored.quantization, model.quantization);
      expect(restored.contextLength, model.contextLength);
      expect(restored.addedAt, model.addedAt);
      expect(restored.hasGgufExtension, isTrue);
    });

    test('recognizes GGUF extension case-insensitively', () {
      expect(makeModel(path: '/models/MODEL.GGUF').hasGgufExtension, isTrue);
      expect(makeModel(path: '/models/model.bin').hasGgufExtension, isFalse);
    });

    test('rejects invalid required metadata', () {
      expect(
        () => LocalModel.fromJson({
          'id': '',
          'name': 'Bad model',
          'filePath': '/models/bad.gguf',
          'fileSizeBytes': 100,
          'kind': 'chat',
        }),
        throwsFormatException,
      );
    });
  });

  group('ModelCatalog', () {
    test('separates chat and embedding models', () {
      final chat = makeModel();
      final embedding = makeModel(
        id: 'nomic',
        path: '/models/nomic.gguf',
        kind: LocalModelKind.embedding,
      );
      final catalog = ModelCatalog(models: [chat, embedding]);
      expect(catalog.chatModels, [chat]);
      expect(catalog.embeddingModels, [embedding]);
    });

    test('adds, selects, and removes a model', () {
      final catalog = ModelCatalog();
      final model = makeModel();
      catalog.addOrUpdate(model);
      catalog.select(model.id);
      expect(catalog.selectedModel, model);
      expect(catalog.remove(model.id), isTrue);
      expect(catalog.selectedModel, isNull);
      expect(catalog.remove(model.id), isFalse);
    });

    test('updates an existing model by ID', () {
      final catalog = ModelCatalog(models: [makeModel()]);
      catalog.addOrUpdate(makeModel(name: 'Updated name'));
      expect(catalog.models, hasLength(1));
      expect(catalog.models.single.name, 'Updated name');
    });

    test('rejects duplicate paths and unknown selections', () {
      final catalog = ModelCatalog(models: [makeModel()]);
      expect(
        () => catalog.addOrUpdate(
          makeModel(id: 'another-id', path: '/models/qwen-small-q4.gguf'),
        ),
        throwsArgumentError,
      );
      expect(() => catalog.select('missing'), throwsArgumentError);
    });

    test('round-trips catalogue and selected model', () {
      final first = makeModel();
      final second = makeModel(
        id: 'nomic',
        path: '/models/nomic.gguf',
        kind: LocalModelKind.embedding,
      );
      final catalog = ModelCatalog(models: [first, second])..select(second.id);
      final restored = ModelCatalog.fromJsonString(catalog.toJsonString());
      expect(restored.models, [first, second]);
      expect(restored.selectedModelId, second.id);
      expect(restored.selectedModel, second);
    });

    test('rejects unsupported schema versions', () {
      expect(
        () => ModelCatalog.fromJsonString(
          '{"schemaVersion":99,"models":[]}',
        ),
        throwsFormatException,
      );
    });
  });
}
