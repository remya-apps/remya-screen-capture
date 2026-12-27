import 'dart:async';
import 'dart:io';

import '../../l10n/l10n.dart';
import '../../process_command.dart';

enum ModelSource {
  huggingFace('Hugging Face'),
  modelScope('ModelScope');

  const ModelSource(this.label);

  final String label;
}

typedef ModelFile = ({String part, String revision, int bytes, String sha256});

/// PP-OCRv6 models as published by PaddlePaddle under Apache-2.0.
enum TextModel {
  tiny([
    (
      part: 'det',
      revision: '2ba1506c0380b8f0b03dd142459aac66d4421f6c',
      bytes: 1780590,
      sha256:
          '193bab7a04fca699a6c82e6abb5b81bdb28177f0abd4062552b04908dafb19f8',
    ),
    (
      part: 'rec',
      revision: '2612ab37152ae0a677521bae4e1e3d4fb4cf7c30',
      bytes: 4462639,
      sha256:
          '9ef676d6ed3c88256a2d92c640c44f25b0c40947e111b14b8be8f594091563e6',
    ),
  ]),
  small([
    (
      part: 'det',
      revision: '28fe5895c24fd108c19eb3e8479f4ab385fbfc62',
      bytes: 9880512,
      sha256:
          'd73e0058b7a8086bbd57f3d10b8bcd4ff95363f67e06e2762b5e814fe9c9410e',
    ),
    (
      part: 'rec',
      revision: 'b8f84f0b80c529de40b4fbb3544b84fa7233a513',
      bytes: 21159378,
      sha256:
          '5435fd747c9e0efe15a96d0b378d5bd157e9492ed8fd80edf08f30d02fa24634',
    ),
  ]),
  medium([
    (
      part: 'det',
      revision: '61323801669c338b7891481ec7bac61ce31b576a',
      bytes: 62032837,
      sha256:
          'eb13b44b25bb36f89528b68720af8a61d9cf381176107f465db1757b65d086e1',
    ),
    (
      part: 'rec',
      revision: '50c7eacafc52fa7bcf4194e8cd08e46f8558504b',
      bytes: 76554979,
      sha256:
          '9c09abf0957f7968c7586464b7397b84ad2387a0497a351af40e9acc71b673ba',
    ),
  ]);

  const TextModel(this.files);

  final List<ModelFile> files;

  String get label => switch (this) {
    .tiny => l10n.fast,
    .small => l10n.balanced,
    .medium => l10n.accurate,
  };

  String get languages => switch (this) {
    .tiny => l10n.n49LanguagesNoJapanese,
    .small => l10n.n50Languages,
    .medium => l10n.n50LanguagesSlower,
  };

  String get product => 'PP-OCRv6 $name';
  int get bytes => files.fold(0, (total, file) => total + file.bytes);
  String get size => '${(bytes / 1e6).round()} MB';
}

/// Model files in `$XDG_DATA_HOME/remya-screen-capture/ocr`. Files put there
/// by hand count as installed when their size matches.
class TextModelStore {
  TextModelStore({Directory? directory, this.address = _address})
    : directory = directory ?? _dataDirectory();

  final Directory directory;

  /// Replaced by tests.
  final Uri Function(TextModel, ModelFile, ModelSource) address;

  static Directory _dataDirectory() {
    final data = Platform.environment['XDG_DATA_HOME'];
    if (data != null && data.startsWith('/')) {
      return Directory('$data/remya-screen-capture/ocr');
    }
    final home = Platform.environment['HOME'];
    if (home == null || !home.startsWith('/')) {
      throw StateError('A home directory is required to store models.');
    }
    return Directory('$home/.local/share/remya-screen-capture/ocr');
  }

  static Uri _address(TextModel model, ModelFile file, ModelSource source) {
    final path = 'PaddlePaddle/PP-OCRv6_${model.name}_${file.part}_onnx';
    return Uri.parse(switch (source) {
      .huggingFace =>
        'https://huggingface.co/$path/resolve/${file.revision}/inference.onnx',
      // ModelScope has its own revisions; the checksum pins the content.
      .modelScope =>
        'https://modelscope.cn/models/$path/resolve/master/inference.onnx',
    });
  }

  File _file(TextModel model, String part) =>
      File('${directory.path}/PP-OCRv6_${model.name}_$part.onnx');

  String detector(TextModel model) => _file(model, 'det').path;
  String recognizer(TextModel model) => _file(model, 'rec').path;

  Future<bool> _hasFile(TextModel model, ModelFile file) async {
    final stat = await _file(model, file.part).stat();
    return stat.type == FileSystemEntityType.file && stat.size == file.bytes;
  }

  Future<bool> isInstalled(TextModel model) async {
    for (final file in model.files) {
      if (!await _hasFile(model, file)) return false;
    }
    return true;
  }

  Future<Set<TextModel>> installed() async => {
    for (final model in TextModel.values)
      if (await isInstalled(model)) model,
  };

  Future<void> remove(TextModel model) async {
    for (final file in model.files) {
      final target = _file(model, file.part);
      if (await target.exists()) await target.delete();
    }
  }

  /// Progress from 0 to 1. Canceling the subscription stops the download.
  /// The other source is tried when [source] fails.
  Stream<double> download(TextModel model, ModelSource source) async* {
    await directory.create(recursive: true);
    await _clean();
    var finished = 0;
    for (final file in model.files) {
      if (!await _hasFile(model, file)) {
        yield* _install(
          model,
          file,
          source,
        ).map((received) => (finished + received) / model.bytes);
      }
      finished += file.bytes;
      yield finished / model.bytes;
    }
  }

  /// Removes what interrupted downloads left behind. Recent folders may
  /// belong to another process.
  Future<void> _clean() async {
    final limit = DateTime.now().subtract(const Duration(days: 1));
    await for (final entry in directory.list()) {
      if (entry is Directory &&
          entry.path.contains('/.download-') &&
          (await entry.stat()).modified.isBefore(limit)) {
        await entry.delete(recursive: true);
      }
    }
  }

  Stream<int> _install(
    TextModel model,
    ModelFile file,
    ModelSource source,
  ) async* {
    final staging = await directory.createTemp('.download-');
    try {
      final staged = File('${staging.path}/model.onnx');
      Object? failure;
      for (final source in {source, ...ModelSource.values}) {
        try {
          await for (final received in _fetch(
            address(model, file, source),
            staged,
            file.bytes,
          )) {
            yield received;
          }
          await _verify(staged, file.sha256);
          failure = null;
          break;
        } on Exception catch (error) {
          failure = failure == null
              ? '${source.label}: $error'
              : '$failure\n${source.label}: $error';
        }
      }
      if (failure != null) {
        throw StateError('Could not download ${model.product}. $failure');
      }
      await staged.rename(_file(model, file.part).path);
    } finally {
      await staging.delete(recursive: true);
    }
  }

  Stream<int> _fetch(Uri uri, File target, int bytes) async* {
    const stalled = Duration(seconds: 30);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    final output = await target.open(mode: .write);
    try {
      final request = await client.getUrl(uri).timeout(stalled);
      final response = await request.close().timeout(stalled);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      var received = 0;
      var reported = 0;
      await for (final chunk in response.timeout(stalled)) {
        received += chunk.length;
        if (received > bytes) throw const FormatException('Unexpected size');
        await output.writeFrom(chunk);
        // Enough for a smooth bar without a rebuild per network packet.
        if (received - reported > 200000) yield reported = received;
      }
      await output.flush();
    } finally {
      client.close(force: true);
      await output.close();
    }
  }

  Future<void> _verify(File file, String sha256) async {
    final result = await runCommand('sha256sum', [
      file.path,
    ], timeout: const Duration(seconds: 30));
    if (result.exitCode != 0 ||
        !(result.stdout as String).startsWith('$sha256 ')) {
      throw const FormatException('The checksum does not match');
    }
  }
}
