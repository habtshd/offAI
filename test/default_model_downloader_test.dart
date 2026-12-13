import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offai/core/models/default_model_downloader.dart';

void main() {
  late Directory temporaryDirectory;
  late HttpServer server;
  late List<int> modelBytes;
  late List<String?> rangeHeaders;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('offai-download-');
    modelBytes = List<int>.generate(8192, (index) => index % 251);
    rangeHeaders = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final range = request.headers.value(HttpHeaders.rangeHeader);
      rangeHeaders.add(range);
      if (range == null) {
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentLength = modelBytes.length;
        request.response.add(modelBytes);
      } else {
        final match = RegExp(r'^bytes=(\d+)-$').firstMatch(range);
        final start = int.parse(match!.group(1)!);
        request.response.statusCode = HttpStatus.partialContent;
        request.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-${modelBytes.length - 1}/${modelBytes.length}',
        );
        request.response.headers.contentLength = modelBytes.length - start;
        request.response.add(modelBytes.sublist(start));
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await temporaryDirectory.delete(recursive: true);
  });

  DefaultModelDownloadSpec specFor(String fileName) => DefaultModelDownloadSpec(
        id: 'test-model',
        name: 'Test model',
        uri: Uri.parse('http://127.0.0.1:${server.port}/model.gguf'),
        fileName: fileName,
        expectedBytes: modelBytes.length,
        sha256: sha256.convert(modelBytes).toString(),
      );

  test('downloads, verifies, and promotes a complete model', () async {
    final downloader = DefaultModelDownloader();
    final result = await downloader.download(
      spec: specFor('fresh.gguf'),
      modelsDirectory: temporaryDirectory,
    );
    downloader.close();

    expect(await result.readAsBytes(), modelBytes);
    expect(await File('${result.path}.part').exists(), isFalse);
    expect(rangeHeaders, [null]);
  });

  test('resumes a partial model with an HTTP Range request', () async {
    final spec = specFor('resumed.gguf');
    final partial = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}${spec.fileName}.part',
    );
    const savedBytes = 3072;
    await partial.writeAsBytes(modelBytes.sublist(0, savedBytes));

    final downloader = DefaultModelDownloader();
    final result = await downloader.download(
      spec: spec,
      modelsDirectory: temporaryDirectory,
    );
    downloader.close();

    expect(rangeHeaders, ['bytes=$savedBytes-']);
    expect(await result.readAsBytes(), modelBytes);
    expect(await partial.exists(), isFalse);
  });

  test('deletes a complete partial file when its checksum is invalid', () async {
    final original = specFor('bad.gguf');
    final badSpec = DefaultModelDownloadSpec(
      id: original.id,
      name: original.name,
      uri: original.uri,
      fileName: original.fileName,
      expectedBytes: original.expectedBytes,
      sha256: sha256.convert(utf8.encode('wrong model')).toString(),
    );
    final partial = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}${badSpec.fileName}.part',
    );
    await partial.writeAsBytes(modelBytes);

    final downloader = DefaultModelDownloader();
    await expectLater(
      downloader.download(spec: badSpec, modelsDirectory: temporaryDirectory),
      throwsFormatException,
    );
    downloader.close();

    expect(await partial.exists(), isFalse);
    expect(await File('${temporaryDirectory.path}/bad.gguf').exists(), isFalse);
  });

  test('rejects non-loopback HTTP model URLs', () {
    final original = specFor('invalid.gguf');
    final invalid = DefaultModelDownloadSpec(
      id: original.id,
      name: original.name,
      uri: Uri.parse('http://example.com/model.gguf'),
      fileName: original.fileName,
      expectedBytes: original.expectedBytes,
      sha256: original.sha256,
    );
    expect(invalid.validate, throwsArgumentError);
  });
}
