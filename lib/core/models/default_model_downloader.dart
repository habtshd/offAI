import 'dart:io';

import 'package:crypto/crypto.dart';

/// Describes the single model OffAI installs automatically on first launch.
///
/// The release manifest provides a stable HTTPS URL, exact file size,
/// SHA-256 checksum, and a safe GGUF filename.
class DefaultModelDownloadSpec {
  const DefaultModelDownloadSpec({
    required this.id,
    required this.name,
    required this.uri,
    required this.fileName,
    required this.expectedBytes,
    required this.sha256,
    this.architecture,
    this.parameterCount,
    this.quantization,
    this.contextLength,
  });

  final String id;
  final String name;
  final Uri uri;
  final String fileName;
  final int expectedBytes;
  final String sha256;
  final String? architecture;
  final int? parameterCount;
  final String? quantization;
  final int? contextLength;

  void validate() {
    if (id.trim().isEmpty || name.trim().isEmpty) {
      throw ArgumentError('Default model ID and name are required.');
    }
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw ArgumentError('The model URL must be a valid HTTPS URL.');
    }
    if (fileName.isEmpty ||
        fileName.contains('/') ||
        fileName.contains('\\') ||
        fileName == '.' ||
        fileName == '..' ||
        !fileName.toLowerCase().endsWith('.gguf')) {
      throw ArgumentError('The model filename must be a plain .gguf filename.');
    }
    if (expectedBytes <= 0) {
      throw ArgumentError.value(expectedBytes, 'expectedBytes');
    }
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256)) {
      throw ArgumentError('A valid SHA-256 checksum is required.');
    }
    if (parameterCount != null && parameterCount! <= 0) {
      throw ArgumentError.value(parameterCount, 'parameterCount');
    }
    if (contextLength != null && contextLength! <= 0) {
      throw ArgumentError.value(contextLength, 'contextLength');
    }
  }
}

/// Downloads the default GGUF model without loading it into memory.
///
/// Data is streamed to a temporary file, verified, and only then renamed to
/// its final location. An interrupted or invalid download is never registered
/// as an installed model.
class DefaultModelDownloader {
  DefaultModelDownloader({HttpClient? httpClient})
      : _httpClient = httpClient ?? HttpClient(),
        _ownsClient = httpClient == null;

  final HttpClient _httpClient;
  final bool _ownsClient;

  Future<File> download({
    required DefaultModelDownloadSpec spec,
    required Directory modelsDirectory,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    spec.validate();
    await modelsDirectory.create(recursive: true);

    final destination = File(
      '${modelsDirectory.path}${Platform.pathSeparator}${spec.fileName}',
    );
    final temporary = File('${destination.path}.part');
    if (await temporary.exists()) await temporary.delete();

    RandomAccessFile? output;
    try {
      final request = await _httpClient.getUrl(spec.uri);
      request.followRedirects = true;
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Model server returned HTTP ${response.statusCode}.',
          uri: spec.uri,
        );
      }
      if (response.contentLength >= 0 &&
          response.contentLength != spec.expectedBytes) {
        throw const FormatException(
          'The model server returned an unexpected file size.',
        );
      }

      output = await temporary.open(mode: FileMode.write);
      final digestSink = _SingleDigestSink();
      final hashSink = sha256.startChunkedConversion(digestSink);
      var received = 0;

      await for (final chunk in response) {
        received += chunk.length;
        if (received > spec.expectedBytes) {
          throw const FormatException('Downloaded model is larger than expected.');
        }
        await output.writeFrom(chunk);
        hashSink.add(chunk);
        onProgress?.call(received, spec.expectedBytes);
      }

      hashSink.close();
      await output.flush();
      await output.close();
      output = null;

      if (received != spec.expectedBytes) {
        throw const FormatException('Downloaded model is incomplete.');
      }
      if (digestSink.value.toLowerCase() != spec.sha256.toLowerCase()) {
        throw const FormatException('Downloaded model failed SHA-256 verification.');
      }

      if (await destination.exists()) await destination.delete();
      return await temporary.rename(destination.path);
    } catch (_) {
      if (output != null) await output.close();
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }
  }

  void close() {
    if (_ownsClient) _httpClient.close(force: true);
  }
}

class _SingleDigestSink implements Sink<Digest> {
  Digest? _digest;

  String get value {
    final digest = _digest;
    if (digest == null) throw StateError('SHA-256 digest is not available.');
    return digest.toString();
  }

  @override
  void add(Digest data) {
    _digest = data;
  }

  @override
  void close() {}
}
