import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';
import 'package:remya_screen_capture/features/color_picker/color_data.dart';
import 'package:remya_screen_capture/features/settings/settings_window.dart';
import 'package:remya_screen_capture/features/text_recognition/text_models.dart';

import 'fake_app_preferences.dart';

/// Real files, but downloads that the test controls.
class _FakeDownloads extends TextModelStore {
  _FakeDownloads(Directory directory) : super(directory: directory);

  StreamController<double>? current;
  ModelSource? source;

  void put(TextModel model) {
    for (final path in [detector(model), recognizer(model)]) {
      final part = path.endsWith('det.onnx') ? 'det' : 'rec';
      final bytes = model.files.firstWhere((file) => file.part == part).bytes;
      final file = File(path)..parent.createSync(recursive: true);
      final output = file.openSync(mode: FileMode.write);
      output.truncateSync(bytes);
      output.closeSync();
    }
  }

  @override
  Stream<double> download(TextModel model, ModelSource source) {
    this.source = source;
    return (current = StreamController<double>()).stream;
  }
}

void main() {
  late FakeAppPreferences preferences;
  late Directory state;
  late _FakeDownloads models;

  setUp(() {
    preferences = FakeAppPreferences();
    state = Directory.systemTemp.createTempSync('capture-settings-');
    models = _FakeDownloads(Directory('${state.path}/ocr'));
  });
  tearDown(() => state.deleteSync(recursive: true));

  Future<void> pump(WidgetTester tester, [String? page]) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsWindow(
          initialPage: page,
          preferences: preferences,
          textModels: models,
          microphones: () async => {'usb_mic': 'USB Microphone'},
          colorStore: ColorPickerStore(
            stateDirectory: state,
            preferences: preferences,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Wait for async ColorPickerStore I/O without relying on a fixed sleep.
  Future<void> settleUntil(
    WidgetTester tester,
    bool Function() condition,
  ) async {
    await tester.pump();
    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (!condition() && DateTime.now().isBefore(deadline)) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Finder switchOf(String id) => find.descendant(
    of: find.byKey(ValueKey(id)),
    matching: find.byType(Switch),
  );

  bool switchValue(WidgetTester tester, String title) =>
      tester.widget<Switch>(switchOf(title)).value;

  testWidgets('recording keeps the last valid value on errors and follows '
      'external changes', (tester) async {
    preferences.unavailable = true;
    await pump(tester, 'recording');
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.byType(Switch), findsNothing);

    preferences.unavailable = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.error_outline_rounded), findsNothing);

    await tester.tap(switchOf('Microphone'));
    await tester.pumpAndSettle();
    expect(preferences.values['recording']['microphone'], isTrue);
    expect(switchValue(tester, 'Microphone'), isTrue);

    await tester.tap(find.text('System default'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USB Microphone').last);
    await tester.pumpAndSettle();
    expect(preferences.values['recording']['microphoneDevice'], 'usb_mic');

    preferences.unavailable = true;
    await tester.tap(switchOf('Cursor'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Core unavailable'), findsOneWidget);
    expect(switchValue(tester, 'Cursor'), isTrue);

    preferences.unavailable = false;
    preferences.external('recording', {
      'systemAudio': false,
      'microphone': true,
      'cursor': true,
    });
    await tester.pumpAndSettle();
    expect(switchValue(tester, 'System audio'), isFalse);
  });

  testWidgets('color picker hides HEX case without HEX and reassigns the '
      'default format', (tester) async {
    await pump(tester, 'color-picker');
    expect(find.text('HEX case'), findsOneWidget);

    final hex = switchOf('format-hex');
    await tester.ensureVisible(hex);
    await tester.pumpAndSettle();
    await tester.tap(hex);
    await settleUntil(
      tester,
      () =>
          !(preferences.values['color-picker'] as Map)['formats'].contains(
            'hex',
          ) &&
          tester.widget<Switch>(switchOf('format-rgb')).onChanged != null,
    );
    final saved = preferences.values['color-picker'] as Map;
    expect(saved['formats'], isNot(contains('hex')));
    expect(saved['defaultFormat'], 'rgb');
    expect(find.text('HEX case'), findsNothing);

    await tester.ensureVisible(find.byTooltip('Move RGB down'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Move RGB down'));
    await settleUntil(
      tester,
      () =>
          ((preferences.values['color-picker'] as Map)['formats'] as List)
                  .first ==
              'hsl' &&
          tester.widget<Switch>(switchOf('format-rgb')).onChanged != null,
    );
    expect(
      ((preferences.values['color-picker'] as Map)['formats'] as List).take(2),
      ['hsl', 'rgb'],
    );
  });

  testWidgets('startup mode saves only the Screen Capture preference', (
    tester,
  ) async {
    await pump(tester, 'startup');
    final choices = find.byType(SettingsSegmentedButton<bool>);
    expect(
      tester.widget<SettingsSegmentedButton<bool>>(choices).selected,
      true,
    );
    await tester.tap(find.text('On demand'));
    await tester.pumpAndSettle();
    expect(preferences.writes, ['resident-startup']);
    expect(preferences.values['resident-startup'], false);
    expect(
      tester.widget<SettingsSegmentedButton<bool>>(choices).selected,
      false,
    );
    preferences.external('resident-startup', true);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SettingsSegmentedButton<bool>>(choices).selected,
      true,
    );
  });

  Map<Object?, Object?> text() =>
      preferences.values['text-recognition'] as Map<Object?, Object?>;

  Finder modelRow(TextModel model, String label) => find.descendant(
    of: find.byKey(ValueKey('text-model-${model.name}')),
    matching: find.textContaining(label),
  );

  bool modelButtonEnabled(WidgetTester tester, TextModel model, String label) {
    final button = find.ancestor(
      of: modelRow(model, label),
      matching: find.byType(SettingsButton),
    );
    return button.evaluate().isNotEmpty &&
        tester.widget<SettingsButton>(button).onPressed != null;
  }

  Future<void> tapShown(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('text recognition writes each preference', (tester) async {
    await pump(tester, 'text-recognition');

    await tapShown(tester, find.text('Copy and show result'));
    await tapShown(tester, find.text('Open panel without copying').last);
    await tapShown(tester, find.text('Auto'));
    await tapShown(tester, find.text('Paragraph').last);
    await tapShown(tester, switchOf('text-restore-symbols'));
    await tapShown(tester, find.text('ModelScope'));
    expect(text(), {
      'action': 'openOnly',
      'layout': 'paragraph',
      'restoreSymbols': false,
      'model': 'small',
      'source': 'modelScope',
    });

    await tapShown(tester, find.text('Paragraph'));
    await tapShown(tester, find.text('Auto').last);
    expect(text()['layout'], 'auto');
  });

  testWidgets('removing the selected model falls back to the preferred '
      'installed one', (tester) async {
    models
      ..put(.tiny)
      ..put(.small)
      ..put(.medium);
    await pump(tester, 'text-recognition');
    await settleUntil(
      tester,
      () => modelButtonEnabled(tester, .medium, 'Remove'),
    );
    final choice = find.descendant(
      of: find.byKey(const ValueKey('text-model')),
      matching: find.text('Accurate'),
    );
    await tapShown(tester, choice);
    expect(text()['model'], 'medium');

    for (final (removed, next) in [
      (TextModel.medium, 'small'),
      (TextModel.small, 'tiny'),
    ]) {
      await tapShown(tester, modelRow(removed, 'Remove'));
      await settleUntil(
        tester,
        () =>
            text()['model'] == next &&
            modelButtonEnabled(tester, removed, 'Download'),
      );
      expect(text()['model'], next);
    }
    expect(choice, findsNothing);
    expect(modelRow(.tiny, 'Installed'), findsOneWidget);

    // The last one stays selected and downloads again on the next use.
    await tapShown(tester, modelRow(.tiny, 'Remove'));
    await settleUntil(
      tester,
      () => modelButtonEnabled(tester, .tiny, 'Download'),
    );
    expect(modelRow(.tiny, 'Installed'), findsNothing);
    expect(text()['model'], 'tiny');
  });

  testWidgets('downloads run one at a time, can be canceled, report errors and '
      'replace a missing selected model', (tester) async {
    await pump(tester, 'text-recognition');
    Future<void> startTiny() async {
      await settleUntil(
        tester,
        () => modelButtonEnabled(tester, .tiny, 'Download'),
      );
      await tapShown(tester, modelRow(.tiny, 'Download'));
    }

    await startTiny();
    expect(models.source, ModelSource.huggingFace);
    models.current!.add(.429);
    await tester.pumpAndSettle();
    expect(modelRow(.tiny, '42%'), findsOneWidget);
    expect(modelButtonEnabled(tester, .medium, 'Download'), isFalse);
    await tapShown(tester, modelRow(.tiny, 'Cancel'));
    expect(models.current!.hasListener, isFalse);

    await startTiny();
    models.current!.addError(StateError('Could not download.'));
    await settleUntil(
      tester,
      () => modelButtonEnabled(tester, .tiny, 'Download'),
    );
    expect(find.text('Could not download.'), findsOneWidget);

    await startTiny();
    expect(find.text('Could not download.'), findsNothing);
    models.put(.tiny);
    unawaited(models.current!.close());
    await settleUntil(tester, () => text()['model'] == 'tiny');
    expect(text()['model'], 'tiny');
    expect(modelRow(.tiny, 'Installed'), findsOneWidget);
    expect(modelButtonEnabled(tester, .medium, 'Download'), isTrue);

    // Leaving the page stops a running download.
    await tapShown(tester, modelRow(.medium, 'Download'));
    expect(models.current!.hasListener, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(models.current!.hasListener, isFalse);
  });

  testWidgets(
    'defaults to recording and includes Material theme in navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pump(tester);
      expect(find.text('System audio'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('nav-$remyaMaterialThemePageId')),
        findsOneWidget,
      );
      expect(find.text('Material theme'), findsOneWidget);
    },
  );
}
