import 'dart:io';

import 'package:crypto/crypto.dart';

/// Describes the single model OffAI installs automatically on first launch.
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
    final isLoopbackHttp = uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1' ||
            uri.host == '::1');
    if ((uri.scheme != 'https' && !isLoopbackHttp) ||
        uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      throw ArgumentError(
        'The model URL must use HTTPS (HTTP is allowed only for loopback tests).',
      );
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

/// Streams a GGUF file to app storage and resumes from a valid partial file.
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

    var offset = await temporary.exists() ? await temporary.length() : 0;
    if (offset > spec.expectedBytes) {
      await temporary.delete();
      offset = 0;
    }

    if (offset == spec.expectedBytes) {
      return _verifyAndPromote(
        spec: spec,
        temporary: temporary,
        destination: destination,
      );
    }

    final request = await _httpClient.getUrl(spec.uri);
    request.followRedirects = true;
    if (offset > 0) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-');
    }

    final response = await request.close();
    var append = offset > 0;

    if (offset == 0) {
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Model server returned HTTP ${response.statusCode}.',
          uri: spec.uri,
        );
      }
    } else if (response.statusCode == HttpStatus.partialContent) {
      final contentRange = response.headers.value(HttpHeaders.contentRangeHeader);
      final expectedPrefix = 'bytes $offset-';
      if (contentRange == null ||
          !contentRange.startsWith(expectedPrefix) ||
          !contentRange.endsWith('/${spec.expectedBytes}')) {
        throw const FormatException(
          'The model server returned an invalid byte range.',
        );
      }
      final rangeEnd = int.tryParse(
        contentRange.substring(expectedPrefix.length).split('/').first,
      );
      if (rangeEnd == null ||
          rangeEnd < offset ||
          rangeEnd >= spec.expectedBytes) {
        throw const FormatException(
          'The model server returned an invalid byte range.',
        );
      }
      final expectedResponseBytes = rangeEnd - offset + 1;
      if (response.contentLength >= 0 &&
          response.contentLength != expectedResponseBytes) {
        throw const FormatException(
          'The resumed download has an unexpected content length.',
        );
      }
    } else if (response.statusCode == HttpStatus.ok) {
      // The server ignored Range. Safely restart using this full response.
      append = false;
      offset = 0;
    } else {
      throw HttpException(
        'Model server returned HTTP ${response.statusCode}.',
        uri: spec.uri,
      );
    }

    final expectedResponseLength = spec.expectedBytes - offset;
    if (response.contentLength >= 0 &&
        response.contentLength != expectedResponseLength) {
      throw const FormatException(
        'The model server returned an unexpected file size.',
      );
    }

    final output = await temporary.open(
      mode: append ? FileMode.append : FileMode.write,
    );
    var received = offset;
    try {
      await for (final chunk in response) {
        received += chunk.length;
        if (received > spec.expectedBytes) {
          throw const FormatException(
            'Downloaded model is larger than expected.',
          );
        }
        await output.writeFrom(chunk);
        onProgress?.call(received, spec.expectedBytes);
      }
      await output.flush();
    } finally {
      await output.close();
    }

    if (received != spec.expectedBytes) {
      throw const FormatException(
        'Download was interrupted. Retry to resume from the saved data.',
      );
    }

    return _verifyAndPromote(
      spec: spec,
      temporary: temporary,
      destination: destination,
    );
  }

  Future<File> _verifyAndPromote({
    required DefaultModelDownloadSpec spec,
    required File temporary,
    required File destination,
  }) async {
    if (!await temporary.exists() ||
        await temporary.length() != spec.expectedBytes) {
      if (await temporary.exists()) await temporary.delete();
      throw const FormatException('Downloaded model has an invalid file size.');
    }

    final digest = await sha256.bind(temporary.openRead()).first;
    if (digest.toString().toLowerCase() != spec.sha256.toLowerCase()) {
      await temporary.delete();
      throw const FormatException(
        'Downloaded model failed SHA-256 verification.',
      );
    }

    if (await destination.exists()) await destination.delete();
    return temporary.rename(destination.path);
  }

  void close() {
    if (_ownsClient) _httpClient.close(force: true);
  }
}
