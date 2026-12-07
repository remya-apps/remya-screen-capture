import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:material_ui/material_ui.dart';

import '../../capture_windows.dart';
import '../../hyprland_capture_rendering.dart';
import '../../process_command.dart';
import '../../src/rust_bridge/api.dart' as rust;
import '../../src/rust_bridge/frb_generated.dart';
import '../capture_controls/capture_buttons.dart';
import '../capture_controls/capture_icon.dart';
import '../color_picker/color_data.dart';
import '../color_picker/color_result_panel.dart';
import '../image_editor/image_editor.dart';
import '../settings/open_settings.dart';
import '../text_recognition/text_layout.dart';
import '../text_recognition/text_models.dart';
import '../text_recognition/text_preferences.dart';
import '../text_recognition/text_result.dart';
import '../text_recognition/text_review_panel.dart';
import 'capture_geometry.dart';
import 'capture_overlay.dart';
import 'capture_result.dart';
import 'capture_session.dart';
import 'qr_result.dart';
import 'screenshot_name.dart';

part 'capture_host_text.dart';

class CaptureHost extends StatefulWidget {
  const CaptureHost({
    super.key,
    this.initialMode = .region,
    this.captureCurrentScreen = false,
    this.onFinished,
    this.onStartupRetryChanged,
  });

  final ValueChanged<VoidCallback?>? onStartupRetryChanged;
  final CaptureMode initialMode;
  final bool captureCurrentScreen;
  final Future<void> Function()? onFinished;

  @override
  State<CaptureHost> createState() => _CaptureHostState();
}

class _CaptureHostState extends State<CaptureHost>
    with WidgetsBindingObserver, _TextCapture {
  final _widgets = <int, Widget>{};
  final _overlays = <String, int>{};
  final _closeRequests = ValueNotifier(0);
  final _colors = ColorPickerStore();
  Future<ColorPickerPreferences?>? _colorPreferences;
  bool _colorUppercase = true;
  @override
  int? _panelView;
  Timer? _colorToastTimer;
  Future<List<Uint8List>>? _freezing;
  static final Future<void> _backend = _initializeBackend();
  RandomAccessFile? _captureLock;
  @override
  CaptureSession? _session;
  _ScrollRun? _scrollRun;
  int? _editorView;
  @override
  int? _resultView;
  int? _keyboardView;
  int? _confinedView;
  ui.Image? _resultImage;
  String? _editorPath;
  @override
  int _revision = 0;
  Completer<void>? _starting;
  bool _cancelingForLayout = false;
  bool _errorVisible = false;
  @override
  bool _closing = false;
  @override
  bool _resultOpeningEditor = false;
  Future<String> _fileNameTemplate = Future.value(defaultFileNameTemplate);
  Future<void> _inputQueue = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    captureWindows.setMethodCallHandler(_nativeEvent);
    unawaited(_start());
  }

  static Future<void> _initializeBackend() async {
    final bundle = File(Platform.resolvedExecutable).parent.path;
    await ScreenshotRustLib.init(
      externalLibrary: ExternalLibrary.open('$bundle/lib/libremya_capture.so'),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    captureWindows.setMethodCallHandler(null);
    _closeRequests.dispose();
    _colorToastTimer?.cancel();
    _modelDownload?.cancel().ignore();
    _resultImage?.dispose();
    _disposeSession();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => CaptureViews(_widgets);

  Future<Object?> _nativeEvent(MethodCall call) async {
    switch (call.method) {
      case 'outputsChanged':
        if (_colorToastTimer?.isActive == true) {
          await _quit();
        } else if (!_closing &&
            !_cancelingForLayout &&
            (_starting != null || _session != null)) {
          _cancelingForLayout = true;
          _revision++;
          debugPrint(
            'Canceling screenshot because the display layout changed.',
          );
          // Let startup release any overlay it is still creating before teardown.
          await _starting?.future;
          await _quit();
        }
      case 'overlayEscape':
        await _back();
      case 'closeRequested':
        final id = (call.arguments as Map?)?['id'];
        if (_errorVisible || (_panelView != null && id == _panelView)) {
          await _quit();
        } else {
          // Native close and the editor's Close button use the same dirty check.
          _closeRequests.value++;
        }
      case 'closed':
        final id = (call.arguments as Map?)?['id'];
        if (_panelView != null && id == _panelView) await _quit();
    }
    return null;
  }

  Future<void> _start() async {
    if (_closing || _cancelingForLayout || _starting != null) return;
    widget.onStartupRetryChanged?.call(null);
    final revision = ++_revision;
    final starting = _starting = Completer<void>();
    final captureCurrentScreen = widget.captureCurrentScreen;
    final frozen = <FrozenOutput>[];
    var handedOff = false;
    try {
      if (!await _lockCapture()) {
        await _quit();
        return;
      }
      if (!_current(revision)) return;
      if (widget.initialMode != .color) {
        _fileNameTemplate = readFileNameTemplate().catchError((Object error) {
          debugPrint('Could not read screenshot settings. ${_message(error)}');
          return defaultFileNameTemplate;
        });
      }
      if (widget.initialMode == .color) {
        _colorUppercase = true;
        _colorPreferences = _readColorPreferences(revision);
      } else if (!captureCurrentScreen) {
        _textPreferences = _readTextPreferences();
      }
      if (widget.onFinished != null && !captureCurrentScreen) {
        await captureWindows.invokeMethod<void>('prefetch');
      }
      final editor = _editorView;
      if (_errorVisible && editor != null) {
        _errorVisible = false;
        await changeCaptureWindow('hide', editor);
      }
      final (snapshot, connected) = await (
        _backend
            .then(
              (_) => captureCurrentScreen ? null : rust.takeStartupCapture(),
            )
            .timeout(const Duration(seconds: 3), onTimeout: () => null),
        captureWindows.invokeListMethod<String>('outputs'),
      ).wait;
      final (allMonitors, windows, cursor) = await (
        readMonitors(snapshot: snapshot?.monitors),
        captureCurrentScreen
            ? Future.value(const <CaptureWindow>[])
            : readWindows(snapshot: snapshot?.windows),
        readCursor(snapshot: snapshot?.cursor),
      ).wait;
      final monitors = allMonitors
          .where((monitor) => connected?.contains(monitor.name) ?? false)
          .toList();
      if (monitors.isEmpty) {
        throw StateError('No Hyprland output supports the capture overlay.');
      }
      if (!_current(revision)) return;
      final activeMonitor = monitors.firstWhere(
        (monitor) => cursor != null && monitor.bounds.contains(cursor),
        orElse: () => monitors.firstWhere(
          (monitor) => monitor.focused,
          orElse: () => monitors.first,
        ),
      );
      final targets = captureCurrentScreen ? [activeMonitor] : monitors;
      final prefetched = {
        for (final frame in snapshot?.frames ?? <rust.StartupFrame>[])
          frame.name: frame.png,
      };
      final freezing = _freezing =
          targets.every((monitor) => prefetched.containsKey(monitor.name))
          ? Future.value([
              for (final monitor in targets) prefetched[monitor.name]!,
            ])
          : _freeze(targets);
      final List<Uint8List> frames;
      try {
        frames = await freezing;
      } finally {
        _freezing = null;
      }
      if (!_current(revision)) return;
      if (captureCurrentScreen) {
        await _deliver(frames.single, activeMonitor, .copy);
        return;
      }
      final needsPixels = widget.initialMode == .color;
      for (final (index, monitor) in monitors.indexed) {
        final png = frames[index];
        if (needsPixels) {
          final pixelBuffer = await rust.decodeRgba(png: png);
          frozen.add(
            FrozenOutput(monitor, png, null, null, pixelBuffer: pixelBuffer),
          );
        } else {
          final image = await _decodePng(png);
          frozen.add(FrozenOutput(monitor, png, image, null));
        }
      }
      if (!_current(revision)) return;
      final active = frozen.firstWhere(
        (output) => output.monitor == activeMonitor,
      );
      final session = CaptureSession(
        frozen,
        windows,
        active,
        mode: widget.initialMode,
        uppercaseHex: _colorUppercase,
      );
      if (cursor != null && active.monitor.bounds.contains(cursor)) {
        session.hover(
          active,
          cursor - active.monitor.bounds.topLeft,
          active.monitor.bounds.size,
        );
      } else if (session.mode == .color) {
        session.nudgeColor(Offset.zero);
      }
      _session = session;
      handedOff = true;
      for (final output in frozen) {
        final id = await openCaptureWindow('overlay', output: output.name);
        if (!_current(revision)) {
          await changeCaptureWindow('close', id);
          return;
        }
        _overlays[output.name] = id;
        final native = await setFrozenBackground(id, output.png);
        if (!native && output.image == null) {
          output.image = await _decodePng(output.png);
        }
        if (native &&
            (widget.initialMode == .color || widget.initialMode == .window)) {
          // Color picker samples PixelBuffer pixels; window mode only highlights rects.
          output.releaseImage();
        }
        if (!_current(revision)) return;
        _setView(
          id,
          CaptureOverlay(
            session: session,
            output: output,
            nativeBackground: native,
            onCapture: (request) => unawaited(_capture(request)),
            onPickColor: (sample, {required keepPicking}) =>
                unawaited(_pickColor(sample, keepPicking: keepPicking)),
            onColorHistory: () => unawaited(_showColorHistory()),
            onScroll: () => unawaited(_startScrolling()),
            onBack: () => unawaited(_back()),
            onDone: () => unawaited(_finishScrolling()),
            onDownloadModel: _downloadModel,
            onTextSettings: () => unawaited(_openTextSettings()),
          ),
        );
      }
      await _configureInput(session);
      if (!_current(revision)) return;
      session.addListener(_syncOverlayInput);
      await Future.wait([
        for (final id in _overlays.values.toList())
          changeCaptureWindow('show', id),
      ]);
    } catch (error) {
      if (!_current(revision)) return;
      final message = 'Could not start screen capture. ${_message(error)}';
      debugPrint(message);
      try {
        await _endCapture();
      } catch (closeError) {
        debugPrint('Closing screenshot overlays: ${_message(closeError)}');
        await _quit();
        return;
      }
      await _releaseCaptureLock();
      if (!_current(revision)) return;
      await _showError(message);
      if (_current(revision)) {
        widget.onStartupRetryChanged?.call(() => unawaited(_start()));
      }
    } finally {
      if (!handedOff) {
        for (final output in frozen) {
          output.dispose();
        }
      }
      _starting = null;
      starting.complete();
    }
  }

  Future<ColorPickerPreferences?> _readColorPreferences(int revision) async {
    try {
      final preferences = await _colors.readPreferences();
      if (!_current(revision)) return null;
      _colorUppercase = preferences.uppercase;
      _session?.setUppercaseHex(preferences.uppercase);
      return preferences;
    } catch (error) {
      debugPrint('Could not read color picker settings. ${_message(error)}');
      return null;
    }
  }

  Future<List<Uint8List>> _freeze(List<CaptureMonitor> monitors) async {
    final shader = await HyprlandCaptureRendering.suspend(hardwareCursor: true);
    try {
      return await Future.wait(
        monitors.map((monitor) => rust.captureOutput(name: monitor.name)),
      );
    } finally {
      await shader.restore();
    }
  }

  Future<void> _pickColor(
    PickedColor picked, {
    required bool keepPicking,
  }) async {
    final session = _session;
    if (session == null || session.mode != .color || session.busy) return;
    final revision = _revision;
    final output = session.active.monitor;
    session.setBusy(true);
    final preferences = await _colorPreferences;
    if (!_current(revision)) return;
    List<PickedColor> history = [];
    String? error = preferences == null
        ? 'Color picker settings are unavailable. '
              'Automatic copy and history are paused.'
        : null;
    if (preferences != null && preferences.historySize > 0) {
      try {
        history = await _colors.add(picked, preferences.historySize);
      } catch (exception) {
        error = 'Could not save the color to history. ${_message(exception)}';
      }
    }
    if (!_current(revision)) return;
    if (keepPicking) {
      session.setBusy(false, error: error);
      return;
    }
    ColorFormat? copied;
    try {
      await _endCapture();
      if (!_current(revision)) return;
      if (preferences != null && preferences.action != .openOnly) {
        final format = preferences.defaultFormat;
        try {
          await rust.copyText(
            text: format.format(picked.color, uppercase: preferences.uppercase),
          );
          copied = format;
        } catch (exception) {
          final failure = _message(exception);
          error = error == null ? failure : '$error $failure';
        }
      }
      if (!_current(revision)) return;
      await _showColorResult(
        output,
        picked,
        history,
        preferences ??
            ColorPickerPreferences(action: .openOnly, historySize: 0),
        copied: copied,
        error: error,
        toast: preferences?.action == .copyOnly && error == null,
      );
    } catch (exception) {
      if (_current(revision)) await _showError(_message(exception));
    }
  }

  Future<void> _showColorHistory() async {
    final session = _session;
    if (session == null || session.mode != .color || session.busy) return;
    final revision = _revision;
    final output = session.active.monitor;
    session.setBusy(true);
    try {
      final preferences = await _colorPreferences;
      if (!_current(revision)) return;
      if (preferences == null) {
        session.setBusy(false, error: 'Could not read color picker settings.');
        return;
      }
      final history = await _colors.readHistory(limit: preferences.historySize);
      if (!_current(revision)) return;
      if (history.isEmpty) {
        session.setBusy(false, error: 'No colors in history yet.');
        return;
      }
      await _endCapture();
      if (_current(revision)) {
        await _showColorResult(output, history.first, history, preferences);
      }
    } catch (error) {
      if (!_current(revision)) return;
      if (_session == session) {
        session.setBusy(false, error: _message(error));
      } else {
        await _showError(_message(error));
      }
    }
  }

  Future<void> _showColorResult(
    CaptureMonitor output,
    PickedColor picked,
    List<PickedColor> history,
    ColorPickerPreferences preferences, {
    ColorFormat? copied,
    String? error,
    bool toast = false,
  }) async {
    final revision = _revision;
    final height = ColorResultPanel.preferredHeight(preferences)
        .ceil()
        .clamp(340, math.max(340, output.bounds.height.toInt() - 16))
        .toInt();
    final id = toast
        ? await openCaptureWindow('result', output: output.name)
        : await openCaptureWindow('colorPanel', height: height);
    if (!_current(revision)) {
      await changeCaptureWindow('close', id);
      return;
    }
    _panelView = id;
    try {
      if (toast) {
        final size = output.bounds.size;
        final width = math.min(480.0, size.width - 16);
        final bounds = Rect.fromLTWH(
          (size.width - width) / 2,
          math.max(8, size.height - 120),
          width,
          64,
        );
        _setView(
          id,
          LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                Positioned.fromRect(
                  rect: scaleRect(bounds, size, constraints.biggest),
                  child: ColorCopyToast(
                    picked: picked,
                    preferences: preferences,
                    onDetails: () => unawaited(
                      _continueColorResult(
                        id,
                        () => _showColorResult(
                          output,
                          picked,
                          history,
                          preferences,
                          copied: copied,
                        ),
                      ),
                    ),
                    onClose: () => unawaited(_quit()),
                  ),
                ),
              ],
            ),
          ),
        );
        await setCaptureInput(id, [bounds], 'none');
      } else {
        _setView(
          id,
          ColorResultPanel(
            picked: picked,
            history: history,
            preferences: preferences,
            copied: copied,
            error: error,
            onCopy: (text) => rust.copyText(text: text),
            onRemember: (entry) => preferences.historySize == 0
                ? Future.value(<PickedColor>[])
                : _colors.add(entry, preferences.historySize),
            onDelete: (entry) => _colors.remove(entry, preferences.historySize),
            onOpenSettings: () => openCaptureSettings(page: 'color-picker'),
            onPickAgain: () => unawaited(_continueColorResult(id, _start)),
            onClose: () => unawaited(_quit()),
            onMoveWindow: () => unawaited(changeCaptureWindow('beginMove', id)),
          ),
        );
      }
      await changeCaptureWindow('show', id);
      if (!_current(revision) || _panelView != id) return;
      if (toast) {
        _colorToastTimer = Timer(
          const Duration(seconds: 4),
          () => unawaited(_quit()),
        );
      } else {
        unawaited(
          _floatPanel(
            id,
            output.name,
            "Remy'a Color Picker",
            Size(640, height.toDouble()),
          ),
        );
      }
    } catch (_) {
      if (_panelView == id) {
        _panelView = null;
        await _removeView(id);
      }
      rethrow;
    }
  }

  @override
  Future<void> _floatPanel(
    int id,
    String output,
    String title,
    Size size,
  ) async {
    // The first rendered frame maps the toplevel after the show request.
    final revision = _revision;
    final script =
        """
for _, w in ipairs(hl.get_windows()) do
  if w.pid == $pid and w.initial_title == ${jsonEncode(title)} and w.monitor then
    hl.dispatch(hl.dsp.window.float({ window = w, action = "set" }))
    if w.monitor.name ~= ${jsonEncode(output)} then
      hl.dispatch(hl.dsp.window.move({ window = w, monitor = ${jsonEncode(output)} }))
    end
    hl.dispatch(hl.dsp.window.resize({ window = w, x = ${size.width.round()}, y = ${size.height.round()} }))
    hl.dispatch(hl.dsp.window.center({ window = w }))
    return "mapped"
  end
end
return "pending"
""";
    try {
      for (
        var attempt = 0;
        _panelView == id && _current(revision) && attempt < 20;
        attempt++
      ) {
        final result = await runCommand('hyprctl', [
          'repl',
          script,
        ], timeout: const Duration(milliseconds: 500));
        if (result.exitCode == 0 &&
            result.stdout.toString().trim() == 'mapped') {
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      if (_panelView == id && _current(revision)) {
        debugPrint('Could not set the $title window to float.');
      }
    } catch (error) {
      debugPrint('Setting the $title window to float: ${_message(error)}');
    }
  }

  Future<void> _continueColorResult(
    int id,
    Future<void> Function() next,
  ) async {
    if (_panelView != id || _closing) return;
    _panelView = null;
    _colorToastTimer?.cancel();
    try {
      await _removeView(id);
      if (mounted && !_closing) await next();
    } catch (error) {
      await _showError(_message(error));
    }
  }

  Future<bool> _lockCapture() async {
    _captureLock ??= await tryCaptureLock();
    return _captureLock != null;
  }

  Future<void> _releaseCaptureLock() async {
    final lock = _captureLock;
    _captureLock = null;
    await lock?.close();
  }

  @override
  bool _current(int revision) => mounted && !_closing && revision == _revision;

  @override
  Future<void> _capture(CaptureRequest request) async {
    final session = _session;
    if (session == null || session.busy || session.scroll != null) return;
    final revision = _revision;
    // A click reads text or QR codes of the window under it.
    if (request.action case final action && (.extractText || .scanQr)) {
      session.selectClicked();
      request = session.request(action);
    }
    session.setBusy(true);
    try {
      final rect = request.rect;
      final window = request.window;
      final Uint8List png;
      if (window != null) {
        png = await rust.captureWindow(stableId: window.id);
      } else if (rect == (Offset.zero & request.output.size)) {
        png = request.output.png;
      } else {
        png = await rust.cropPng(
          png: request.output.png,
          x: rect.left.toInt(),
          y: rect.top.toInt(),
          width: rect.width.toInt(),
          height: rect.height.toInt(),
        );
      }
      if (!_current(revision)) return;
      if (request.action == .scanQr) {
        await _scanQr(png, request, session, revision);
      } else if (request.action == .extractText) {
        await _extractText(png, session, revision);
      } else {
        await _deliver(png, request.output.monitor, request.action);
      }
    } catch (error) {
      if (_current(revision) && _session == session) {
        session.setBusy(false, error: _windowError(request, error));
      } else if (_current(revision)) {
        await _showError(_message(error));
      }
    }
  }

  String _windowError(CaptureRequest request, Object error) =>
      request.window == null
      ? _message(error)
      : 'Could not capture the window. Select a window and try again. ${_message(error)}';

  Future<void> _startScrolling() async {
    final session = _session;
    final rect = session?.selection;
    if (session == null || rect == null || session.busy || _scrollRun != null) {
      return;
    }
    final revision = _revision;
    final output = session.active;
    final panel = placeScrollPanel(
      output.monitor,
      scaleRect(rect, output.size, output.monitor.bounds.size),
      session.outputs.map((output) => output.monitor),
    );
    if (panel == null) {
      session.setBusy(
        false,
        error:
            'Make the selection smaller to leave room for the scrolling panel.',
      );
      return;
    }
    if (rect.height < 81) {
      session.setBusy(
        false,
        error: 'Select at least 81 pixels of scrollable content.',
      );
      return;
    }
    session.setBusy(true);
    final _ScrollRun run;
    try {
      // Live frames must match the content: no screen shader, no cursor.
      run = _ScrollRun(
        await HyprlandCaptureRendering.suspend(hardwareCursor: true),
      );
    } catch (error) {
      if (_current(revision)) session.setBusy(false, error: _message(error));
      return;
    }
    if (!_current(revision)) {
      await run.rendering.restore();
      return;
    }
    _scrollRun = run;
    session.setScroll((
      panel: panel,
      frames: 0,
      width: rect.width.toInt(),
      height: rect.height.toInt(),
      png: null,
      message: 'Starting…',
      ready: false,
    ));
    try {
      await _configureInput(session);
      // Let the overlay replace the frozen screenshot before the first frame.
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!_current(revision) || _scrollRun != run) return;
      final capture = await rust.beginScroll(
        output: output.name,
        x: rect.left.toInt(),
        y: rect.top.toInt(),
        width: rect.width.toInt(),
        height: rect.height.toInt(),
      );
      if (!_current(revision) || _scrollRun != run) {
        capture.dispose();
        return;
      }
      run.capture = capture;
      _showScroll(session, await capture.seed(), _scrollingMessage);
      session.setBusy(false);
      run.loop = _runScroll(run, session);
    } catch (error) {
      if (!_current(revision) || _scrollRun != run) return;
      _stopScroll();
      session.setScroll(null);
      session.setBusy(false, error: _message(error));
      await _configureInput(session);
    }
  }

  static const _scrollingMessage =
      'Scrolling automatically. Select Done to stop early.';

  Future<void> _runScroll(_ScrollRun run, CaptureSession session) async {
    while (_scrollRun == run && !run.finishing) {
      final rust.ScrollUpdate update;
      try {
        update = await run.capture!.step();
      } catch (error) {
        if (_scrollRun == run && !run.finishing) {
          _showScroll(
            session,
            null,
            'Scrolling stopped. ${_message(error)} Select Done to keep the captured part.',
            stopped: true,
          );
        }
        return;
      }
      if (_scrollRun != run || run.finishing) return;
      switch (update.status) {
        case .appended:
          _showScroll(session, update, _scrollingMessage);
        case .end || .full:
          _showScroll(
            session,
            update,
            update.status == .end
                ? 'Reached the end of the content.'
                : 'Reached the maximum image size.',
            stopped: true,
          );
          unawaited(_finishScrolling());
          return;
        case .noMatch:
          _showScroll(
            session,
            update,
            'Could not line up the scrolled content. Select Done to keep the captured part.',
            stopped: true,
          );
          return;
      }
    }
  }

  void _showScroll(
    CaptureSession session,
    rust.ScrollUpdate? update,
    String message, {
    bool stopped = false,
  }) {
    final previous = session.scroll;
    if (previous == null) return;
    session.setScroll((
      panel: previous.panel,
      frames: update?.frames ?? previous.frames,
      width: update?.width ?? previous.width,
      height: update?.height ?? previous.height,
      png: update?.preview ?? previous.png,
      message: message,
      ready: stopped,
    ));
  }

  Future<void> _finishScrolling() async {
    final run = _scrollRun;
    final session = _session;
    final capture = run?.capture;
    if (run == null || capture == null || session == null || run.finishing) {
      return;
    }
    final revision = _revision;
    run.finishing = true;
    session.setBusy(true);
    try {
      // Stop after the scroll step in flight, keeping what it stitched.
      await run.loop;
      final png = await capture.finish();
      if (_current(revision)) {
        await _deliver(png, session.active.monitor, .copy);
      }
    } catch (error) {
      if (!_current(revision)) return;
      if (_session == session && session.scroll != null) {
        run.finishing = false;
        session.setBusy(false);
        _showScroll(session, null, _message(error), stopped: true);
      } else {
        await _showError(_message(error));
      }
    }
  }

  Future<void> _back() async {
    final session = _session;
    if (session == null || _scrollRun?.finishing == true) return;
    if (session.scroll != null) {
      _stopScroll();
      session.setScroll(null);
      session.setBusy(false);
      await _configureInput(session);
    } else if (session.extraction != null) {
      _cancelExtraction();
      session.setBusy(false);
    } else if (session.busy) {
      return;
    } else if (session.mode == .color) {
      await _quit();
    } else if (session.selection != null) {
      session.clearSelection();
    } else if (session.dragging) {
      session.cancelDrag();
      session.endToolbarDrag();
    } else {
      await _quit();
    }
  }

  void _stopScroll() {
    final run = _scrollRun;
    _scrollRun = null;
    if (run == null) return;
    run.finishing = true;
    run.capture?.dispose();
    unawaited(run.rendering.restore().catchError((Object _) {}));
  }

  void _syncOverlayInput() {
    final session = _session;
    if (session == null || session.scroll != null) return;
    _setConfinedView(_overlays[session.confinedOutput?.name]);
    final target = _overlays[session.active.name];
    if (_keyboardView == target) return;
    unawaited(
      _configureInput(session).catchError((Object error) {
        if (_session == session) session.setBusy(false, error: _message(error));
      }),
    );
  }

  void _setConfinedView(int? id) {
    final previous = _confinedView;
    if (previous == id) return;
    _confinedView = id;
    if (previous != null) {
      unawaited(changeCaptureWindow('releasePointer', previous));
    }
    if (id != null) unawaited(changeCaptureWindow('confinePointer', id));
  }

  Future<void> _configureInput(CaptureSession session) {
    final panel = session.scroll?.panel;
    final target = panel?.output ?? session.active.name;
    _keyboardView = _overlays[target];
    final overlays = Map.of(_overlays);
    // Releasing the previous exclusive surface first gives the new one focus.
    final ordered = overlays.entries.toList()
      ..sort(
        (a, b) => (a.key == target ? 1 : 0).compareTo(b.key == target ? 1 : 0),
      );
    final update = _inputQueue.then((_) async {
      for (final entry in ordered) {
        if (_session != session ||
            session.scroll?.panel != panel ||
            _keyboardView != overlays[target]) {
          return;
        }
        final rects = panel == null
            ? null
            : panel.output == entry.key
            ? [panel.rect]
            : <Rect>[];
        try {
          await setCaptureInput(
            entry.value,
            rects,
            entry.key == target ? 'exclusive' : 'none',
            frozen: panel == null,
          );
        } on PlatformException {
          if (_session == session && !_closing) rethrow;
        }
      }
    });
    _inputQueue = update.catchError((Object _) {});
    return update;
  }

  @override
  Future<void> _endCapture() async {
    _setConfinedView(null);
    final ids = _overlays.values.toList();
    _overlays.clear();
    _keyboardView = null;
    final session = _session;
    _session = null;
    _stopScroll();
    unawaited(
      _backend
          .then((_) => rust.clearStartupCapture())
          .catchError((Object _) {}),
    );
    session?.removeListener(_syncOverlayInput);
    if (mounted && ids.isNotEmpty) setState(() => ids.forEach(_widgets.remove));
    try {
      for (final id in ids) {
        await changeCaptureWindow('close', id);
      }
    } finally {
      _releaseSession(session);
    }
    // Clipboard owners and result windows can outlive the selection.
    if (session != null) await _releaseCaptureLock();
  }

  void _disposeSession() {
    _setConfinedView(null);
    _stopScroll();
    final session = _session;
    _session = null;
    session?.removeListener(_syncOverlayInput);
    _releaseSession(session);
  }

  void _releaseSession(CaptureSession? session) {
    if (session == null) return;
    session.dispose();
    for (final output in session.outputs) {
      output.dispose();
    }
  }

  Future<void> _deliver(
    Uint8List png,
    CaptureMonitor monitor,
    CaptureAction action,
  ) async {
    final revision = _revision;
    await _endCapture();
    await _releaseCaptureLock();
    if (!_current(revision)) return;
    final time = DateTime.now();
    // Read since the capture started, so this rarely waits.
    final template = await _fileNameTemplate;
    final image = await _decodePng(png);
    if (!_current(revision)) {
      image.dispose();
      return;
    }
    _resultImage = image;
    final name = screenshotFileName(
      template,
      time,
      width: image.width,
      height: image.height,
    );
    if (action == .edit) {
      await _showEditor(image, name);
    } else {
      final result = await CaptureResult.copyScreenshot(
        image: image,
        onCopy: () => rust.copyPng(png: png),
        onSave: () => _saveDefault(png, name),
        onEdit: () => unawaited(_editResult(image, name)),
        onClose: () {
          if (!_resultOpeningEditor) unawaited(_quit());
        },
      );
      if (_current(revision)) {
        await _showResultView(monitor, 66, result);
      }
    }
  }

  Future<void> _scanQr(
    Uint8List png,
    CaptureRequest request,
    CaptureSession session,
    int revision,
  ) async {
    final texts = await rust.scanQr(png: png);
    if (!_current(revision)) return;
    if (texts.isEmpty) {
      session.setBusy(false, error: 'No QR code found');
      return;
    }
    await _endCapture();
    if (!_current(revision)) return;
    String? copyError;
    try {
      await rust.copyText(text: texts.join('\n'));
    } catch (error) {
      copyError = _message(error);
    }
    if (!_current(revision)) return;
    await _showResultView(
      request.output.monitor,
      66,
      QrResult(
        texts: texts,
        copyError: copyError,
        onOpen: (link) => unawaited(_openLink(link)),
        onClose: () => unawaited(_quit()),
      ),
    );
  }

  @override
  Future<void> _openLink(Uri link) async {
    try {
      await Process.start('xdg-open', [link.toString()], mode: .detached);
    } catch (error) {
      await _showError('Could not open the link. ${_message(error)}');
      return;
    }
    await _quit();
  }

  @override
  Future<void> _showResultView(
    CaptureMonitor output,
    double height,
    Widget child, {
    double width = 590,
  }) async {
    final id = await openCaptureWindow('result', output: output.name);
    _resultView = id;
    final size = output.bounds.size;
    final boxWidth = math.min(width, size.width - 16);
    final box = Rect.fromLTWH(
      (size.width - boxWidth) / 2,
      math.max(8.0, size.height - height - 56),
      boxWidth,
      height,
    );
    _setView(
      id,
      LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Positioned.fromRect(
              rect: scaleRect(box, size, constraints.biggest),
              child: child,
            ),
          ],
        ),
      ),
    );
    await setCaptureInput(id, [box], 'onDemand');
    await changeCaptureWindow('show', id);
  }

  Future<void> _editResult(ui.Image image, String name) async {
    if (_resultOpeningEditor) return;
    _resultOpeningEditor = true;
    final id = _resultView;
    try {
      if (id != null) await changeCaptureWindow('hide', id);
      await _showEditor(
        image,
        '${name.substring(0, name.length - 4)}-edited.png',
      );
      if (id != null) await _removeView(id);
      _resultView = null;
    } catch (error) {
      if (id != null) await _removeView(id);
      _resultView = null;
      await _showError(_message(error));
    } finally {
      _resultOpeningEditor = false;
    }
  }

  Future<void> _showEditor(ui.Image image, String name) async {
    final id = _editorView ??= await openCaptureWindow('editor');
    _editorPath = null;
    _errorVisible = false;
    _setView(
      id,
      ImageEditor(
        image: image,
        initialName: name,
        onCopy: (png) => rust.copyPng(png: png),
        onCopyText: (text) => rust.copyText(text: text),
        onSave: (png, {required saveAs}) => _saveEdited(id, png, name, saveAs),
        onClose: () => unawaited(_quit()),
        closeRequests: _closeRequests,
        onMoveWindow: () => unawaited(changeCaptureWindow('beginMove', id)),
      ),
    );
    await changeCaptureWindow('show', id);
  }

  Future<String?> _saveEdited(
    int id,
    Uint8List png,
    String name,
    bool saveAs,
  ) async {
    final path = _editorPath;
    if (!saveAs) {
      final saved = path == null
          ? await _saveDefault(png, name)
          : await rust.savePng(
              png: png,
              path: path,
              replace: true,
              unique: false,
            );
      _editorPath = saved;
      return saved;
    }
    final location = await getSaveLocation(
      suggestedName: path?.split('/').last ?? name,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PNG image', extensions: ['png']),
      ],
      initialDirectory: path == null
          ? await _picturesDirectory()
          : File(path).parent.path,
    );
    if (location == null) return null;
    final chosen = location.path.toLowerCase().endsWith('.png')
        ? location.path
        : '${location.path}.png';
    final existing = await FileSystemEntity.type(chosen, followLinks: false);
    final replace = existing != FileSystemEntityType.notFound;
    if (replace) {
      final context = _editorContext.currentContext;
      if (context == null || !context.mounted) return null;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace this file?'),
          content: Text(chosen),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (confirm != true) return null;
    }
    if (!mounted || _editorView != id || _closing) return null;
    final saved = await rust.savePng(
      png: png,
      path: chosen,
      replace: replace,
      unique: false,
    );
    _editorPath = saved;
    return saved;
  }

  final _editorContext = GlobalKey();

  Future<String> _picturesDirectory() async {
    final path = await captureWindows.invokeMethod<String>('picturesDirectory');
    if (path != null && path.startsWith('/')) return path;
    final home = Platform.environment['HOME'];
    if (home == null || !home.startsWith('/')) {
      throw StateError('A home directory is required to save the screenshot.');
    }
    return '$home/Pictures';
  }

  Future<String> _saveDefault(Uint8List png, String name) async => rust.savePng(
    png: png,
    path: '${await _picturesDirectory()}/Screenshots/$name',
    replace: false,
    unique: true,
  );

  @override
  Future<void> _showError(String message) async {
    if (!mounted || _closing) return;
    _errorVisible = true;
    try {
      final id = _editorView ??= await openCaptureWindow('editor');
      _setView(
        id,
        Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const .all(24),
                child: Column(
                  mainAxisSize: .min,
                  spacing: 16,
                  children: [
                    Text(message, textAlign: .center),
                    Wrap(
                      spacing: 8,
                      children: [
                        CaptureButton(
                          label: 'Retry',
                          onPressed: () => unawaited(_start()),
                        ),
                        CaptureButton(
                          label: 'Close',
                          variant: .text,
                          icon: const CaptureIcon(.close),
                          onPressed: () => unawaited(_quit()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await changeCaptureWindow('show', id);
    } catch (error) {
      debugPrint(message);
      await _quit();
    }
  }

  @override
  Future<void> _quit() async {
    if (_closing) return;
    _closing = true;
    _revision++;
    _colorToastTimer?.cancel();
    _cancelExtraction();
    try {
      await _freezing;
    } catch (error) {
      debugPrint(_message(error));
    }
    if (widget.onFinished case final finish?) {
      try {
        await _endCapture();
      } catch (error) {
        debugPrint('Closing screenshot overlays: ${_message(error)}');
      } finally {
        await _releaseCaptureLock();
        await finish();
      }
    } else {
      await captureWindows.invokeMethod<void>('quit');
    }
  }

  @override
  Future<void> _removeView(int id) async {
    if (mounted) setState(() => _widgets.remove(id));
    await changeCaptureWindow('close', id);
  }

  @override
  void _setView(int id, Widget child) {
    if (!mounted) return;
    setState(
      () => _widgets[id] = id == _editorView && !_errorVisible
          ? KeyedSubtree(key: _editorContext, child: child)
          : child,
    );
  }
}

class _ScrollRun {
  _ScrollRun(this.rendering);

  final HyprlandCaptureRendering rendering;
  rust.ScrollCapture? capture;
  Future<void> loop = Future.value();
  bool finishing = false;
}

Future<ui.Image> _decodePng(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

String _message(Object error) =>
    error.toString().replaceFirst('Bad state: ', '');
