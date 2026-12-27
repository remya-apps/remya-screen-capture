part of 'image_editor.dart';

class _EditorAppBar extends StatelessWidget {
  const _EditorAppBar({required this.editor, required this.view});

  final _ImageEditorState editor;
  final _View view;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final zoom = (view.scale * View.of(context).devicePixelRatio * 100).round();
    return Material(
      color: colors.surfaceContainer,
      child: SizedBox(
        height: 64,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 1024;
            final tiny = constraints.maxWidth < 540;
            final title = _WindowDrag(
              onMove: editor.widget.onMoveWindow,
              child: tiny
                  ? const CaptureAppIcon()
                  : _EditorTitle(
                      name: editor._name,
                      size: editor._document.crop.size,
                      edited: editor._dirty,
                    ),
            );
            return Padding(
              padding: const .symmetric(horizontal: 12),
              child: Row(
                spacing: compact ? 2 : 8,
                children: [
                  if (tiny)
                    title
                  else if (compact)
                    Expanded(child: title)
                  else
                    SizedBox(width: 298, child: title),
                  if (!compact)
                    Expanded(
                      child: _WindowDrag(onMove: editor.widget.onMoveWindow),
                    ),
                  if (!tiny)
                    Material(
                      color: colors.surfaceContainerHighest,
                      borderRadius: .circular(20),
                      child: Row(
                        children: [
                          CaptureIconButton(
                            icon: .zoomOut,
                            label: l10n.zoomOut,
                            shortcut: 'Ctrl+-',
                            onPressed: () => editor._setZoom(
                              view,
                              view.scale / 1.25,
                              view.size.center(Offset.zero),
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '$zoom%',
                              textAlign: .center,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                          CaptureIconButton(
                            icon: .zoomIn,
                            label: l10n.zoomIn,
                            shortcut: 'Ctrl++',
                            onPressed: () => editor._setZoom(
                              view,
                              view.scale * 1.25,
                              view.size.center(Offset.zero),
                            ),
                          ),
                          CaptureIconButton(
                            icon: .fitScreen,
                            label: l10n.fitToWindow,
                            shortcut: 'Ctrl+0',
                            onPressed: editor._fit,
                          ),
                        ],
                      ),
                    ),
                  if (!compact)
                    Expanded(
                      child: _WindowDrag(onMove: editor.widget.onMoveWindow),
                    ),
                  CaptureIconButton(
                    icon: .undo,
                    label: l10n.undo,
                    shortcut: 'Ctrl+Z',
                    onPressed: editor._canUndo ? () => editor._step(-1) : null,
                  ),
                  CaptureIconButton(
                    icon: .redo,
                    label: l10n.redo,
                    shortcut: 'Ctrl+Y',
                    onPressed: editor._canRedo ? () => editor._step(1) : null,
                  ),
                  if (!tiny) const CaptureDivider(),
                  if (compact) ...[
                    CaptureIconButton(
                      icon: .copy,
                      label: l10n.copy,
                      shortcut: 'Ctrl+C',
                      onPressed: editor._busy
                          ? null
                          : () => editor._export(copy: true),
                    ),
                    CaptureIconButton(
                      icon: .save,
                      label: l10n.save,
                      shortcut: 'Ctrl+S',
                      onPressed: editor._busy
                          ? null
                          : () => editor._export(copy: false),
                    ),
                  ] else ...[
                    CaptureButton(
                      label: l10n.copy,
                      icon: const CaptureIcon(.copy),
                      variant: .tonal,
                      onPressed: editor._busy
                          ? null
                          : () => editor._export(copy: true),
                    ),
                    CaptureButton(
                      label: l10n.save,
                      icon: const CaptureIcon(.save),
                      onPressed: editor._busy
                          ? null
                          : () => editor._export(copy: false),
                    ),
                  ],
                  _EditorMenu(editor: editor),
                  if (tiny) const Spacer(),
                  CaptureIconButton(
                    icon: .close,
                    label: l10n.close,
                    shortcut: 'Esc',
                    onPressed: editor._busy ? null : editor._close,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WindowDrag extends StatelessWidget {
  const _WindowDrag({required this.onMove, this.child});

  final VoidCallback? onMove;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: .opaque,
    onPointerDown: (event) {
      if (event.buttons == kPrimaryButton) onMove?.call();
    },
    child: SizedBox(height: double.infinity, child: child),
  );
}

class _EditorTitle extends StatelessWidget {
  const _EditorTitle({
    required this.name,
    required this.size,
    required this.edited,
  });

  final String name;
  final Size size;
  final bool edited;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      spacing: 8,
      children: [
        const CaptureAppIcon(),
        Expanded(
          child: Column(
            mainAxisAlignment: .center,
            crossAxisAlignment: .start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: .ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                edited
                    ? l10n.sizeEdited(
                        size: '${size.width.round()} × ${size.height.round()}',
                      )
                    : '${size.width.round()} × ${size.height.round()}',
                maxLines: 1,
                overflow: .ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EditorMenu extends StatelessWidget {
  const _EditorMenu({required this.editor});

  final _ImageEditorState editor;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        onPressed: editor._busy
            ? null
            : () => editor._export(copy: false, saveAs: true),
        child: Text(l10n.saveAs),
      ),
      MenuItemButton(onPressed: editor._fit, child: Text(l10n.fitToWindow)),
      MenuItemButton(
        onPressed: () => editor._actualSize(View.of(context).devicePixelRatio),
        child: Text(l10n.actualSize),
      ),
      MenuItemButton(
        onPressed: editor._selection == null ? null : editor._duplicate,
        child: Text(l10n.duplicateSelectedObject),
      ),
      MenuItemButton(
        onPressed: editor._selection == null ? null : editor._remove,
        child: Text(l10n.deleteSelectedObject),
      ),
      MenuItemButton(
        onPressed: () => _showShortcuts(context),
        child: Text(l10n.keyboardShortcuts),
      ),
      MenuItemButton(
        onPressed: () async {
          try {
            await openCaptureSettings();
          } catch (error) {
            if (editor.mounted) {
              editor._notify(l10n.couldNotOpenSettings(error: error));
            }
          }
        },
        child: Text(l10n.settings),
      ),
    ],
    builder: (context, menu, child) => CaptureIconButton(
      icon: .more,
      label: l10n.moreActions,
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
    ),
  );
}

class _ToolRail extends StatelessWidget {
  const _ToolRail({required this.editor});

  final _ImageEditorState editor;

  @override
  Widget build(BuildContext context) {
    return _FloatingTools(
      radius: 30,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          spacing: 4,
          children: [
            for (final tool in _Tool.values) ...[
              if (tool == .crop)
                const Divider(height: 1, thickness: 1, indent: 8, endIndent: 8),
              CaptureIconButton(
                icon: tool.icon,
                label: tool.label,
                shortcut: tool.shortcut,
                selected: tool == editor._tool,
                onPressed: () => editor._selectTool(tool),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FloatingTools extends StatelessWidget {
  const _FloatingTools({required this.child, required this.radius});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      elevation: 5,
      shadowColor: Colors.black45,
      clipBehavior: .antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: .circular(radius),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .5)),
      ),
      child: Padding(padding: const .all(9), child: child),
    );
  }
}

class _ToolOptions extends StatelessWidget {
  const _ToolOptions({required this.editor});

  final _ImageEditorState editor;

  @override
  Widget build(BuildContext context) {
    final tool = editor._optionsTool;
    final style = editor._style;
    final canChangeMask = editor._selection == null;
    final colors = Theme.of(context).colorScheme;
    void change(_Style next) => editor._changeStyle(next);
    final palette = <Widget>[
      if (tool.palette.isNotEmpty) ...[
        for (final entry in tool.palette.entries)
          CaptureSwatch(
            color: entry.value,
            label: entry.key,
            selected: style.color == entry.value,
            onPressed: () => change(style.copyWith(color: entry.value)),
          ),
        CaptureSwatch.custom(
          color: tool.palette.containsValue(style.color) ? null : style.color,
          selected: !tool.palette.containsValue(style.color),
          onPressed: editor._chooseColor,
        ),
        CaptureIconButton(
          icon: .colorize,
          label: l10n.eyedropper,
          shortcut: 'I',
          selected: editor._picking,
          onPressed: editor._picking
              ? editor._endPicking
              : editor._startPicking,
        ),
      ],
    ];
    final size = switch (tool.sizes) {
      (final double min, final double max) when tool != .text => _SizeField(
        editor: editor,
        style: style,
        tool: tool,
        min: min,
        max: max,
      ),
      _ => null,
    };
    final corners = CaptureSegmentedControl<bool>(
      segments: [
        CaptureSegment(
          false,
          l10n.square,
          icon: const CaptureSquareCornerIcon(),
        ),
        CaptureSegment(
          true,
          l10n.rounded,
          icon: const CaptureIcon(.roundedCorner),
        ),
      ],
      value: style.rounded,
      onChanged: (value) => change(style.copyWith(rounded: value)),
    );
    final modes = <Widget>[
      if (tool == .mosaic) ...[
        CaptureSegmentedControl<_Mosaic>(
          segments: [
            CaptureSegment(
              .pixelate,
              l10n.pixelate,
              icon: const CaptureIcon(.pixelate),
            ),
            CaptureSegment(.blur, l10n.blur, icon: const CaptureIcon(.mosaic)),
          ],
          value: style.mosaic,
          onChanged: (value) => change(style.copyWith(mosaic: value)),
        ),
        const CaptureDivider(),
        CaptureSegmentedControl<bool>(
          segments: [
            CaptureSegment(true, l10n.brush, icon: const CaptureIcon(.brush)),
            CaptureSegment(
              false,
              l10n.area,
              icon: const CaptureIcon(.rectangle),
            ),
          ],
          value: style.brush,
          onChanged: canChangeMask
              ? (value) => change(style.copyWith(brush: value))
              : null,
        ),
      ],
      if (tool.isShape)
        CaptureSegmentedControl<bool>(
          segments: [
            CaptureSegment(
              false,
              l10n.border,
              icon: const CaptureIcon(.rectangle),
            ),
            CaptureSegment(
              true,
              l10n.fill,
              icon: const CaptureIcon(.filledSquare),
            ),
          ],
          value: style.fill,
          onChanged: (value) => change(style.copyWith(fill: value)),
        ),
      if (tool == .rectangle) ...[const CaptureDivider(), corners],
      if (tool == .spotlight) corners,
      if (tool.isLine)
        CaptureSegmentedControl<_LineEnds>(
          segments: [
            CaptureSegment(.line, l10n.line, icon: const CaptureIcon(.line)),
            CaptureSegment(
              .arrow,
              l10n.arrow,
              icon: const CaptureIcon(.arrowRight),
            ),
            CaptureSegment(
              .double,
              l10n.double,
              icon: const CaptureIcon(.arrowRange),
            ),
          ],
          value: style.ends,
          onChanged: (value) => change(style.copyWith(ends: value)),
        ),
      if (tool == .counter) ...[
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            borderRadius: .circular(18),
          ),
          child: Padding(
            padding: const .symmetric(horizontal: 12, vertical: 8),
            child: Text(l10n.nextCounter(number: editor._nextCounter)),
          ),
        ),
        CaptureButton(
          label: l10n.reset,
          icon: const CaptureIcon(.undo),
          variant: .text,
          onPressed: editor._resetCounter,
        ),
      ],
      if (tool == .text) _TextOptions(editor: editor, style: style),
      if (tool == .crop) ...[
        CaptureSegmentedControl<_CropRatio>(
          segments: [
            for (final ratio in _CropRatio.values)
              CaptureSegment(ratio, ratio.label),
          ],
          value: editor._cropRatio,
          onChanged: editor._changeCropRatio,
        ),
        CaptureSizeBadge(editor._crop!.size),
        const CaptureDivider(),
        CaptureButton(
          label: l10n.cancel,
          icon: const CaptureIcon(.close),
          variant: .text,
          onPressed: () => editor._selectTool(.move),
        ),
        CaptureButton(
          label: l10n.apply,
          icon: const CaptureIcon(.check),
          onPressed: editor._applyCrop,
        ),
      ],
    ];
    List<Widget> joined(List<List<Widget>> groups) => [
      for (final (index, group)
          in groups.where((g) => g.isNotEmpty).indexed) ...[
        if (index > 0) const CaptureDivider(),
        ...group,
      ],
    ];
    // Modes and size share the first row and colours get the second; a tool
    // without modes or colours keeps everything on one row.
    final settings = joined([
      modes,
      [?size],
    ]);
    final rows = palette.isEmpty || modes.isEmpty
        ? [
            joined([
              modes,
              palette,
              [?size],
            ]),
          ]
        : [settings, palette];
    return _FloatingTools(
      radius: 30,
      child: SingleChildScrollView(
        scrollDirection: .horizontal,
        child: Column(
          mainAxisSize: .min,
          spacing: 12,
          children: [
            for (final row in rows)
              Row(mainAxisSize: .min, spacing: 4, children: row),
          ],
        ),
      ),
    );
  }
}

class _TextOptions extends StatelessWidget {
  const _TextOptions({required this.editor, required this.style});

  final _ImageEditorState editor;
  final _Style style;

  Future<void> _chooseFont(BuildContext context) async {
    final family = await showRemyaFontPicker(context, selected: style.font);
    if (!editor.mounted) return;
    if (family != null && family != editor._style.font) {
      editor._changeStyle(editor._style.copyWith(font: family));
    }
    if (editor._typing && !editor._picking) editor._textFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    spacing: 4,
    children: [
      Semantics(
        label: l10n.font,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: CaptureButton(
            label: remyaFontLabel(style.font),
            icon: const CaptureIcon(.dropdown),
            variant: .tonal,
            onPressed: () => _chooseFont(context),
          ),
        ),
      ),
      CaptureDropdown<double>(
        label: l10n.fontSize,
        options: {
          for (final size in <double>{
            10,
            12,
            14,
            16,
            18,
            20,
            22,
            24,
            28,
            32,
            36,
            48,
            72,
            style.size,
          })
            size: '${size.round()}',
        },
        value: style.size,
        onChanged: (value) => editor._changeStyle(style.copyWith(size: value)),
      ),
      const CaptureDivider(),
      CaptureIconButton(
        icon: .bold,
        label: l10n.bold,
        selected: style.bold,
        onPressed: () => editor._changeStyle(style.copyWith(bold: !style.bold)),
      ),
      CaptureIconButton(
        icon: .italic,
        label: l10n.italic,
        selected: style.italic,
        onPressed: () =>
            editor._changeStyle(style.copyWith(italic: !style.italic)),
      ),
      CaptureIconButton(
        icon: .underline,
        label: l10n.underline,
        selected: style.underline,
        onPressed: () =>
            editor._changeStyle(style.copyWith(underline: !style.underline)),
      ),
    ],
  );
}

class _EditorStatus extends StatelessWidget {
  const _EditorStatus({required this.editor, required this.view});

  final _ImageEditorState editor;
  final _View view;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: colors.onSurfaceVariant);
    final count = editor._document.objects.length;
    return Material(
      color: colors.surfaceContainer,
      child: SizedBox(
        height: 36,
        child: Padding(
          padding: const .symmetric(horizontal: 16),
          child: Row(
            spacing: 16,
            children: [
              Expanded(
                child: Text(
                  editor._picking
                      ? l10n.eyedropperHint(tool: editor._tool.label)
                      : '${editor._tool.label} — ${editor._tool.hint}',
                  overflow: .ellipsis,
                  style: style,
                ),
              ),
              ValueListenableBuilder(
                valueListenable: editor._cursor,
                builder: (context, cursor, child) {
                  if (cursor == null || !view.visibleImage.contains(cursor)) {
                    return const SizedBox.shrink();
                  }
                  final crop = view.crop;
                  final point = view.toImage(cursor);
                  final value = editor._pickValue(view, cursor);
                  return ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: view.workspace.width / 3,
                    ),
                    child: Text(
                      '${value == null ? '' : '$value   '}${(point.dx - crop.left).floor()}, ${(point.dy - crop.top).floor()}',
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: style,
                    ),
                  );
                },
              ),
              Text(l10n.objectCount(count: count), style: style),
              TextButton.icon(
                onPressed: () => _showShortcuts(context),
                icon: const CaptureIcon(.keyboard),
                label: Text(l10n.shortcuts),
                style: TextButton.styleFrom(
                  textStyle: style,
                  foregroundColor: colors.onSurfaceVariant,
                  iconColor: colors.onSurfaceVariant,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: .shrinkWrap,
                  padding: const .symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showShortcuts(BuildContext context) =>
    showCaptureShortcuts(context, [
      [
        (
          l10n.tools,
          [
            for (final tool in _Tool.values) (tool.label, [tool.shortcut]),
          ],
        ),
      ],
      [
        (
          l10n.edit,
          [
            (l10n.undo, ['Ctrl', 'Z']),
            (l10n.redo, ['Ctrl', 'Y']),
            (l10n.deleteObject, ['Del']),
            (l10n.duplicate, ['Ctrl', 'D']),
            (l10n.copyImage, ['Ctrl', 'C']),
            (l10n.save, ['Ctrl', 'S']),
            (l10n.saveAs, ['Ctrl', 'Shift', 'S']),
            (l10n.close, ['Esc']),
          ],
        ),
      ],
      [
        (
          l10n.view,
          [
            (l10n.zoomInOut, ['Ctrl', '+', '−']),
            (l10n.fitToWindow, ['Ctrl', '0']),
            (l10n.actualSize, ['Ctrl', '1']),
            (l10n.pan, ['Space', l10n.drag]),
            (l10n.constrainAngleRatio, ['Shift']),
          ],
        ),
        (
          l10n.style,
          [
            (l10n.eyedropper, ['I']),
            (l10n.strokeSize, ['[', ']']),
            (l10n.brushSize, ['Alt', l10n.rightDrag]),
            (l10n.presetColor, ['1', '…', '8']),
          ],
        ),
      ],
    ]);
