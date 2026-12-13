/// Calculates the disk space required before downloading a model.
class ModelStoragePreflight {
  const ModelStoragePreflight({
    this.safetyMarginBytes = 512 * 1024 * 1024,
  });

  final int safetyMarginBytes;

  int requiredBytes({
    required int modelBytes,
    required int existingPartialBytes,
  }) {
    if (modelBytes <= 0 || existingPartialBytes < 0) {
      throw ArgumentError('Model and partial file sizes must be valid.');
    }
    if (existingPartialBytes > modelBytes) {
      throw ArgumentError('Partial model file is larger than the model.');
    }
    return modelBytes - existingPartialBytes + safetyMarginBytes;
  }

  void check({
    required int availableBytes,
    required int modelBytes,
    required int existingPartialBytes,
  }) {
    if (availableBytes < 0) {
      throw const StorageCheckUnavailableException();
    }
    final required = requiredBytes(
      modelBytes: modelBytes,
      existingPartialBytes: existingPartialBytes,
    );
    if (availableBytes < required) {
      throw InsufficientModelStorageException(
        availableBytes: availableBytes,
        requiredBytes: required,
      );
    }
  }
}

class InsufficientModelStorageException implements Exception {
  const InsufficientModelStorageException({
    required this.availableBytes,
    required this.requiredBytes,
  });

  final int availableBytes;
  final int requiredBytes;

  String _format(int bytes) => '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';

  @override
  String toString() =>
      'Not enough free storage. OffAI needs at least ${_format(requiredBytes)} '
      'available, but this device has ${_format(availableBytes)}. '
      'Free up storage and try again.';
}

class StorageCheckUnavailableException implements Exception {
  const StorageCheckUnavailableException();

  @override
  String toString() =>
      'OffAI could not check available storage. Please check your device storage and try again.';
}
