import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_buttons.dart';
import 'package:remya_screen_capture/features/recording/recording_hud.dart';
import 'package:remya_screen_capture/features/screenshot/capture_geometry.dart';
import 'package:remya_screen_capture/features/video_editor/video_editor.dart';
import 'package:remya_screen_capture/features/video_editor/video_media.dart';

import 'samples.dart';
import 'support.dart';

const _editorSize = Size(1280, 800);
const _hudCanvas = Size(640, 220);

void main() {
  testWidgets('recording HUD toolbar and video editor', (tester) async {
    await loadCaptureShowcaseFonts(tester);

    // 1. Live recording HUD toolbar (transparent background, cropped cleanly).
    final monitor = CaptureMonitor({
      'id': 1,
      'name': 'DP-1',
      'focused': true,
      'x': 0,
      'y': 0,
      'width': _hudCanvas.width.round(),
      'height': _hudCanvas.height.round(),
      'scale': 1.0,
      'transform': 0,
      'activeWorkspace': {'id': 1},
      'specialWorkspace': <String, Object?>{},
    });

    final controllers = <RecordingHudController>[];

    await captureAdaptive(
      tester,
      'recording-hud-canvas',
      _hudCanvas,
      (brightness) {
        final controller = RecordingHudController(
          monitors: [monitor],
          target: monitor,
          region: const Rect.fromLTWH(20, 120, 600, 80),
          systemAudio: () => (enabled: true, available: true),
          microphone: () => (enabled: true, available: true),
          cursor: true,
          onSystemAudio: (_) async {},
          onMicrophone: (_) async {},
          elapsed: () => const Duration(minutes: 1, seconds: 24),
          paused: () => false,
          onPause: () async {},
          onStop: () async {},
          cursorPosition: () async => null,
        );
        controllers.add(controller);
        return captureShowcaseApp(
          brightness: brightness,
          transparent: true,
          child: RecordingHud(
            controller: controller,
            monitor: monitor,
            onInputChanged: (_, _) {},
          ),
        );
      },
      whole: false,
      crops: {'recording-hud': find.byType(CaptureSurface).first},
      cropArea: (rect) => rect.inflate(16),
      verify: (tester, _) async {
        expect(find.text('01:24'), findsOneWidget);
      },
    );

    // 2. Full video editor with sample preview frame and filmstrip thumbnails.
    final content =
        <Brightness, ({Widget frame, List<Uint8List?> thumbnails})>{};
    for (final brightness in Brightness.values) {
      content[brightness] = (await tester.runAsync(
        () => sampleVideoContent(brightness),
      ))!;
    }

    const media = VideoMedia(
      duration: Duration(seconds: 42),
      width: 1920,
      height: 1080,
      fps: 60,
      videoBitRate: 8000000,
      audioTracks: [1, 2],
    );

    final closeRequests = ChangeNotifier();
    addTearDown(closeRequests.dispose);

    await captureAdaptive(
      tester,
      'video-editor',
      _editorSize,
      (brightness) {
        final sample = content[brightness]!;
        return captureShowcaseApp(
          brightness: brightness,
          child: VideoEditor(
            path: '/home/user/Videos/workspace-demo.mp4',
            systemAudio: true,
            microphone: true,
            microphoneAudioSlot: 1,
            preview: VideoEditorPreview(
              media: media,
              frames: sample.thumbnails,
              frame: sample.frame,
              trim: (
                start: const Duration(seconds: 4),
                end: const Duration(seconds: 34),
              ),
              position: const Duration(seconds: 16),
            ),
            onClose: () {},
            closeRequests: closeRequests,
            onMoveWindow: () {},
          ),
        );
      },
      verify: (tester, _) async {
        expect(find.text('workspace-demo'), findsOneWidget);
        expect(find.text('Export'), findsWidgets);
      },
    );

    await tester.pumpWidget(const SizedBox.shrink());
    for (final controller in controllers) {
      controller.dispose();
    }
  });
}
