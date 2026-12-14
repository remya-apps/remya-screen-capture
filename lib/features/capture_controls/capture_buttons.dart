import 'package:material_ui/material_ui.dart';

import 'capture_icon.dart';
import 'capture_labels.dart';

class CaptureIconButton extends StatelessWidget {
  const CaptureIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected,
    this.shortcut,
  });

  final CaptureSymbol icon;
  final String label;
  final VoidCallback? onPressed;
  final bool? selected;
  final String? shortcut;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = selected == true;
    return CaptureTooltip(
      label: label,
      shortcut: shortcut,
      child: IconButton.filled(
        isSelected: selected,
        onPressed: onPressed,
        style: _focusOutline(
          ButtonStyle(
            fixedSize: const WidgetStatePropertyAll(Size.square(40)),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            tapTargetSize: .shrinkWrap,
            splashFactory: NoSplash.splashFactory,
            backgroundColor: .resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? null
                  : Colors.transparent,
            ),
            foregroundColor: .resolveWith(
              (states) =>
                  states.contains(WidgetState.selected) ||
                      states.contains(WidgetState.disabled)
                  ? null
                  : colors.onSurfaceVariant,
            ),
          ),
          active ? colors.onPrimary : colors.onSurfaceVariant,
        ),
        icon: CaptureIcon(icon),
      ),
    );
  }
}

enum CaptureButtonStyle { filled, tonal, text, error }

class CaptureButton extends StatelessWidget {
  const CaptureButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = .filled,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool autofocus;
  final Widget? icon;
  final CaptureButtonStyle variant;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = switch (variant) {
      .filled => colors.onPrimary,
      .tonal => colors.onSecondaryContainer,
      .text => colors.primary,
      .error => colors.onErrorContainer,
    };
    // One official text style for every variant, so switching variants lerps.
    final style = _focusOutline(
      FilledButton.styleFrom(
        padding: const .fromLTRB(16, 0, 20, 0),
        tapTargetSize: .shrinkWrap,
        splashFactory: NoSplash.splashFactory,
        backgroundColor: switch (variant) {
          .text => Colors.transparent,
          .error => colors.errorContainer,
          _ => null,
        },
        disabledBackgroundColor: variant == .text ? Colors.transparent : null,
        foregroundColor: variant == .text || variant == .error
            ? foreground
            : null,
      ),
      foreground,
    );
    if (variant == .filled) {
      return FilledButton(
        onPressed: onPressed,
        autofocus: autofocus,
        style: style,
        child: _ButtonLabel(label, icon: icon),
      );
    }
    return FilledButton.tonal(
      onPressed: onPressed,
      autofocus: autofocus,
      style: style,
      child: _ButtonLabel(label, icon: icon),
    );
  }
}

class CaptureToggleChip extends StatelessWidget {
  const CaptureToggleChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onChanged;
  final Widget? icon;

  @override
  Widget build(BuildContext context) => FilledButton(
    isSelected: selected,
    onPressed: onChanged == null ? null : () => onChanged!(!selected),
    style: _toggleStyle(context, selected, const .fromLTRB(12, 0, 16, 0)),
    child: _ButtonLabel(label, icon: icon),
  );
}

ButtonStyle _toggleStyle(
  BuildContext context,
  bool selected,
  EdgeInsetsGeometry padding, {
  OutlinedBorder Function(Set<WidgetState>)? shape,
}) {
  final colors = Theme.of(context).colorScheme;
  return _focusOutline(
    FilledButton.styleFrom(
      padding: padding,
      tapTargetSize: .shrinkWrap,
      splashFactory: NoSplash.splashFactory,
    ).copyWith(
      // Unselected Expressive surfaceContainer would match CaptureSurface.
      backgroundColor: .resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ||
                states.contains(WidgetState.disabled)
            ? null
            : colors.surfaceContainerHighest,
      ),
      foregroundColor: .resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ||
                states.contains(WidgetState.disabled)
            ? null
            : colors.onSurfaceVariant,
      ),
      shape: shape == null ? null : .resolveWith(shape),
    ),
    selected ? colors.onPrimary : colors.onSurfaceVariant,
  );
}

/// A toggle with a trailing menu, laid out as an MD3E small split button.
///
/// shortcut: hand-built from two FilledButtons because material_ui 1.13.0 has
/// no split button; replace it once material_ui ships one.
class CaptureSplitToggle<T extends Object> extends StatefulWidget {
  const CaptureSplitToggle({
    super.key,
    required this.label,
    required this.selected,
    required this.onChanged,
    required this.menuLabel,
    required this.options,
    required this.value,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onChanged;
  final Widget? icon;

  /// Names the trailing menu button; its tooltip adds the chosen option.
  final String menuLabel;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T>? onSelected;

  @override
  State<CaptureSplitToggle<T>> createState() => _CaptureSplitToggleState<T>();
}

class _CaptureSplitToggleState<T extends Object>
    extends State<CaptureSplitToggle<T>> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  // MD3E small split button: full outer corners, 4dp inner (8dp pressed).
  static OutlinedBorder _half(Set<WidgetState> states, {required bool lead}) {
    const outer = Radius.circular(20);
    final inner = Radius.circular(states.contains(WidgetState.pressed) ? 8 : 4);
    return RoundedRectangleBorder(
      borderRadius: .horizontal(
        left: lead ? outer : inner,
        right: lead ? inner : outer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final widget = this.widget;
    final selected = widget.selected;
    return Row(
      mainAxisSize: .min,
      spacing: 2,
      children: [
        FilledButton(
          isSelected: selected,
          onPressed: widget.onChanged == null
              ? null
              : () => widget.onChanged!(!selected),
          style: _toggleStyle(
            context,
            selected,
            const .fromLTRB(12, 0, 12, 0),
            shape: (states) => _half(states, lead: true),
          ),
          child: _ButtonLabel(widget.label, icon: widget.icon),
        ),
        MenuAnchor(
          childFocusNode: _focus,
          menuChildren: [
            for (final option in widget.options.entries)
              _CaptureDropdownMenuItem(
                label: option.value,
                selected: option.key == widget.value,
                onPressed: () => widget.onSelected?.call(option.key),
              ),
          ],
          builder: (context, controller, _) => CaptureTooltip(
            label:
                '${widget.menuLabel}: '
                '${widget.options[widget.value] ?? widget.value}',
            child: Semantics(
              label: widget.menuLabel,
              expanded: controller.isOpen,
              child: FilledButton(
                focusNode: _focus,
                isSelected: selected,
                onPressed: widget.onSelected == null || widget.options.isEmpty
                    ? null
                    : () => controller.isOpen
                          ? controller.close()
                          : controller.open(),
                style:
                    _toggleStyle(
                      context,
                      selected,
                      const .symmetric(horizontal: 10),
                      // The trailing half turns fully round while its menu is open.
                      shape: (states) => controller.isOpen
                          ? const StadiumBorder()
                          : _half(states, lead: false),
                    ).copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(44, 40)),
                    ),
                child: AnimatedRotation(
                  turns: controller.isOpen ? .5 : 0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: const CaptureIcon(.expand),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CaptureSegment<T> {
  const CaptureSegment(this.value, this.label, {this.icon});

  final T value;
  final String label;
  final Widget? icon;
}

class CaptureSegmentedControl<T> extends StatelessWidget {
  const CaptureSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<CaptureSegment<T>> segments;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      spacing: 2,
      children: [
        for (final (index, segment) in segments.indexed)
          _SegmentButton(
            label: segment.label,
            icon: segment.icon,
            first: index == 0,
            last: index == segments.length - 1,
            selected: segment.value == value,
            onPressed: onChanged == null
                ? null
                : () {
                    if (segment.value != value) onChanged!(segment.value);
                  },
          ),
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.first,
    required this.last,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final Widget? icon;
  final bool first;
  final bool last;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: FilledButton(
        onPressed: onPressed,
        style: _style(
          theme,
          background: selected
              ? colors.primary
              : colors.surfaceContainerHighest,
          foreground: selected ? colors.onPrimary : colors.onSurfaceVariant,
          height: 36,
          padding: const .symmetric(horizontal: 14),
          radius: BorderRadiusDirectional.horizontal(
            start: Radius.circular(selected || first ? 18 : 6),
            end: Radius.circular(selected || last ? 18 : 6),
          ),
          fontSize: 13,
        ),
        child: _ButtonLabel(label, icon: icon, spacing: 6),
      ),
    );
  }
}

class CaptureDropdown<T extends Object> extends StatefulWidget {
  const CaptureDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.fillWidth = false,
  });

  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T>? onChanged;
  final bool fillWidth;

  @override
  State<CaptureDropdown<T>> createState() => _CaptureDropdownState<T>();
}

class _CaptureDropdownState<T extends Object>
    extends State<CaptureDropdown<T>> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final options = widget.options;
    return MenuAnchor(
      childFocusNode: _focus,
      menuChildren: [
        for (final option in options.entries)
          _CaptureDropdownMenuItem(
            label: option.value,
            selected: option.key == widget.value,
            onPressed: () => widget.onChanged?.call(option.key),
          ),
      ],
      builder: (context, controller, child) => Semantics(
        label: widget.label,
        expanded: controller.isOpen,
        child: FilledButton(
          focusNode: _focus,
          onPressed: widget.onChanged == null || options.isEmpty
              ? null
              : () =>
                    controller.isOpen ? controller.close() : controller.open(),
          style: _style(
            theme,
            background: colors.surfaceContainerHighest,
            foreground: colors.onSurface,
            height: 36,
            padding: const .fromLTRB(12, 0, 8, 0),
            radius: .circular(12),
            fontSize: 13,
          ),
          child: Row(
            mainAxisSize: widget.fillWidth ? .max : .min,
            mainAxisAlignment: .spaceBetween,
            spacing: 4,
            children: [
              Flexible(
                child: Text(
                  options[widget.value] ?? widget.label,
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
              ),
              const CaptureIcon(.dropdown),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptureDropdownMenuItem extends StatefulWidget {
  const _CaptureDropdownMenuItem({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_CaptureDropdownMenuItem> createState() =>
      _CaptureDropdownMenuItemState();
}

class _CaptureDropdownMenuItemState extends State<_CaptureDropdownMenuItem> {
  late final _states = WidgetStatesController({if (widget.selected) .selected});

  @override
  void didUpdateWidget(_CaptureDropdownMenuItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _states.update(.selected, widget.selected);
    }
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MenuItemButton(
    autofocus: widget.selected,
    statesController: _states,
    onPressed: widget.onPressed,
    child: Semantics(selected: widget.selected, child: Text(widget.label)),
  );
}

class _ButtonLabel extends StatelessWidget {
  const _ButtonLabel(this.label, {required this.icon, this.spacing = 8});

  final String label;
  final Widget? icon;
  final double spacing;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    spacing: spacing,
    children: [
      ?icon,
      Flexible(child: Text(label, maxLines: 1, overflow: .ellipsis)),
    ],
  );
}

ButtonStyle _style(
  ThemeData theme, {
  required Color background,
  required Color foreground,
  required double height,
  required EdgeInsetsGeometry padding,
  required BorderRadiusGeometry radius,
  double fontSize = 14,
}) {
  final colors = theme.colorScheme;
  final font = theme.textTheme.labelLarge;
  return ButtonStyle(
    backgroundColor: .resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? (background == Colors.transparent
                ? Colors.transparent
                : colors.onSurface.withValues(alpha: .12))
          : background,
    ),
    foregroundColor: .resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? colors.onSurface.withValues(alpha: .38)
          : foreground,
    ),
    overlayColor: .resolveWith((states) {
      if (states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.focused)) {
        return foreground.withValues(alpha: .12);
      }
      return states.contains(WidgetState.hovered)
          ? foreground.withValues(alpha: .08)
          : null;
    }),
    side: .resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: foreground)
          : null,
    ),
    shape: .all(RoundedRectangleBorder(borderRadius: radius)),
    padding: .all(padding),
    minimumSize: .all(Size(0, height)),
    tapTargetSize: .shrinkWrap,
    visualDensity: .standard,
    splashFactory: NoSplash.splashFactory,
    textStyle: .all(
      TextStyle(
        fontFamily: font?.fontFamily,
        fontFamilyFallback: font?.fontFamilyFallback,
        fontSize: fontSize,
        fontWeight: .w500,
        letterSpacing: 0,
      ),
    ),
  );
}

ButtonStyle _focusOutline(ButtonStyle style, Color foreground) =>
    style.copyWith(
      side: .resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(color: foreground)
            : null,
      ),
    );

class CaptureSurface extends StatelessWidget {
  const CaptureSurface({
    super.key,
    required this.child,
    this.padding = const .all(9),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      elevation: 6,
      shadowColor: Colors.black54,
      shape: RoundedRectangleBorder(
        borderRadius: .circular(30),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .5)),
      ),
      clipBehavior: .antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}
