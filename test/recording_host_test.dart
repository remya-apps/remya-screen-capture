import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remya_screen_capture/capture_windows.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_buttons.dart';
import 'package:remya_screen_capture/features/recording/recording_host.dart';
import 'package:remya_screen_capture/features/recording/recording_setup.dart';

import 'fake_app_preferences.dart';
import 'test_helpers.dart';

void main() {
  testWidgets(
    'blocks Record and Enter until preferences and selection settle',
    (tester) async {
      final preferences = _DelayedPreferences();
      final setup = await _openSetup(tester, preferences);
      expect(find.text('Loading recording settings…'), findsOneWidget);
      expect(find.text('System audio'), findsNothing);
      expect(_recordButton(tester).onPressed, isNull);
      await tester.tap(find.text('Record'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(preferences.writes, isEmpty);

      preferences.firstRead.complete({
        'value': {'systemAudio': false, 'microphone': false, 'cursor': false},
      });
      await tester.pumpAndSettle();
      expect(setup.widget.options?.systemAudio, isFalse);
      expect(_recordButton(tester).onPressed, isNotNull);

      final drag = await tester.startGesture(const Offset(120, 200));
      await drag.moveBy(const Offset(140, 90));
      await tester.pumpAndSettle();
      expect(_recordButton(tester).onPressed, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(setup.widget.countdown, isNull);
      expect(preferences.writes, isEmpty);
      await drag.up();
      await tester.pumpAndSettle();
      expect(setup.widget.region, isNotNull);

      final resize = await tester.startGesture(const Offset(260, 290));
      await resize.moveBy(const Offset(30, 30));
      await tester.pumpAndSettle();
      expect(_recordButton(tester).onPressed, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(setup.widget.countdown, isNull);
      await resize.cancel();
      await tester.pumpAndSettle();
      expect(_recordButton(tester).onPressed, isNotNull);

      final trackpad = await tester.startGesture(
        const Offset(80, 400),
        kind: .trackpad,
      );
      await trackpad.moveBy(const Offset(120, 70));
      await tester.pumpAndSettle();
      expect(_recordButton(tester).onPressed, isNull);
      await trackpad.up();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(setup.widget.countdown, 3);
      expect(preferences.writes, ['recording']);
      expect(preferences.values['recording'], {
        'systemAudio': false,
        'microphone': false,
        'cursor': false,
        'microphoneDevice': '',
      });
      await setup.close(
        afterRequest: () {
          preferences.pendingSave.complete({
            'value': preferences.values['recording'],
          });
        },
      );
    },
  );

  testWidgets('uses private temporary settings when Core is unavailable', (
    tester,
  ) async {
    final preferences = FakeAppPreferences()..unavailable = true;
    final setup = await _openSetup(tester, preferences);
    expect(setup.widget.options?.systemAudio, isFalse);
    expect(setup.widget.options?.microphone, isFalse);
    expect(setup.widget.options?.cursor, isFalse);
    expect(find.textContaining('this recording only'), findsOneWidget);
    await tester.tap(find.text('System audio'));
    await tester.pumpAndSettle();
    expect(setup.widget.options?.systemAudio, isTrue);
    expect(preferences.writes, isEmpty);

    preferences.unavailable = false;
    preferences.external('recording', {
      'systemAudio': false,
      'microphone': true,
      'cursor': false,
    });
    await tester.tap(find.text('Retry settings'));
    await tester.pumpAndSettle();
    expect(setup.widget.options?.systemAudio, isFalse);
    expect(setup.widget.options?.microphone, isTrue);
    expect(find.text('Retry settings'), findsNothing);
    await setup.close();
  });

  testWidgets(
    'rechecks the layout and closes a stale native view before show',
    (tester) async {
      final setup = await _openSetup(
        tester,
        FakeAppPreferences(),
        changeLayoutOnOpen: true,
      );
      final views = setup.calls
          .where((call) => ['open', 'close', 'show'].contains(call.method))
          .map((call) => [call.method, call.arguments]);
      expect(views, [
        [
          'open',
          {'role': 'recordingSetup', 'output': 'DP-1'},
        ],
        [
          'close',
          {'id': 42},
        ],
        [
          'open',
          {'role': 'recordingSetup', 'output': 'DP-2'},
        ],
        [
          'show',
          {'id': tester.view.viewId},
        ],
      ]);
      expect(setup.widget.monitor.name, 'DP-2');
      expect(setup.widget.monitor.bounds.left, 800);
      await setup.close();
    },
  );

  testWidgets('ignores outputsChanged sent before the host mounts', (
    tester,
  ) async {
    setCaptureWindowEventHandler(null);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      captureWindows.name,
      captureWindows.codec.encodeMethodCall(const MethodCall('outputsChanged')),
      null,
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));

    final setup = await _openSetup(tester, FakeAppPreferences());
    final views = setup.calls
        .where((call) => ['open', 'close', 'show'].contains(call.method))
        .map((call) => call.method)
        .toList();
    expect(views, ['open', 'show']);
    await setup.close();
  });
}

CaptureButton _recordButton(WidgetTester tester) =>
    tester.widget(find.widgetWithText(CaptureButton, 'Record'));

class _DelayedPreferences extends FakeAppPreferences {
  final firstRead = Completer<Map<String, dynamic>>();
  final pendingSave = Completer<Map<String, dynamic>>();

  @override
  Future<Map<String, dynamic>> get(String key) => firstRead.future;

  @override
  Future<Map<String, dynamic>> set(String key, Object? value) {
    writes.add(key);
    values[key] = value;
    return pendingSave.future;
  }
}

Future<_SetupHarness> _openSetup(
  WidgetTester tester,
  FakeAppPreferences preferences, {
  bool changeLayoutOnOpen = false,
}) async {
  final harness = _SetupHarness(tester);
  final messenger = tester.binding.defaultBinaryMessenger;
  final directory = Directory.systemTemp.createTempSync('remya-recording-');
  addTearDown(() => directory.deleteSync(recursive: true));
  final shown = Completer<void>();
  var secondLayout = false;
  messenger.setMockMethodCallHandler(captureWindows, (call) async {
    harness.calls.add(call);
    switch (call.method) {
      case 'outputs':
        return [secondLayout ? 'DP-2' : 'DP-1'];
      case 'open':
        if (changeLayoutOnOpen && !secondLayout) {
          secondLayout = true;
          await messenger.handlePlatformMessage(
            captureWindows.name,
            captureWindows.codec.encodeMethodCall(
              const MethodCall('outputsChanged'),
            ),
            null,
          );
          return 42;
        }
        return tester.view.viewId;
      case 'show':
        shown.complete();
    }
    return null;
  });
  await tester.pumpWidget(
    RecordingHost(
      runtimeDirectory: directory.path,
      optionsStore: preferences,
      microphones: () async => const {},
      readLayout: () async => (
        [
          if (secondLayout)
            testCaptureMonitor(name: 'DP-2', x: 800)
          else
            testCaptureMonitor(),
        ],
        null,
      ),
      onFinished: () async => harness.finished.complete(),
    ),
    wrapWithView: false,
  );
  await _pumpThroughFileIo(tester, shown);
  await tester.pumpAndSettle();
  return harness;
}

class _SetupHarness {
  _SetupHarness(this.tester);

  final WidgetTester tester;
  final calls = <MethodCall>[];
  final finished = Completer<void>();

  RecordingSetup get widget => tester.widget(find.byType(RecordingSetup));

  Future<void> close({void Function()? afterRequest}) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    afterRequest?.call();
    await _pumpThroughFileIo(tester, finished);
  }
}

Future<void> _pumpThroughFileIo(
  WidgetTester tester,
  Completer<void> signal,
) async {
  final timer = Stopwatch()..start();
  while (!signal.isCompleted && timer.elapsed < const Duration(seconds: 3)) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  expect(signal.isCompleted, isTrue);
}
