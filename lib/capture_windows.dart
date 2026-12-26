import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'src/rust_bridge/api.dart' show PixelBuffer;

const captureWindows = MethodChannel('top.remya.screen_capture/windows');
const captureSessions = MethodChannel('top.remya.screen_capture/sessions');

typedef CaptureWindowEventHandler = Future<Object?> Function(MethodCall call);

CaptureWindowEventHandler? _captureWindowEventHandler;

/// Registers [handler] while keeping the underlying channel listener attached
/// so idle native events are discarded instead of buffered for the next session.
void setCaptureWindowEventHandler(CaptureWindowEventHandler? handler) {
  _captureWindowEventHandler = handler;
  captureWindows.setMethodCallHandler(_dispatchCaptureWindowEvent);
}

void clearCaptureWindowEventHandler(CaptureWindowEventHandler handler) {
  if (_captureWindowEventHandler == handler) {
    _captureWindowEventHandler = null;
  }
}

Future<Object?> _dispatchCaptureWindowEvent(MethodCall call) =>
    _captureWindowEventHandler?.call(call) ?? Future<Object?>.value();

Future<int> openCaptureWindow(
  String role, {
  String? output,
  int? height,
}) async => (await captureWindows.invokeMethod<int>('open', {
  'role': role,
  'output': ?output,
  'height': ?height,
}))!;

Future<void> changeCaptureWindow(String action, int id) async {
  try {
    await captureWindows.invokeMethod<void>(action, {'id': id});
  } on PlatformException catch (error) {
    if (error.code != 'window-closed' || action == 'show') rethrow;
  }
}

/// Shows [pixels] below the window; false when the compositor cannot.
Future<bool> setFrozenBackground(int id, PixelBuffer pixels) async =>
    (await captureWindows.invokeMethod<bool>('setFrozenBackground', {
      'id': id,
      'fd': pixels.fd(),
      'width': pixels.width(),
      'height': pixels.height(),
    }))!;

Future<void> setCaptureInput(
  int id,
  List<Rect>? rects,
  String keyboard, {
  bool? frozen,
}) => captureWindows.invokeMethod<void>('input', {
  'id': id,
  'keyboard': keyboard,
  'frozen': ?frozen,
  'rects': rects
      ?.map(
        (rect) => {
          'x': rect.left.floor(),
          'y': rect.top.floor(),
          'width': rect.right.ceil() - rect.left.floor(),
          'height': rect.bottom.ceil() - rect.top.floor(),
        },
      )
      .toList(),
});

String captureRuntimeDirectory() {
  final runtime = Platform.environment['XDG_RUNTIME_DIR'];
  if (runtime == null || !runtime.startsWith('/')) {
    throw StateError('A Wayland runtime directory is required.');
  }
  return runtime;
}

Future<RandomAccessFile?> tryCaptureLock({String? runtimeDirectory}) async {
  final runtime = runtimeDirectory ?? captureRuntimeDirectory();
  final lock = await File('$runtime/top.remya.screen_capture.lock')
      .open(mode: .append);
  try {
    await lock.lock();
    return lock;
  } on FileSystemException catch (error) {
    await lock.close();
    // Linux fcntl reports a contended lock as EAGAIN or EACCES.
    if (error.osError?.errorCode case 11 || 13) return null;
    rethrow;
  }
}

class CaptureViews extends StatelessWidget {
  const CaptureViews(this.widgets, {super.key});

  final Map<int, Widget> widgets;

  @override
  Widget build(BuildContext context) => ViewCollection(
    views: [
      for (final view in WidgetsBinding.instance.platformDispatcher.views)
        if (widgets[view.viewId] case final home?)
          View(
            key: ValueKey(view.viewId),
            view: view,
            child: RemyaScreenCaptureApp(home: home),
          ),
    ],
  );
}
