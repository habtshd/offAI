enum LocalModelKind { chat, embedding }

/// Metadata for a GGUF file registered on this device.
/// This record does not inspect the file or guarantee runtime compatibility.
class LocalModel {
  const LocalModel({
    required this.id,
    required this.name,
    required this.filePath,
    required this.fileSizeBytes,
    required this.kind,
    this.architecture,
    this.parameterCount,
    this.quantization,
    this.contextLength,
    this.addedAt,
  })  : assert(id != ''),
        assert(name != ''),
        assert(filePath != ''),
        assert(fileSizeBytes > 0),
        assert(parameterCount == null || parameterCount > 0),
        assert(contextLength == null || contextLength > 0);

  final String id;
  final String name;
  final String filePath;
  final int fileSizeBytes;
  final LocalModelKind kind;
  final String? architecture;
  final int? parameterCount;
  final String? quantization;
  final int? contextLength;
  final DateTime? addedAt;

  bool get hasGgufExtension => filePath.toLowerCase().endsWith('.gguf');

  /// Compares model metadata by value, so JSON-restored models can be compared
  /// with the original model instances in tests and collections.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalModel &&
          id == other.id &&
          name == other.name &&
          filePath == other.filePath &&
          fileSizeBytes == other.fileSizeBytes &&
          kind == other.kind &&
          architecture == other.architecture &&
          parameterCount == other.parameterCount &&
          quantization == other.quantization &&
          contextLength == other.contextLength &&
          addedAt == other.addedAt;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        filePath,
        fileSizeBytes,
        kind,
        architecture,
        parameterCount,
        quantization,
        contextLength,
        addedAt,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'filePath': filePath,
        'fileSizeBytes': fileSizeBytes,
        'kind': kind.name,
        'architecture': architecture,
        'parameterCount': parameterCount,
        'quantization': quantization,
        'contextLength': contextLength,
        'addedAt': addedAt?.toIso8601String(),
      };

  factory LocalModel.fromJson(Map<String, Object?> json) {
    final kindValue = json['kind'];
    final matchingKinds =
        LocalModelKind.values.where((value) => value.name == kindValue);
    if (matchingKinds.isEmpty) {
      throw FormatException('Unknown local model kind: $kindValue');
    }

    final id = json['id'];
    final name = json['name'];
    final filePath = json['filePath'];
    final fileSizeBytes = json['fileSizeBytes'];
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        filePath is! String ||
        filePath.trim().isEmpty ||
        fileSizeBytes is! int ||
        fileSizeBytes <= 0) {
      throw const FormatException('Invalid required local model fields.');
    }

    final parameterCount = json['parameterCount'];
    final contextLength = json['contextLength'];
    final architecture = json['architecture'];
    final quantization = json['quantization'];
    final addedAtValue = json['addedAt'];

    if (parameterCount != null &&
        (parameterCount is! int || parameterCount <= 0)) {
      throw const FormatException('Invalid model parameter count.');
    }
    if (contextLength != null &&
        (contextLength is! int || contextLength <= 0)) {
      throw const FormatException('Invalid model context length.');
    }
    if (architecture != null && architecture is! String) {
      throw const FormatException('Invalid model architecture.');
    }
    if (quantization != null && quantization is! String) {
      throw const FormatException('Invalid model quantization.');
    }

    DateTime? addedAt;
    if (addedAtValue != null) {
      if (addedAtValue is! String) {
        throw const FormatException('Invalid model registration date.');
      }
      addedAt = DateTime.tryParse(addedAtValue);
      if (addedAt == null) {
        throw const FormatException('Invalid model registration date.');
      }
    }

    return LocalModel(
      id: id,
      name: name,
      filePath: filePath,
      fileSizeBytes: fileSizeBytes,
      kind: matchingKinds.first,
      architecture: architecture as String?,
      parameterCount: parameterCount as int?,
      quantization: quantization as String?,
      contextLength: contextLength as int?,
      addedAt: addedAt,
    );
  }
}
