import 'dart:collection';
import 'dart:convert';

import 'local_model.dart';

/// In-memory model catalogue. Persist its JSON with a local storage adapter.
class ModelCatalog {
  ModelCatalog({
    Iterable<LocalModel> models = const [],
    String? selectedModelId,
  })  : _models = List<LocalModel>.of(models),
        _selectedModelId = selectedModelId {
    _validateState();
  }

  static const int schemaVersion = 1;

  final List<LocalModel> _models;
  String? _selectedModelId;

  List<LocalModel> get models => UnmodifiableListView(_models);
  String? get selectedModelId => _selectedModelId;

  LocalModel? get selectedModel {
    final id = _selectedModelId;
    if (id == null) return null;
    for (final model in _models) {
      if (model.id == id) return model;
    }
    return null;
  }

  List<LocalModel> get chatModels => List.unmodifiable(
        _models.where((model) => model.kind == LocalModelKind.chat),
      );

  List<LocalModel> get embeddingModels => List.unmodifiable(
        _models.where((model) => model.kind == LocalModelKind.embedding),
      );

  /// Adds a model or replaces the entry with the same ID.
  void addOrUpdate(LocalModel model) {
    final duplicatePath = _models.any(
      (existing) =>
          existing.id != model.id && existing.filePath == model.filePath,
    );
    if (duplicatePath) {
      throw ArgumentError.value(
        model.filePath,
        'model.filePath',
        'This model file is already registered.',
      );
    }

    final index = _models.indexWhere((existing) => existing.id == model.id);
    if (index == -1) {
      _models.add(model);
    } else {
      _models[index] = model;
    }
  }

  void select(String modelId) {
    if (!_models.any((model) => model.id == modelId)) {
      throw ArgumentError.value(modelId, 'modelId', 'Model is not registered.');
    }
    _selectedModelId = modelId;
  }

  bool remove(String modelId) {
    final oldLength = _models.length;
    _models.removeWhere((model) => model.id == modelId);
    final removed = _models.length != oldLength;
    if (_selectedModelId == modelId) _selectedModelId = null;
    return removed;
  }

  String toJsonString() => jsonEncode({
        'schemaVersion': schemaVersion,
        'selectedModelId': _selectedModelId,
        'models': _models.map((model) => model.toJson()).toList(),
      });

  factory ModelCatalog.fromJsonString(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Model catalogue must be a JSON object.');
    }
    if (decoded['schemaVersion'] != schemaVersion) {
      throw FormatException(
        'Unsupported model catalogue schema version: '
        '${decoded['schemaVersion']}',
      );
    }

    final rawModels = decoded['models'];
    if (rawModels is! List) {
      throw const FormatException('Model catalogue is missing its models list.');
    }

    final models = rawModels.map((entry) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('Invalid model catalogue entry.');
      }
      return LocalModel.fromJson(entry);
    }).toList();

    final selectedModelId = decoded['selectedModelId'];
    if (selectedModelId != null && selectedModelId is! String) {
      throw const FormatException('Invalid selected model ID.');
    }

    return ModelCatalog(
      models: models,
      selectedModelId: selectedModelId as String?,
    );
  }

  void _validateState() {
    final ids = <String>{};
    final paths = <String>{};
    for (final model in _models) {
      if (!ids.add(model.id)) {
        throw ArgumentError('Duplicate model ID: ${model.id}');
      }
      if (!paths.add(model.filePath)) {
        throw ArgumentError('Duplicate model path: ${model.filePath}');
      }
    }
    if (_selectedModelId != null &&
        !_models.any((model) => model.id == _selectedModelId)) {
      throw ArgumentError('Selected model is not present in the catalogue.');
    }
  }
}
