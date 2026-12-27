import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../capture_controls/capture_buttons.dart';
import '../capture_controls/capture_icon.dart';
import '../capture_controls/capture_labels.dart';
import '../capture_controls/capture_selection.dart';
import '../color_picker/color_data.dart';
import '../color_picker/color_loupe.dart';
import '../ruler/measurement.dart';
import '../ruler/ruler_overlay.dart';
import 'capture_geometry.dart';
import 'capture_session.dart';
import 'text_extraction.dart';

class CaptureOverlay extends StatefulWidget {
  const CaptureOverlay({
    super.key,
    required this.session,
    required this.output,
    this.nativeBackground = false,
    required this.onCapture,
    required this.onPickColor,
    required this.onCopyMeasurement,
    required this.onColorHistory,
    required this.onScroll,
    required this.onScrollMode,
    required this.onScrollAt,
    required this.onBack,
    required this.onDone,
    required this.onDownloadModel,
    required this.onTextSettings,
  });

  final CaptureSession session;
  final FrozenOutput output;
  final bool nativeBackground;
  final ValueChanged<CaptureRequest> onCapture;
  final void Function(PickedColor sample, {required bool keepPicking})
  onPickColor;
  final ValueChanged<Measurement> onCopyMeasurement;
  final VoidCallback onColorHistory;
  final VoidCallback onScroll;

  /// Switches between automatic scrolling and scrolling by hand.
  final VoidCallback onScrollMode;

  /// Moves automatic scrolling to a pixel of the output.
  final ValueChanged<Offset> onScrollAt;
  final VoidCallback onBack;
  final VoidCallback onDone;
  final VoidCallback onDownloadModel;
  final VoidCallback onTextSettings;

  @override
  State<CaptureOverlay> createState() => _CaptureOverlayState();
}

class _CaptureOverlayState extends State<CaptureOverlay> {
  int? _pointerId;
  late bool _active;
  Timer? _focusTimer;

  CaptureSession get session => widget.session;
  FrozenOutput get output => widget.output;
  FocusNode get _focus => output.focus;

  @override
  void initState() {
    super.initState();
    _active = output == session.active;
    session.addListener(_focusActiveOutput);
    // The navigator of each new view takes the focus from the active output,
    // in microtasks that follow the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusTimer = Timer(.zero, () => session.active.focus.requestFocus());
    });
  }

  void _focusActiveOutput() {
    final active = session.active == output;
    if (active && !_active && session.scroll == null) _focus.requestFocus();
    _active = active;
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    session.removeListener(_focusActiveOutput);
    super.dispose();
  }

  KeyEventResult _key(KeyEvent event) {
    if (event is KeyUpEvent ||
        (session.scroll == null &&
            (session.busy && session.extraction == null ||
                session.active != output))) {
      return .ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      widget.onBack();
      return .handled;
    }
    if (session.extraction case final extraction?) {
      if (key != .enter ||
          event is! KeyDownEvent ||
          extraction is! TextModelNeeded ||
          extraction.progress != null) {
        return .ignored;
      }
      widget.onDownloadModel();
      return .handled;
    }
    if (session.busy || session.dragging) return .ignored;
    final keyboard = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.tab &&
        event is KeyDownEvent &&
        _focus.hasPrimaryFocus &&
        session.scroll == null &&
        session.selection == null) {
      session.cycleMode(backward: keyboard.isShiftPressed);
      return .handled;
    }
    final move = switch (key) {
      LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
      LogicalKeyboardKey.arrowUp => const Offset(0, -1),
      LogicalKeyboardKey.arrowRight => const Offset(1, 0),
      LogicalKeyboardKey.arrowDown => const Offset(0, 1),
      _ => null,
    };
    if (session.mode.samples && _focus.hasPrimaryFocus) {
      if (move != null &&
          !keyboard.isControlPressed &&
          !keyboard.isAltPressed &&
          !keyboard.isMetaPressed) {
        session.nudgeColor(move * (keyboard.isShiftPressed ? 10 : 1));
        return .handled;
      }
      if (session.mode == .ruler &&
          const SingleActivator(
            .enter,
            shift: true,
            includeRepeats: false,
          ).accepts(event, keyboard)) {
        _measure(session.measurement, keep: true);
        return .handled;
      }
      for (final (shortcut, action) in [
        if (session.mode == .ruler) ...[
          (LogicalKeyboardKey.enter, () => _measure(session.measurement)),
          (LogicalKeyboardKey.keyU, _toggleRulerUnit),
        ] else ...[
          (LogicalKeyboardKey.enter, () => _pick()),
          (LogicalKeyboardKey.space, () => _pick()),
          (LogicalKeyboardKey.keyF, session.cycleColorFormat),
          (LogicalKeyboardKey.keyH, widget.onColorHistory),
        ],
      ]) {
        if (SingleActivator(
          shortcut,
          includeRepeats: false,
        ).accepts(event, keyboard)) {
          action();
          return .handled;
        }
      }
      return .ignored;
    }
    if (session.scroll != null &&
        const SingleActivator(
          .keyM,
          includeRepeats: false,
        ).accepts(event, keyboard)) {
      widget.onScrollMode();
      return .handled;
    }
    if (key == LogicalKeyboardKey.enter &&
        (_focus.hasPrimaryFocus || session.scroll != null)) {
      if (session.scroll != null) {
        widget.onDone();
      } else if (session.mode.action != null && session.selection == null) {
        return .ignored;
      } else if (session.mode != .window || session.hoveredWindow != null) {
        widget.onCapture(session.request(session.mode.action ?? .edit));
      }
      return .handled;
    }
    if (const SingleActivator(
          .keyC,
          control: true,
          includeRepeats: false,
        ).accepts(event, keyboard) &&
        _focus.hasPrimaryFocus &&
        session.scroll == null &&
        (session.mode == .region ||
            session.mode == .window && session.hoveredWindow != null)) {
      widget.onCapture(session.request(.copy));
      return .handled;
    }
    final selection = session.selection;
    if (selection != null &&
        session.mode.draws &&
        session.scroll == null &&
        move != null &&
        _focus.hasPrimaryFocus) {
      final delta = move * (HardwareKeyboard.instance.isShiftPressed ? 10 : 1);
      final bounds = session.active.size;
      session.setSelection(
        selection.translate(
          delta.dx.clamp(-selection.left, bounds.width - selection.right),
          delta.dy.clamp(-selection.top, bounds.height - selection.bottom),
        ),
      );
      return .handled;
    }
    return .ignored;
  }

  void _pick({bool keepPicking = false}) {
    if (!session.busy) {
      widget.onPickColor(session.colorSample, keepPicking: keepPicking);
    }
  }

  void _measure(Measurement? measurement, {bool keep = false}) {
    if (measurement == null || session.busy) return;
    if (keep) {
      session.keepMeasurement(measurement);
    } else {
      widget.onCopyMeasurement(measurement);
    }
  }

  void _toggleRulerUnit() => session.setRulerUnit(
    session.rulerUnit == .logical ? .physical : .logical,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    child: widget.nativeBackground || output.image == null
        ? null
        : RawImage(image: output.image, fit: .fill, filterQuality: .none),
    builder: (context, background) => LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size.isEmpty) return const SizedBox.shrink();
        final active = output == session.active;
        final picking = session.mode == .color;
        final measuring = session.mode == .ruler;
        final scroll = session.scroll;
        final pixelSelection = active ? session.selection : null;
        final selection = pixelSelection == null
            ? null
            : scaleRect(pixelSelection, output.size, size);
        final window = active && session.mode == .window
            ? session.hoveredWindow
            : null;
        final windowOutput = window == null
            ? output
            : session.outputs.firstWhere(
                (candidate) => candidate.monitor.id == window.monitor,
                orElse: () => output,
              );
        final windowRect = window == null
            ? null
            : scaleRect(
                window.bounds
                    .intersect(output.monitor.bounds)
                    .shift(-output.monitor.bounds.topLeft),
                output.monitor.bounds.size,
                size,
              );
        final windowBadge = window == null
            ? null
            : _WindowBadge(
                window,
                scaleRect(
                  window.bounds,
                  windowOutput.monitor.bounds.size,
                  windowOutput.size,
                ).size,
              );
        final logicalSize = output.monitor.bounds.size;
        Offset viewPoint(Offset point) => Offset(
          point.dx * size.width / logicalSize.width,
          point.dy * size.height / logicalSize.height,
        );
        final view = context.findRenderObject() as RenderBox;
        final draft = active ? session.draft : null;
        final hole =
            selection ??
            (draft == null ? null : scaleRect(draft, logicalSize, size)) ??
            (session.mode == .window ? windowRect : null);
        final pointer = active && session.pointer != null
            ? viewPoint(session.pointer!)
            : null;
        final extraction = active ? session.extraction : null;
        final regionPointer = hole == null && session.mode.draws
            ? pointer
            : null;
        final colors = Theme.of(context).colorScheme;
        final panel = scroll?.panel;
        final panelRect = panel == null || panel.output != output.name
            ? null
            : scaleRect(panel.rect, output.monitor.bounds.size, size);
        final message = session.message;

        return Focus(
          focusNode: _focus,
          autofocus: active,
          onKeyEvent: (_, event) => _key(event),
          child: Stack(
            fit: .expand,
            children: [
              if (scroll == null && background != null) background,
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: session.mode.samples ? 0 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: CustomPaint(
                    painter: _OverlayPaint(
                      hole: hole,
                      pointer: regionPointer,
                      outline: colors.primary,
                      window: windowRect != null,
                      scrolling: scroll != null,
                      anchor: !active || scroll == null || scroll.manual
                          ? null
                          : scalePoint(scroll.anchor, output.size, size),
                    ),
                  ),
                ),
              ),
              if (scroll != null && !scroll.manual)
                Positioned.fill(
                  child: Listener(
                    behavior: .opaque,
                    onPointerHover: (event) {
                      // The app rests the pointer next to the anchor.
                      final anchor = scalePoint(
                        scroll.anchor,
                        output.size,
                        size,
                      );
                      if (!active ||
                          (event.localPosition - anchor).distance > 20) {
                        session.trackScrollPointer(inUse: false);
                      }
                    },
                    onPointerSignal: (_) =>
                        session.trackScrollPointer(inUse: false),
                    onPointerDown: (event) {
                      session.trackScrollPointer(inUse: true);
                      if (selection != null &&
                          event.buttons == kPrimaryMouseButton &&
                          selection.contains(event.localPosition)) {
                        final pixel = scalePoint(
                          event.localPosition,
                          size,
                          output.size,
                        );
                        widget.onScrollAt(
                          Offset(
                            pixel.dx.floorToDouble(),
                            pixel.dy.floorToDouble(),
                          ),
                        );
                      }
                    },
                    onPointerUp: (_) =>
                        session.trackScrollPointer(inUse: false),
                    onPointerCancel: (_) =>
                        session.trackScrollPointer(inUse: false),
                  ),
                ),
              if (scroll == null)
                Positioned.fill(
                  child: MouseRegion(
                    cursor: session.mode.samples
                        ? SystemMouseCursors.none
                        : session.mode.draws && selection == null
                        ? SystemMouseCursors.precise
                        : SystemMouseCursors.basic,
                    onEnter: (event) =>
                        session.hover(output, event.localPosition, size),
                    onHover: (event) =>
                        session.hover(output, event.localPosition, size),
                    child: Listener(
                      behavior: .opaque,
                      onPointerSignal: picking
                          ? (event) {
                              if (event is PointerScrollEvent &&
                                  event.scrollDelta.dy != 0 &&
                                  !session.busy) {
                                session.hover(
                                  output,
                                  event.localPosition,
                                  size,
                                );
                                session.zoomColor(event.scrollDelta.dy < 0);
                              }
                            }
                          : null,
                      onPointerDown: (event) {
                        if (picking) {
                          if (event.buttons != kPrimaryMouseButton ||
                              session.busy) {
                            return;
                          }
                          _focus.requestFocus();
                          session.hover(output, event.localPosition, size);
                          _pick(
                            keepPicking:
                                HardwareKeyboard.instance.isShiftPressed,
                          );
                          return;
                        }
                        if (_pointerId != null ||
                            selection != null ||
                            event.buttons != kPrimaryMouseButton) {
                          return;
                        }
                        _focus.requestFocus();
                        final accepted = session.startDrag(
                          output,
                          event.localPosition,
                          size,
                          confinePointer: event.kind == .mouse,
                        );
                        if (accepted) _pointerId = event.pointer;
                      },
                      onPointerMove: (event) {
                        if (_pointerId == event.pointer) {
                          session.updateDrag(output, event.localPosition, size);
                        }
                      },
                      onPointerUp: (event) {
                        if (_pointerId != event.pointer) return;
                        _pointerId = null;
                        if (measuring) {
                          _measure(
                            session.endMeasuring(
                              output,
                              event.localPosition,
                              size,
                            ),
                            keep: HardwareKeyboard.instance.isShiftPressed,
                          );
                          return;
                        }
                        final request = session.endDrag(
                          output,
                          event.localPosition,
                          size,
                          adjust: HardwareKeyboard.instance.isShiftPressed,
                        );
                        if (request != null) widget.onCapture(request);
                      },
                      onPointerCancel: (event) {
                        if (_pointerId != event.pointer) return;
                        _pointerId = null;
                        session.cancelDrag();
                      },
                    ),
                  ),
                ),
              if (measuring)
                RulerOverlay(
                  kept: [
                    for (final kept in session.keptMeasurements)
                      if (kept.output == output.name) kept,
                  ],
                  current: active ? session.measurement : null,
                  copied: session.copied,
                  unit: session.rulerUnit,
                  pixels: output.size,
                  viewport: size,
                ),
              if (measuring && draft != null && pointer != null)
                _Loupe(
                  output: output,
                  pointer: pointer,
                  viewport: size,
                  showHints: false,
                ),
              if (regionPointer != null && !session.busy)
                _Loupe(
                  output: output,
                  pointer: regionPointer,
                  viewport: size,
                  showHints: !session.dragging && session.mode == .region,
                ),
              if (picking && active)
                if ((session.colorPixel, pointer) case (
                  final pixel?,
                  final pointer?,
                ))
                  ColorLoupe(
                    bounds: Offset.zero & output.size,
                    colorAt: output.colorAt,
                    pointer: pointer,
                    pixel: pixel,
                    position: session.colorPosition,
                    viewport: size,
                    zoom: session.zoom,
                    format: session.colorFormat,
                    uppercase: session.uppercaseHex,
                  ),
              if (session.mode == .window &&
                  selection == null &&
                  windowBadge != null &&
                  windowRect != null &&
                  !windowRect.isEmpty &&
                  scroll == null)
                _WindowLabel(
                  badge: windowBadge,
                  rect: windowRect,
                  viewport: size,
                ),
              if ((active || session.toolbarDragSource == output) &&
                  selection == null &&
                  draft == null &&
                  scroll == null)
                Positioned.fill(
                  child: Visibility.maintain(
                    visible: active,
                    child: IgnorePointer(
                      ignoring: !active,
                      child: CustomSingleChildLayout(
                        delegate: _ModeToolbarLayout(switch (session
                            .toolbarPosition(output)) {
                          final position? => viewPoint(position),
                          null => null,
                        }),
                        child: _ModeToolbar(
                          mode: session.mode,
                          onChanged: (value) {
                            _focus.requestFocus();
                            session.changeMode(value);
                          },
                          onHistory: widget.onColorHistory,
                          rulerUnit: output.monitor.scale == 1
                              ? null
                              : session.rulerUnit,
                          onRulerUnit: (value) {
                            _focus.requestFocus();
                            session.setRulerUnit(value);
                          },
                          onDragStart: (position, origin) =>
                              session.startToolbarDrag(
                                output,
                                view.globalToLocal(position),
                                view.globalToLocal(origin),
                                size,
                              ),
                          onDrag: (position) => session.updateToolbarDrag(
                            view.globalToLocal(position),
                            size,
                          ),
                          onDragEnd: session.endToolbarDrag,
                        ),
                      ),
                    ),
                  ),
                ),
              if (active && selection != null && scroll == null) ...[
                if (session.mode.draws)
                  CaptureSelection(
                    rect: selection,
                    nudgeUnit: Offset(
                      size.width / output.size.width,
                      size.height / output.size.height,
                    ),
                    onChanged: session.busy || extraction != null
                        ? null
                        : (rect) => session.setSelection(
                            scaleRect(rect, size, output.size),
                          ),
                  ),
                if (extraction case RecognizingText(:final lines))
                  TextLineMarks(
                    lines: [
                      for (final line in lines)
                        scaleRect(
                          line.shift(pixelSelection!.topLeft),
                          output.size,
                          size,
                        ),
                    ],
                  ),
                _SelectionTools(
                  selection: selection,
                  badge: windowBadge ?? CaptureSizeBadge(pixelSelection!.size),
                  resizable: session.mode.draws,
                  action: session.mode.action,
                  extraction: extraction,
                  busy: session.busy,
                  onCancel: widget.onBack,
                  onScroll: widget.onScroll,
                  onCapture: (action) =>
                      widget.onCapture(session.request(action)),
                  onDownloadModel: widget.onDownloadModel,
                  onTextSettings: widget.onTextSettings,
                ),
              ],
              if (scroll != null && panelRect != null)
                Positioned.fromRect(
                  rect: panelRect,
                  child: Listener(
                    onPointerHover: (event) {
                      if (!scroll.manual && event.delta != .zero) {
                        session.trackScrollPointer(inUse: true);
                      }
                    },
                    child: _ScrollingPanel(
                      scroll: scroll,
                      onBack: widget.onBack,
                      onDone: widget.onDone,
                      onMode: widget.onScrollMode,
                      busy: session.busy,
                    ),
                  ),
                ),
              if (active && message != null && scroll == null)
                Positioned(
                  bottom: 18,
                  left: 16,
                  right: 16,
                  child: Align(
                    child: CaptureSurface(
                      child: Padding(
                        padding: const .symmetric(horizontal: 12, vertical: 5),
                        child: Text(message, textAlign: .center),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _ModeToolbarLayout extends SingleChildLayoutDelegate {
  const _ModeToolbarLayout(this.position);

  final Offset? position;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(constraints.deflate(const .all(8)).biggest);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final horizontal = size.width - childSize.width;
    final vertical = size.height - childSize.height;
    final target = position ?? Offset(horizontal / 2, 24);
    return Offset(
      target.dx.clamp(0.0, horizontal),
      target.dy.clamp(0.0, vertical),
    );
  }

  @override
  bool shouldRelayout(_ModeToolbarLayout oldDelegate) =>
      position != oldDelegate.position;
}

// Fixed labels only. Skia resolves generic and emoji families even for ASCII.
Widget _controlFonts(BuildContext context, Widget child) {
  final theme = Theme.of(context);
  final fonts = theme.extension<RemyaFonts>();
  if (fonts == null) return child;
  final fallback = fonts.config.display.skip(1).toList();
  return Theme(
    data: theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamilyFallback: fallback),
    ),
    child: DefaultTextStyle.merge(
      style: TextStyle(fontFamilyFallback: fallback),
      child: child,
    ),
  );
}

class _ModeToolbar extends StatelessWidget {
  const _ModeToolbar({
    required this.mode,
    required this.onChanged,
    required this.onHistory,
    required this.rulerUnit,
    required this.onRulerUnit,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
  });

  final CaptureMode mode;
  final ValueChanged<CaptureMode> onChanged;
  final VoidCallback onHistory;

  /// Null when both units are the same.
  final RulerUnit? rulerUnit;
  final ValueChanged<RulerUnit> onRulerUnit;
  final void Function(Offset position, Offset origin) onDragStart;
  final ValueChanged<Offset> onDrag;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) => _controlFonts(context, _toolbar());

  Widget _toolbar() => MouseRegion(
    cursor: SystemMouseCursors.grab,
    child: GestureDetector(
      behavior: .opaque,
      dragStartBehavior: .down,
      onPanStart: (event) => onDragStart(
        event.globalPosition,
        event.globalPosition - event.localPosition,
      ),
      onPanUpdate: (event) => onDrag(event.globalPosition),
      onPanEnd: (_) => onDragEnd(),
      onPanCancel: onDragEnd,
      child: CaptureSurface(
        padding: mode == .color || mode == .ruler && rulerUnit == null
            ? const .symmetric(horizontal: 18, vertical: 9)
            : const .all(9),
        child: Wrap(
          alignment: .center,
          crossAxisAlignment: .center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (mode == .color) ...[
              CaptureButton(
                label: l10n.history,
                icon: const CaptureIcon(.history),
                onPressed: onHistory,
              ),
              const CaptureDivider(),
              CaptureHint('LMB', l10n.pick),
              CaptureHint('Shift+LMB', l10n.pickKeep),
              CaptureHint(l10n.scroll, l10n.zoom),
              CaptureHint('F', l10n.format),
            ] else if (mode == .ruler) ...[
              if (rulerUnit case final unit?) ...[
                CaptureSegmentedControl(
                  segments: [
                    CaptureSegment(RulerUnit.logical, l10n.logical),
                    CaptureSegment(RulerUnit.physical, l10n.physical),
                  ],
                  value: unit,
                  onChanged: onRulerUnit,
                ),
                CaptureHint('U', l10n.unit),
                const CaptureDivider(),
              ],
              CaptureHint(l10n.drag, l10n.area),
              CaptureHint(l10n.click, l10n.copy),
              CaptureHint(l10n.shiftClick, l10n.keep),
            ] else ...[
              CaptureSegmentedControl(
                segments: [
                  CaptureSegment(
                    CaptureMode.region,
                    l10n.region,
                    icon: const CaptureIcon.segmentRegion(),
                  ),
                  CaptureSegment(
                    CaptureMode.window,
                    l10n.window,
                    icon: const CaptureIcon.segmentWindow(),
                  ),
                  CaptureSegment(
                    CaptureMode.text,
                    l10n.text,
                    icon: const CaptureIcon.segmentText(),
                  ),
                  CaptureSegment(
                    CaptureMode.qr,
                    l10n.qrCode,
                    icon: const CaptureIcon.segmentQr(),
                  ),
                ],
                value: mode,
                onChanged: onChanged,
              ),
              const CaptureDivider(),
              ...switch (mode) {
                .window => [
                  CaptureHint(l10n.click, l10n.copy),
                  CaptureHint('Enter', l10n.edit),
                ],
                .text => [
                  CaptureHint(l10n.drag, l10n.copyText),
                  CaptureHint(l10n.click, l10n.window),
                  CaptureHint('Shift', l10n.adjustFirst),
                ],
                .qr => [
                  CaptureHint(l10n.drag, l10n.scan),
                  CaptureHint(l10n.click, l10n.window),
                  CaptureHint('Shift', l10n.adjustFirst),
                ],
                _ => const <Widget>[],
              },
              CaptureHint('Tab', l10n.switchLabel),
            ],
            CaptureHint('Esc', l10n.cancel),
          ],
        ),
      ),
    ),
  );
}

class _WindowLabel extends StatelessWidget {
  const _WindowLabel({
    required this.badge,
    required this.rect,
    required this.viewport,
  });

  final Widget badge;
  final Rect rect;
  final Size viewport;

  @override
  Widget build(BuildContext context) {
    final left = (rect.left + 16)
        .clamp(8.0, math.max(8.0, viewport.width - 220))
        .toDouble();
    return Positioned(
      top: (rect.top + 14).clamp(82.0, math.max(82.0, viewport.height - 70)),
      left: left,
      child: IgnorePointer(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(450, viewport.width - left),
          ),
          child: badge,
        ),
      ),
    );
  }
}

class _WindowBadge extends StatelessWidget {
  const _WindowBadge(this.window, this.pixelSize);

  final CaptureWindow window;
  final Size pixelSize;

  @override
  Widget build(BuildContext context) => CaptureSurface(
    child: Row(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        const CaptureIcon(.window),
        Flexible(child: Text(window.windowClass, overflow: .ellipsis)),
        Flexible(child: Text(window.title, overflow: .ellipsis)),
        CaptureSizeBadge(pixelSize),
      ],
    ),
  );
}

class _SelectionTools extends StatelessWidget {
  const _SelectionTools({
    required this.selection,
    required this.badge,
    required this.resizable,
    required this.action,
    required this.extraction,
    required this.busy,
    required this.onCancel,
    required this.onScroll,
    required this.onCapture,
    required this.onDownloadModel,
    required this.onTextSettings,
  });

  final Rect selection;
  final Widget badge;
  final bool resizable;

  /// The text or QR action of the selection, or null for copy and edit.
  final CaptureAction? action;
  final TextExtraction? extraction;
  final bool busy;
  final VoidCallback onCancel;
  final VoidCallback onScroll;
  final ValueChanged<CaptureAction> onCapture;
  final VoidCallback onDownloadModel;
  final VoidCallback onTextSettings;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    final actionLabel = action == .scanQr ? l10n.scanQr : l10n.extractText;
    return CustomMultiChildLayout(
      delegate: _SelectionToolsLayout(selection),
      children: [
        LayoutId(
          id: _SelectionPart.badge,
          child: IgnorePointer(child: badge),
        ),
        LayoutId(
          id: _SelectionPart.actions,
          child: Column(
            crossAxisAlignment: .end,
            mainAxisSize: .min,
            spacing: 10,
            children: [
              if (extraction case final extraction?)
                TextExtractionStatus(
                  extraction: extraction,
                  onCancel: onCancel,
                  onDownload: onDownloadModel,
                  onSettings: onTextSettings,
                )
              else
                CaptureSurface(
                  child: Wrap(
                    alignment: .end,
                    crossAxisAlignment: .center,
                    spacing: 4,
                    runSpacing: 4,
                    children: action != null
                        ? [
                            CaptureButton(
                              label: l10n.cancel,
                              variant: .text,
                              icon: const CaptureIcon(.close),
                              onPressed: busy ? null : onCancel,
                            ),
                            CaptureButton(
                              label: actionLabel,
                              icon: CaptureIcon(
                                action == .scanQr ? .qrScanner : .extractText,
                              ),
                              onPressed: busy ? null : () => onCapture(action),
                            ),
                          ]
                        : [
                            CaptureToggleChip(
                              label: l10n.scrolling,
                              selected: false,
                              icon: const CaptureIcon(.scrollCapture),
                              onChanged: busy ? null : (_) => onScroll(),
                            ),
                            const CaptureDivider(),
                            CaptureButton(
                              label: l10n.cancel,
                              variant: .text,
                              icon: const CaptureIcon(.close),
                              onPressed: busy ? null : onCancel,
                            ),
                            CaptureButton(
                              label: l10n.edit,
                              variant: .tonal,
                              icon: const CaptureIcon(.edit),
                              onPressed: busy ? null : () => onCapture(.edit),
                            ),
                            CaptureButton(
                              label: l10n.copy,
                              icon: const CaptureIcon(.copy),
                              onPressed: busy ? null : () => onCapture(.copy),
                            ),
                          ],
                  ),
                ),
              IgnorePointer(
                child: CaptureSurface(
                  child: Wrap(
                    alignment: .end,
                    spacing: 12,
                    runSpacing: 4,
                    children: switch (extraction) {
                      RecognizingText() => [
                        CaptureHint('Esc', l10n.backToSelection),
                      ],
                      TextModelNeeded(:final progress) => [
                        if (progress == null)
                          CaptureHint('Enter', l10n.download),
                        CaptureHint('Esc', l10n.backToSelection),
                      ],
                      null => [
                        if (action != null)
                          CaptureHint('Enter', actionLabel)
                        else ...[
                          CaptureHint('Ctrl+C', l10n.copy),
                          CaptureHint('Enter', l10n.edit),
                        ],
                        CaptureHint('Esc', l10n.cancel),
                        if (resizable) ...[
                          CaptureHint('Shift', l10n.keepRatio),
                          CaptureHint('←↑→↓', l10n.nudge),
                        ],
                      ],
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _SelectionPart { badge, actions }

class _SelectionToolsLayout extends MultiChildLayoutDelegate {
  _SelectionToolsLayout(this.selection);

  final Rect selection;

  @override
  void performLayout(Size size) {
    final margin = math.min(8.0, size.shortestSide / 2);
    final available = Size(size.width - 2 * margin, size.height - 2 * margin);
    final badge = layoutChild(
      _SelectionPart.badge,
      BoxConstraints.loose(available),
    );
    final badgeLeft = selection.left.clamp(
      margin,
      size.width - badge.width - margin,
    );
    final badgeAbove = selection.top - badge.height - 12;
    var badgeTop = math.max(badgeAbove, margin);

    final actions = layoutChild(
      _SelectionPart.actions,
      BoxConstraints(
        maxWidth: math.min(620, available.width),
        maxHeight: available.height,
      ),
    );
    final below = math.max(
      selection.bottom + 16,
      badgeTop + badge.height + margin,
    );
    final above = badgeTop - actions.height - margin;
    final latest = size.height - actions.height - margin;
    if (badgeTop + badge.height + margin > latest && above < margin) {
      badgeTop = margin;
    }
    positionChild(_SelectionPart.badge, Offset(badgeLeft, badgeTop));
    final top = below <= latest
        ? below
        : above >= margin
        ? above
        : math.min(latest, badgeTop + badge.height + margin);
    final left = (selection.right - actions.width).clamp(
      margin,
      size.width - actions.width - margin,
    );
    positionChild(_SelectionPart.actions, Offset(left, top));
  }

  @override
  bool shouldRelayout(_SelectionToolsLayout oldDelegate) =>
      oldDelegate.selection != selection;
}

class _Loupe extends StatelessWidget {
  const _Loupe({
    required this.output,
    required this.pointer,
    required this.viewport,
    required this.showHints,
  });

  final FrozenOutput output;
  final Offset pointer;
  final Size viewport;
  final bool showHints;

  @override
  Widget build(BuildContext context) {
    final pixel = output.pixelAt(pointer, viewport);
    final colors = Theme.of(context).colorScheme;
    final color = output.colorAt(pixel).toARGB32() & 0xffffff;
    final hex = color.toRadixString(16).padLeft(6, '0').toUpperCase();
    final loupe = IgnorePointer(
      child: CustomMultiChildLayout(
        delegate: _LoupeLayout(pointer),
        children: [
          if (showHints)
            LayoutId(id: _LoupePart.hints, child: const _RegionPointerHints()),
          LayoutId(
            id: _LoupePart.preview,
            child: Column(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                ClipRRect(
                  borderRadius: .circular(32),
                  child: CustomPaint(
                    painter: _LoupePaint(output, pixel, colors.primary),
                    size: const Size.square(144),
                  ),
                ),
                CaptureTooltipLabel(
                  '${pixel.dx.toInt()}, ${pixel.dy.toInt()} · #$hex',
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return _controlFonts(context, loupe);
  }
}

class _RegionPointerHints extends StatelessWidget {
  const _RegionPointerHints();

  @override
  Widget build(BuildContext context) => Semantics(
    label: l10n.dragToSelectAnAreaClickTo,
    excludeSemantics: true,
    child: CaptureSurface(
      padding: const .symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: .min,
        spacing: 12,
        children: [
          CaptureHint(l10n.drag, l10n.selectArea),
          CaptureHint(l10n.click, l10n.fullScreen),
        ],
      ),
    ),
  );
}

enum _LoupePart { hints, preview }

/// Centers the hints above the pointer and the preview below it, swapping
/// sides when the preview does not fit under the pointer.
class _LoupeLayout extends MultiChildLayoutDelegate {
  _LoupeLayout(this.pointer);

  final Offset pointer;

  @override
  void performLayout(Size size) {
    const aboveGap = 12.0;
    // Leaves room for the cursor image, which hangs below its hotspot.
    const belowGap = 28.0;
    const stackGap = 8.0;
    final hasHints = hasChild(_LoupePart.hints);
    final hints = hasHints
        ? layoutChild(_LoupePart.hints, BoxConstraints.loose(size))
        : Size.zero;
    final preview = layoutChild(_LoupePart.preview, BoxConstraints.loose(size));
    final below = pointer.dy + belowGap + preview.height <= size.height;
    final previewY = below
        ? pointer.dy + belowGap
        : pointer.dy - aboveGap - preview.height;
    var hintsY = below
        ? pointer.dy - aboveGap - hints.height
        : pointer.dy + belowGap;
    // Near an edge, stack the hints beyond the preview instead of letting
    // them slide under the cursor.
    if (below && hintsY < 0) {
      hintsY = previewY + preview.height + stackGap;
    } else if (!below && hintsY + hints.height > size.height) {
      hintsY = previewY - stackGap - hints.height;
    }
    Offset at(Size child, double y) => Offset(
      (pointer.dx - child.width / 2).clamp(
        0.0,
        math.max(0.0, size.width - child.width),
      ),
      y.clamp(0.0, math.max(0.0, size.height - child.height)),
    );

    if (hasHints) positionChild(_LoupePart.hints, at(hints, hintsY));
    positionChild(_LoupePart.preview, at(preview, previewY));
  }

  @override
  bool shouldRelayout(_LoupeLayout oldDelegate) =>
      pointer != oldDelegate.pointer;
}

class _LoupePaint extends CustomPainter {
  const _LoupePaint(this.output, this.pixel, this.color);

  final FrozenOutput output;
  final Offset pixel;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final focus = pixel + const Offset(.5, .5);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(8);
    if (output.image case final image?) {
      canvas.drawImage(image, -focus, Paint()..filterQuality = .none);
    } else if (output.pixels != null || output.pixelBuffer != null) {
      final radiusX = (center.dx / 8).ceil() + 1;
      final radiusY = (center.dy / 8).ceil() + 1;
      final minX = math.max(0, pixel.dx.toInt() - radiusX);
      final maxX = math.min(
        output.size.width.toInt() - 1,
        pixel.dx.toInt() + radiusX,
      );
      final minY = math.max(0, pixel.dy.toInt() - radiusY);
      final maxY = math.min(
        output.size.height.toInt() - 1,
        pixel.dy.toInt() + radiusY,
      );
      final fill = Paint();
      for (var y = minY; y <= maxY; y++) {
        for (var x = minX; x <= maxX; x++) {
          fill.color = output.colorAt(Offset(x.toDouble(), y.toDouble()));
          canvas.drawRect(
            Rect.fromLTWH(x - focus.dx, y - focus.dy, 1, 1),
            fill,
          );
        }
      }
    }
    canvas.restore();
    final outline = Paint()
      ..color = color
      ..style = .stroke;
    canvas.drawRect(
      Rect.fromCenter(center: center, width: 8, height: 8),
      outline,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1),
        const Radius.circular(31),
      ),
      outline..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_LoupePaint old) =>
      old.pixel != pixel || old.output != output || old.color != color;
}

class _OverlayPaint extends CustomPainter {
  const _OverlayPaint({
    required this.hole,
    required this.pointer,
    required this.outline,
    required this.window,
    required this.scrolling,
    required this.anchor,
  });

  final Rect? hole;
  final Offset? pointer;
  final Color outline;
  final bool window;
  final bool scrolling;

  /// Where the wheel turns. Marked outside the hole, which gets captured.
  final Offset? anchor;

  @override
  void paint(Canvas canvas, Size size) {
    final scrim = Path()
      ..addRect(Offset.zero & size)
      ..fillType = .evenOdd;
    final rect = hole;
    if (rect != null) scrim.addRect(scrolling ? rect.inflate(1) : rect);
    canvas.drawPath(scrim, Paint()..color = const Color(0x8c000000));
    if (rect != null && window && !scrolling) {
      canvas.drawRect(
        rect,
        Paint()
          ..color = outline
          ..style = .stroke
          ..strokeWidth = 3,
      );
    }
    if (rect != null && scrolling) {
      final path = Path()..addRect(rect.inflate(1.5));
      final paint = Paint()
        ..color = outline
        ..style = .stroke
        ..strokeWidth = 1;
      for (final metric in path.computeMetrics()) {
        for (var start = 0.0; start < metric.length; start += 12) {
          canvas.drawPath(
            metric.extractPath(start, math.min(start + 6, metric.length)),
            paint,
          );
        }
      }
    }
    if ((rect, anchor) case (final rect?, final anchor?)) {
      final paint = Paint()..color = outline;
      final edge = rect.inflate(4);
      for (final (tip, out) in [
        (Offset(anchor.dx, edge.top), const Offset(0, -8)),
        (Offset(anchor.dx, edge.bottom), const Offset(0, 8)),
        (Offset(edge.left, anchor.dy), const Offset(-8, 0)),
        (Offset(edge.right, anchor.dy), const Offset(8, 0)),
      ]) {
        final side = Offset(out.dy, out.dx) * .75;
        canvas.drawPath(
          Path()..addPolygon([tip, tip + out + side, tip + out - side], true),
          paint,
        );
      }
    }
    final at = pointer;
    if (at != null) {
      final paint = Paint()
        ..color = outline.withValues(alpha: .55)
        ..strokeWidth = 1;
      canvas.drawLine(Offset(0, at.dy), Offset(size.width, at.dy), paint);
      canvas.drawLine(Offset(at.dx, 0), Offset(at.dx, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_OverlayPaint old) =>
      old.hole != hole ||
      old.pointer != pointer ||
      old.outline != outline ||
      old.window != window ||
      old.scrolling != scrolling ||
      old.anchor != anchor;
}

class _ScrollingPanel extends StatelessWidget {
  const _ScrollingPanel({
    required this.scroll,
    required this.onBack,
    required this.onDone,
    required this.onMode,
    required this.busy,
  });

  final ScrollPreview scroll;
  final VoidCallback onBack;
  final VoidCallback onDone;
  final VoidCallback onMode;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final png = scroll.png;
    return CaptureSurface(
      child: Padding(
        padding: const .all(8),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                const CaptureIcon(.scrollCapture),
                Flexible(
                  child: Text(
                    l10n.scrollingCapture,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            Text(scroll.message, style: theme.textTheme.bodySmall),
            Wrap(
              spacing: 8,
              children: [
                CaptureKeycap(l10n.frameCount(count: scroll.frames)),
                CaptureSizeBadge(
                  Size(scroll.width.toDouble(), scroll.height.toDouble()),
                ),
              ],
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: .circular(12),
                child: ColoredBox(
                  color: theme.colorScheme.surface,
                  child: png == null
                      ? const SizedBox.expand()
                      : Image.memory(
                          png,
                          fit: .contain,
                          alignment: .bottomCenter,
                          gaplessPlayback: true,
                        ),
                ),
              ),
            ),
            LinearProgressIndicator(value: scroll.ready ? 1 : null),
            CaptureButton(
              label: scroll.manual
                  ? l10n.scrollAutomatically
                  : l10n.scrollByHand,
              icon: const CaptureIcon(.scrollCapture),
              variant: .text,
              onPressed: busy ? null : onMode,
            ),
            Wrap(
              alignment: .end,
              spacing: 4,
              children: [
                CaptureButton(
                  label: l10n.cancel,
                  variant: .text,
                  onPressed: busy ? null : onBack,
                ),
                CaptureButton(
                  label: l10n.done,
                  icon: const CaptureIcon(.check),
                  onPressed: busy || scroll.frames == 0 ? null : onDone,
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                CaptureHint('Enter', l10n.done),
                CaptureHint('M', l10n.switchMode),
                CaptureHint('Esc', l10n.back),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
