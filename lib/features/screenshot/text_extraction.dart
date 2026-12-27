import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../capture_controls/capture_buttons.dart';
import '../capture_controls/capture_icon.dart';
import 'capture_session.dart';

/// Replaces the selection tools while text is extracted.
class TextExtractionStatus extends StatelessWidget {
  const TextExtractionStatus({
    super.key,
    required this.extraction,
    required this.onCancel,
    required this.onDownload,
    required this.onSettings,
  });

  final TextExtraction extraction;
  final VoidCallback onCancel;
  final VoidCallback onDownload;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => switch (extraction) {
    RecognizingText() => CaptureSurface(
      child: Row(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          const SizedBox(width: 4),
          const SizedBox.square(dimension: 20, child: LoadingIndicator()),
          Text(
            l10n.recognizingText,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          CaptureButton(
            label: l10n.cancel,
            variant: .text,
            icon: const CaptureIcon(.close),
            onPressed: onCancel,
          ),
        ],
      ),
    ),
    final TextModelNeeded needed => _ModelPrompt(
      needed: needed,
      onCancel: onCancel,
      onDownload: onDownload,
      onSettings: onSettings,
    ),
  };
}

class _ModelPrompt extends StatelessWidget {
  const _ModelPrompt({
    required this.needed,
    required this.onCancel,
    required this.onDownload,
    required this.onSettings,
  });

  final TextModelNeeded needed;
  final VoidCallback onCancel;
  final VoidCallback onDownload;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final model = needed.model;
    final progress = needed.progress;
    final error = needed.error;
    return CaptureSurface(
      padding: const .fromLTRB(20, 18, 14, 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          spacing: 12,
          children: [
            Row(
              spacing: 12,
              children: [
                const CaptureIcon(.extractText),
                Expanded(
                  child: Text(
                    progress == null
                        ? l10n.downloadTheTextRecognitionModel
                        : l10n.downloadingProgress(
                            model: model.product,
                            percent: '${(progress * 100).floor()}%',
                          ),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            Text(
              l10n.modelDetails(
                model: model.product,
                size: model.size,
                languages: model.languages,
              ),
              style: theme.textTheme.bodySmall,
            ),
            if (progress != null) LinearProgressIndicator(value: progress),
            if (error != null)
              Text(
                error,
                maxLines: 4,
                overflow: .ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            Align(
              alignment: .centerRight,
              child: Wrap(
                spacing: 8,
                children: [
                  CaptureButton(
                    label: l10n.cancel,
                    variant: .text,
                    onPressed: onCancel,
                  ),
                  if (progress == null) ...[
                    CaptureButton(
                      label: l10n.otherModels,
                      variant: .text,
                      icon: const CaptureIcon(.settings),
                      onPressed: onSettings,
                    ),
                    CaptureButton(
                      label: error == null ? l10n.download : l10n.retry,
                      icon: const CaptureIcon(.save),
                      onPressed: onDownload,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Marks detected text lines inside the selection.
class TextLineMarks extends StatelessWidget {
  const TextLineMarks({super.key, required this.lines});

  final List<Rect> lines;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: lines.isEmpty ? 0.0 : 1.0),
      duration: const Duration(milliseconds: 200),
      builder: (context, opacity, _) => CustomPaint(
        size: .infinite,
        painter: _LinePaint(
          lines,
          Theme.of(context).colorScheme.primary
              .withValues(alpha: .28 * opacity),
        ),
      ),
    ),
  );
}

class _LinePaint extends CustomPainter {
  const _LinePaint(this.lines, this.color);

  final List<Rect> lines;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final line in lines) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(line, const Radius.circular(4)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LinePaint old) =>
      old.lines != lines || old.color != color;
}
