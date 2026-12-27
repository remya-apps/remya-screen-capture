import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import 'capture_labels.dart';

/// A shortcut's label and its keys, in order.
typedef CaptureShortcut = (String label, List<String> keys);

/// A titled group of shortcuts.
typedef CaptureShortcutGroup = (String title, List<CaptureShortcut> shortcuts);

/// Words between keys, drawn as text rather than as keycaps.
const _separators = {'…', 'or'};

const _columnWidth = 250.0;
const _columnGap = 32.0;

/// Shows the keyboard shortcuts side by side in [columns] of groups, so the
/// list fits without scrolling; a narrow window stacks them instead.
Future<void> showCaptureShortcuts(
  BuildContext context,
  List<List<CaptureShortcutGroup>> columns,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(l10n.keyboardShortcuts),
    content: SizedBox(
      width: columns.length * (_columnWidth + _columnGap) - _columnGap,
      child: SingleChildScrollView(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final children = [
              for (final groups in columns)
                Column(
                  spacing: 20,
                  children: [for (final group in groups) _Group(group)],
                ),
            ];
            return constraints.maxWidth < columns.length * 220
                ? Column(spacing: 20, children: children)
                : Row(
                    crossAxisAlignment: .start,
                    spacing: _columnGap,
                    children: [
                      for (final child in children) Expanded(child: child),
                    ],
                  );
          },
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n.close),
      ),
    ],
  ),
);

class _Group extends StatelessWidget {
  const _Group(this.group);

  final CaptureShortcutGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (title, shortcuts) = group;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 4,
      children: [
        Text(
          title.toUpperCase(),
          style: theme.textTheme.labelLarge?.copyWith(color: colors.primary),
        ),
        for (final (label, keys) in shortcuts)
          Row(
            spacing: 4,
            children: [
              Expanded(child: Text(label)),
              for (final key in keys)
                _separators.contains(key)
                    ? Text(
                        key == 'or' ? l10n.orBetweenKeys : key,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      )
                    : CaptureKeycap(key),
            ],
          ),
      ],
    );
  }
}
