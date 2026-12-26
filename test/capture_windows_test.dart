import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remya_screen_capture/capture_windows.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => setCaptureWindowEventHandler(null));

  Future<void> emitOutputsChanged() async {
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      captureWindows.name,
      captureWindows.codec.encodeMethodCall(const MethodCall('outputsChanged')),
      null,
    );
    await Future<void>.delayed(Duration.zero);
  }

  test(
    'discards outputsChanged emitted while idle instead of replaying it',
    () async {
      setCaptureWindowEventHandler(null);
      await emitOutputsChanged();

      final received = <String>[];
      Future<Object?> handler(MethodCall call) async {
        received.add(call.method);
        return null;
      }

      setCaptureWindowEventHandler(handler);
      await Future<void>.delayed(Duration.zero);
      expect(received, isEmpty);

      await emitOutputsChanged();
      expect(received, ['outputsChanged']);
    },
  );

  test(
    'clearing a handler discards later events and ignores stale clears',
    () async {
      final first = <String>[];
      final second = <String>[];
      Future<Object?> firstHandler(MethodCall call) async {
        first.add(call.method);
        return null;
      }

      Future<Object?> secondHandler(MethodCall call) async {
        second.add(call.method);
        return null;
      }

      setCaptureWindowEventHandler(firstHandler);
      clearCaptureWindowEventHandler(firstHandler);
      await emitOutputsChanged();

      setCaptureWindowEventHandler(secondHandler);
      await Future<void>.delayed(Duration.zero);
      expect(first, isEmpty);
      expect(second, isEmpty);

      clearCaptureWindowEventHandler(firstHandler);
      await emitOutputsChanged();
      expect(second, ['outputsChanged']);
    },
  );
}
