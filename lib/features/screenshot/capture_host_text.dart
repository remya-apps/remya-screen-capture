part of 'capture_host.dart';

/// Extracts text from a selection and shows the result.
mixin _TextCapture on State<CaptureHost> {
  CaptureSession? get _session;
  int get _revision;
  bool get _closing;
  int? get _resultView;
  set _resultView(int? id);
  int? get _panelView;
  set _panelView(int? id);
  bool get _resultOpeningEditor;
  set _resultOpeningEditor(bool opening);
  bool _current(int revision);
  Future<void> _capture(CaptureRequest request);
  Future<void> _endCapture();
  Future<void> _quit();
  Future<void> _showError(String message);
  Future<void> _openLink(Uri link);
  Future<void> _showResultView(
    CaptureMonitor output,
    double height,
    Widget child, {
    double width,
  });
  void _setView(int id, Widget child);
  Future<void> _removeView(int id);
  Future<void> _floatPanel(int id, String output, String title, Size size);

  late final _models = TextModelStore();
  Future<TextPreferences> _textPreferences = Future.value(
    const TextPreferences(),
  );
  StreamSubscription<double>? _modelDownload;

  /// Canceled extractions must not report anything.
  int _extraction = 0;

  Future<TextPreferences> _readTextPreferences() async {
    try {
      return await TextPreferences.read();
    } catch (error) {
      debugPrint(
        'Could not read text recognition settings. ${_message(error)}',
      );
      return const TextPreferences();
    }
  }

  void _cancelExtraction() {
    _extraction++;
    _modelDownload?.cancel().ignore();
    _modelDownload = null;
  }

  Future<void> _extractText(
    Uint8List png,
    CaptureSession session,
    int revision,
  ) async {
    final run = ++_extraction;
    bool current() =>
        _current(revision) && _session == session && run == _extraction;
    final output = session.active.monitor;
    final preferences = await _textPreferences;
    final installed = await _models.installed();
    if (!current()) return;
    if (installed.isEmpty) {
      session.setExtraction(TextModelNeeded(preferences.model));
      return;
    }
    final model = installed.contains(preferences.model)
        ? preferences.model
        : installed.first;
    var regions = <rust.TextRegion>[];
    void showProgress() => session.setExtraction(
      RecognizingText([
        for (final region in regions)
          Rect.fromLTWH(
            region.x.toDouble(),
            region.y.toDouble(),
            region.width.toDouble(),
            region.height.toDouble(),
          ),
      ]),
    );
    // Quick results must not flash a progress message.
    final delay = Timer(const Duration(milliseconds: 300), () {
      if (current()) showProgress();
    });
    final List<rust.TextLine> lines;
    try {
      regions = await rust.detectText(png: png, model: _models.detector(model));
      if (!current()) return;
      if (!delay.isActive) showProgress();
      lines = await _recognize(png, regions, model);
    } catch (_) {
      if (current()) rethrow;
      return;
    } finally {
      delay.cancel();
    }
    if (!current()) return;
    if (lines.isEmpty) {
      session.setBusy(false, error: 'No text found');
      return;
    }
    await _endCapture();
    if (!_current(revision)) return;
    await _showText(output, png, lines, model, preferences);
  }

  Future<List<rust.TextLine>> _recognize(
    Uint8List png,
    List<rust.TextRegion> regions,
    TextModel model,
  ) => rust.recognizeText(
    png: png,
    regions: regions,
    model: _models.recognizer(model),
    tiny: model == .tiny,
  );

  void _downloadModel() {
    final session = _session;
    final needed = session?.extraction;
    if (session == null ||
        needed is! TextModelNeeded ||
        needed.progress != null) {
      return;
    }
    final model = needed.model;
    final run = _extraction;
    session.setExtraction(TextModelNeeded(model, progress: 0));
    void whenCurrent(VoidCallback action) {
      if (_session == session && run == _extraction) action();
    }

    unawaited(
      _textPreferences.then(
        (preferences) => whenCurrent(() {
          _modelDownload = _models
              .download(model, preferences.source)
              .listen(
                (progress) => whenCurrent(
                  () => session.setExtraction(
                    TextModelNeeded(model, progress: progress),
                  ),
                ),
                onError: (Object error) => whenCurrent(
                  () => session.setExtraction(
                    TextModelNeeded(model, error: _message(error)),
                  ),
                ),
                onDone: () => whenCurrent(() {
                  _modelDownload = null;
                  session.setBusy(false);
                  unawaited(_capture(session.request(.extractText)));
                }),
                cancelOnError: true,
              );
        }),
      ),
    );
  }

  Future<void> _openTextSettings() async {
    try {
      await openCaptureSettings(page: 'text-recognition');
    } catch (error) {
      _session?.setBusy(false, error: _message(error));
      return;
    }
    await _quit();
  }

  Future<void> _showText(
    CaptureMonitor output,
    Uint8List png,
    List<rust.TextLine> lines,
    TextModel model,
    TextPreferences preferences,
  ) async {
    final revision = _revision;
    final layout = preferences.layout ?? detectLayout(lines);
    String? copyError;
    if (preferences.action != .openOnly) {
      try {
        await rust.copyText(
          text: arrangeText(
            lines,
            layout,
            restoreSymbols: preferences.restoreSymbols,
          ).text,
        );
      } catch (error) {
        copyError = _message(error);
      }
    }
    if (!_current(revision)) return;
    if (preferences.action == .copyOnly && copyError == null) {
      await _quit();
      return;
    }
    Future<void> review(TextLayout layout) =>
        _showTextPanel(output, png, lines, layout, model, preferences);
    if (preferences.action == .openOnly) {
      await review(layout);
      return;
    }
    await _showResultView(
      output,
      TextResult.height,
      TextResult(
        lines: lines,
        layout: layout,
        restoreSymbols: preferences.restoreSymbols,
        copyError: copyError,
        onCopy: (text) => rust.copyText(text: text),
        onEdit: (layout) => unawaited(_reviewResult(() => review(layout))),
        onOpen: (link) => unawaited(_openLink(link)),
        onClose: () {
          if (!_resultOpeningEditor) unawaited(_quit());
        },
      ),
      width: TextResult.width,
    );
  }

  Future<void> _reviewResult(Future<void> Function() review) async {
    final id = _resultView;
    if (id == null || _resultOpeningEditor || _closing) return;
    _resultOpeningEditor = true;
    try {
      await review();
    } catch (error) {
      await _showError(_message(error));
    } finally {
      _resultOpeningEditor = false;
      _resultView = null;
      await _removeView(id);
    }
  }

  Future<void> _showTextPanel(
    CaptureMonitor output,
    Uint8List png,
    List<rust.TextLine> lines,
    TextLayout layout,
    TextModel model,
    TextPreferences preferences,
  ) async {
    final revision = _revision;
    final image = await _decodePng(png);
    final imageSize = Size(image.width.toDouble(), image.height.toDouble());
    image.dispose();
    final installed = await _models.installed();
    if (!_current(revision)) return;
    final id = await openCaptureWindow(
      'textPanel',
      height: TextReviewPanel.size.height.toInt(),
    );
    if (!_current(revision)) {
      await changeCaptureWindow('close', id);
      return;
    }
    _panelView = id;
    try {
      _setView(
        id,
        TextReviewPanel(
          png: png,
          imageSize: imageSize,
          lines: lines,
          layout: layout,
          restoreSymbols: preferences.restoreSymbols,
          model: model,
          models: {...installed, model}.toList()
            ..sort((a, b) => a.index.compareTo(b.index)),
          onRecognize: (model) async => _recognize(
            png,
            await rust.detectText(png: png, model: _models.detector(model)),
            model,
          ),
          onCopy: (text) => rust.copyText(text: text),
          onOpenSettings: () => openCaptureSettings(page: 'text-recognition'),
          onClose: () => unawaited(_quit()),
          onMoveWindow: () => unawaited(changeCaptureWindow('beginMove', id)),
        ),
      );
      await changeCaptureWindow('show', id);
    } catch (_) {
      _panelView = null;
      await _removeView(id);
      rethrow;
    }
    if (!_current(revision) || _panelView != id) return;
    unawaited(
      _floatPanel(
        id,
        output.name,
        "Remy'a Extracted Text",
        TextReviewPanel.size,
      ),
    );
  }
}
