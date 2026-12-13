import 'package:flutter_test/flutter_test.dart';
import 'package:offai/core/models/model_storage_preflight.dart';

void main() {
  const preflight = ModelStoragePreflight();

  test('requires model size plus safety margin', () {
    expect(
      preflight.requiredBytes(
        modelBytes: 1000,
        existingPartialBytes: 0,
      ),
      1000 + 512 * 1024 * 1024,
    );
  });

  test('subtracts existing partial bytes from required free space', () {
    expect(
      preflight.requiredBytes(
        modelBytes: 1000,
        existingPartialBytes: 400,
      ),
      600 + 512 * 1024 * 1024,
    );
  });

  test('allows a download when available storage meets requirement', () {
    expect(
      () => preflight.check(
        availableBytes: 1000 + 512 * 1024 * 1024,
        modelBytes: 1000,
        existingPartialBytes: 0,
      ),
      returnsNormally,
    );
  });

  test('rejects insufficient available storage', () {
    expect(
      () => preflight.check(
        availableBytes: 500,
        modelBytes: 1000,
        existingPartialBytes: 0,
      ),
      throwsA(isA<InsufficientModelStorageException>()),
    );
  });

  test('rejects unknown storage capacity', () {
    expect(
      () => preflight.check(
        availableBytes: -1,
        modelBytes: 1000,
        existingPartialBytes: 0,
      ),
      throwsA(isA<StorageCheckUnavailableException>()),
    );
  });

  test('rejects invalid partial sizes', () {
    expect(
      () => preflight.requiredBytes(
        modelBytes: 1000,
        existingPartialBytes: 1001,
      ),
      throwsArgumentError,
    );
  });
}
