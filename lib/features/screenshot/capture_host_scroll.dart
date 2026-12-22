part of 'capture_host.dart';

/// Stitches a selection while its content scrolls, turned by the app or by
/// the user.
mixin _ScrollCapture on State<CaptureHost> {
  CaptureSession? get _session;
  int get _revision;
  bool _current(int revision);
  Future<void> _configureInput(CaptureSession session);
  Future<void> _deliver(
    Uint8List png,
    CaptureMonitor monitor,
    CaptureAction action,
  );
  Future<void> _showError(String message);

  _ScrollRun? _scrollRun;

  static const _automatic =
      'Scrolling automatically. Click in the selection to scroll there instead.';
  static const _byHand = 'Scroll down in the selection, then select Done.';
  static const _paused = 'Paused while you use the pointer.';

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
    Offset anchor(double x) => Offset(
      (rect.left + rect.width * x).floorToDouble(),
      (rect.top + rect.height / 2).floorToDouble(),
    );
    // The middle may not scroll, for example between two columns.
    run.fallbacks = [anchor(.8), anchor(.2)];
    session.setScroll((
      panel: panel,
      anchor: anchor(.5),
      manual: false,
      frames: 0,
      width: rect.width.toInt(),
      height: rect.height.toInt(),
      png: null,
      message: 'Starting…',
      ready: false,
    ));
    try {
      await _aim(run, session);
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
      _showScroll(session, update: await capture.seed(), message: _automatic);
      session.setBusy(false);
      _resumeScroll(run, session);
    } catch (error) {
      if (!_current(revision) || _scrollRun != run) return;
      _stopScroll();
      session.setScroll(null);
      session.setBusy(false, error: _message(error));
      await _configureInput(session);
    }
  }

  /// Lets input reach the content where [CaptureSession.scroll] needs it.
  Future<void> _aim(_ScrollRun run, CaptureSession session) async {
    final scroll = session.scroll!;
    final aim = (scroll.anchor, scroll.manual);
    if (run.aim == aim) return;
    await _configureInput(session);
    // The compositor applies the input region with the next commit.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    run.aim = aim;
  }

  void _resumeScroll(_ScrollRun run, CaptureSession session) {
    if (run.running || run.finishing) return;
    run.running = true;
    run.loop = _runScroll(run, session).whenComplete(() => run.running = false);
  }

  Future<void> _runScroll(_ScrollRun run, CaptureSession session) async {
    bool live() => _scrollRun == run && !run.finishing;
    while (live()) {
      final scroll = session.scroll!;
      if (!scroll.manual && session.scrollPaused) {
        if (scroll.message != _paused) _showScroll(session, message: _paused);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        continue;
      }
      final rust.ScrollUpdate update;
      try {
        if (scroll.message == _paused) {
          await run.capture!.acceptPointer();
          // Hear of moves made before that; the next step notices later ones.
          await Future<void>.delayed(const Duration(milliseconds: 150));
          if (!live()) return;
          if (session.scrollPaused) continue;
          if (session.scroll!.message == _paused) {
            _showScroll(session, message: _automatic);
          }
        }
        await _aim(run, session);
        if (!live()) return;
        // The user may have acted while the input region changed.
        if (run.aim != (session.scroll!.anchor, session.scroll!.manual) ||
            !scroll.manual && session.scrollPaused) {
          continue;
        }
        update = scroll.manual
            ? await run.capture!.observe()
            : await run.capture!.step(
                x: scroll.anchor.dx.toInt(),
                y: scroll.anchor.dy.toInt(),
              );
      } catch (error) {
        if (live()) {
          _showScroll(
            session,
            message:
                'Scrolling stopped. ${_message(error)} Select Done to keep the captured part.',
            stopped: true,
          );
        }
        return;
      }
      if (!live()) return;
      // The user chose another way to scroll during this step.
      final changed =
          run.aim != (session.scroll!.anchor, session.scroll!.manual);
      final manual = session.scroll!.manual;
      switch (update.status) {
        case .appended:
          if (!changed) run.scrolled = true;
          _showScroll(
            session,
            update: update,
            message: manual ? _byHand : _automatic,
          );
        case .full:
          _showScroll(
            session,
            update: update,
            message: 'Reached the maximum image size.',
            stopped: true,
          );
          unawaited(_finishScrolling());
          return;
        case .pointerMoved:
          // The overlay hears of it later, or not at all for small moves.
          if (!session.scrollPaused) session.trackScrollPointer(inUse: false);
        case _ when changed:
          break;
        case .idle:
          break;
        case .unchanged:
          if (manual && scroll.message != _byHand) {
            _showScroll(session, message: _byHand);
          }
        case .noMatch when manual:
          _showScroll(
            session,
            message: 'Scrolled too far. Scroll back a little.',
          );
        case .end || .noMatch
            when update.frames <= 2 && run.fallbacks.isNotEmpty:
          // Firefox sends the first wheel turn to what the user scrolled last,
          // so a single move does not prove the point right.
          _showScroll(
            session,
            anchor: run.fallbacks.removeAt(0),
            message: 'Looking for the part that scrolls…',
          );
        case .end when run.scrolled:
          _showScroll(
            session,
            message: 'Reached the end of the content.',
            stopped: true,
          );
          unawaited(_finishScrolling());
          return;
        case .end:
          _showScroll(
            session,
            message: 'Nothing scrolled. Click where the content scrolls, or scroll by hand.',
            stopped: true,
          );
          return;
        case .noMatch:
          _showScroll(
            session,
            message: 'Could not line up the scrolled content. Scroll by hand to continue, or select Done to keep the captured part.',
            stopped: true,
          );
          return;
      }
    }
  }

  void _switchScrollMode() {
    final manual = _session?.scroll?.manual;
    if (manual == null) return;
    _changeScroll(manual: !manual, message: manual ? _automatic : _byHand);
  }

  /// Turns the wheel at [anchor], an output pixel, from now on.
  void _scrollAt(Offset anchor) {
    _scrollRun
      ?..fallbacks.clear()
      ..scrolled = false;
    _changeScroll(anchor: anchor, message: _automatic);
  }

  void _changeScroll({Offset? anchor, bool? manual, required String message}) {
    final session = _session;
    final run = _scrollRun;
    if (session == null ||
        run?.capture == null ||
        run!.finishing ||
        session.busy) {
      return;
    }
    _showScroll(session, anchor: anchor, manual: manual, message: message);
    _resumeScroll(run, session);
  }

  void _showScroll(
    CaptureSession session, {
    rust.ScrollUpdate? update,
    Offset? anchor,
    bool? manual,
    required String message,
    bool stopped = false,
  }) {
    final previous = session.scroll;
    if (previous == null) return;
    session.setScroll((
      panel: previous.panel,
      anchor: anchor ?? previous.anchor,
      manual: manual ?? previous.manual,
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
        _showScroll(session, message: _message(error), stopped: true);
      } else {
        await _showError(_message(error));
      }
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
}

class _ScrollRun {
  _ScrollRun(this.rendering);

  final HyprlandCaptureRendering rendering;
  rust.ScrollCapture? capture;

  /// Points to try while nothing has scrolled yet.
  List<Offset> fallbacks = [];

  /// Whether the content has moved since the user chose where to scroll.
  bool scrolled = false;

  /// The anchor and mode the input regions are set for.
  (Offset, bool)? aim;
  Future<void> loop = Future.value();
  bool running = false;
  bool finishing = false;
}
