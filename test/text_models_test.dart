import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remya_screen_capture/features/text_recognition/text_models.dart';
import 'package:remya_screen_capture/features/text_recognition/text_preferences.dart';

void main() {
  late Directory directory;
  late HttpServer server;
  late List<String> requests;
  late TextModelStore store;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('text-models-');
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    store = TextModelStore(
      directory: Directory('${directory.path}/ocr'),
      address: (model, file, source) => Uri.parse(
        'http://127.0.0.1:${server.port}/${source.name}/${file.part}',
      ),
    );
  });

  tearDown(() async {
    await server.close(force: true);
    await directory.delete(recursive: true);
  });

  void respond(void Function(HttpRequest request) handler) =>
      server.listen((request) {
        requests.add(request.uri.path);
        handler(request);
      });

  Future<void> put(String name, int bytes) async {
    final file = File('${directory.path}/ocr/$name');
    await file.parent.create(recursive: true);
    final output = await file.open(mode: FileMode.write);
    await output.truncate(bytes);
    await output.close();
  }

  test('A model counts as installed only with both complete files', () async {
    await put('PP-OCRv6_tiny_det.onnx', 1780590);
    expect(await store.installed(), <TextModel>{});
    await put('PP-OCRv6_tiny_rec.onnx', 4462638);
    expect(await store.installed(), <TextModel>{});
    await put('PP-OCRv6_tiny_rec.onnx', 4462639);
    expect(await store.installed(), {TextModel.tiny});
    await store.remove(.tiny);
    expect(await store.installed(), <TextModel>{});
  });

  test(
    'A failed or tampered download tries both sources and leaves nothing',
    () async {
      respond((request) {
        request.response.statusCode = request.uri.path.startsWith('/modelScope')
            ? HttpStatus.notFound
            : HttpStatus.ok;
        request.response
          ..add(List.filled(1780590, 7))
          ..close().ignore();
      });
      await expectLater(
        store.download(.tiny, .modelScope).drain<void>(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(contains('HTTP 404'), contains('checksum')),
          ),
        ),
      );
      expect(requests, ['/modelScope/det', '/huggingFace/det']);
      expect(await store.directory.list().toList(), isEmpty);
    },
  );

  test('Canceling a download removes the partial file', () async {
    respond((request) async {
      request.response
        ..bufferOutput = false
        ..add(List.filled(400000, 7));
      await request.response.flush();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      request.response.add(List.filled(400000, 7));
      await request.response.close().catchError((_) {});
    });
    await store.download(.tiny, .huggingFace).first;
    expect(await store.directory.list().toList(), isEmpty);
  });

  test('Preferences round-trip and reject unknown values', () {
    const preferences = TextPreferences(
      action: .openOnly,
      layout: .code,
      restoreSymbols: false,
      defaultTool: .scanQr,
      model: .medium,
      source: .modelScope,
    );
    final json = preferences.toJson();
    expect(TextPreferences.fromJson(json).toJson(), json);
    expect(const TextPreferences().toJson()['layout'], 'auto');
    expect(
      () => TextPreferences.fromJson({...json, 'model': 'huge'}),
      throwsFormatException,
    );
    expect(() => TextPreferences.fromJson(null), throwsFormatException);
  });
}
