import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../text_recognition/text_layout.dart';
import '../text_recognition/text_models.dart';
import '../text_recognition/text_preferences.dart';
import 'preference_controller.dart';
import 'settings_pages.dart';

class TextSettingsPage extends StatefulWidget {
  const TextSettingsPage(this.controller, {super.key, this.models});

  final PreferenceController<TextPreferences> controller;

  /// Injected by tests.
  final TextModelStore? models;

  @override
  State<TextSettingsPage> createState() => _TextSettingsPageState();
}

class _TextSettingsPageState extends State<TextSettingsPage> {
  late final _store = widget.models ?? TextModelStore();

  /// Null until the model folder was read.
  Set<TextModel>? _installed;
  TextModel? _downloading;
  double _progress = 0;
  StreamSubscription<double>? _download;
  bool _canceling = false;
  bool _removing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _download?.cancel().ignore();
    super.dispose();
  }

  Future<void> _refresh() async {
    final installed = await _store.installed();
    if (mounted) setState(() => _installed = installed);
  }

  void _fail(Object error) {
    if (!mounted) return;
    setState(() => _error = error is StateError ? error.message : '$error');
  }

  void _startDownload(TextModel model, ModelSource source) {
    setState(() {
      _error = null;
      _progress = 0;
      _downloading = model;
    });
    _download = _store
        .download(model, source)
        .listen(
          (progress) => setState(() => _progress = progress),
          onError: (Object error) {
            _fail(error);
            unawaited(_endDownload());
          },
          onDone: () async {
            await _endDownload();
            if (mounted && !_hasSelected) _select(model);
          },
          cancelOnError: true,
        );
  }

  Future<void> _cancelDownload() async {
    setState(() => _canceling = true);
    try {
      await _download?.cancel();
    } catch (error) {
      _fail(error);
    }
    await _endDownload();
  }

  Future<void> _endDownload() async {
    _download = null;
    await _refresh();
    if (!mounted) return;
    setState(() {
      _downloading = null;
      _canceling = false;
    });
  }

  Future<void> _remove(TextModel model) async {
    setState(() {
      _error = null;
      _removing = true;
    });
    try {
      await _store.remove(model);
    } catch (error) {
      _fail(error);
    }
    await _refresh();
    if (!mounted) return;
    setState(() => _removing = false);
    if (widget.controller.value?.model != model || _hasSelected) return;
    const replacements = [TextModel.small, TextModel.tiny, TextModel.medium];
    final next = replacements.where(_installed!.contains).firstOrNull;
    if (next != null) _select(next);
  }

  bool get _hasSelected =>
      _installed?.contains(widget.controller.value?.model) ?? false;

  // shortcut: dropped while another save is in flight; the capture then
  // downloads the selected model. Queue it if that ever matters.
  void _select(TextModel model) {
    if (widget.controller.value case final preferences?) {
      unawaited(
        widget.controller.write(_with(preferences, 'model', model.name)),
      );
    }
  }

  Future<void> _openFolder() async {
    setState(() => _error = null);
    try {
      final path = (await _store.directory.create(recursive: true)).path;
      final result = await Process.run('xdg-open', [path]);
      if (result.exitCode != 0) {
        throw StateError('Could not open $path. ${result.stderr}'.trim());
      }
    } catch (error) {
      _fail(error);
    }
  }

  static TextPreferences _with(
    TextPreferences preferences,
    String key,
    Object value,
  ) => TextPreferences.fromJson({...preferences.toJson(), key: value});

  @override
  Widget build(BuildContext context) => PreferencePage(
    controller: widget.controller,
    builder: (preferences, write) {
      ValueChanged<T>? save<T>(String key, Object Function(T value) encode) =>
          write == null
          ? null
          : (value) => write(_with(preferences, key, encode(value)));
      ValueChanged<T>? choose<T extends Enum>(String key) =>
          save<T>(key, (value) => value.name);
      final installed = _installed ?? const {};
      return [
        SettingsGroup(
          title: 'Result',
          children: [
            SettingRow(
              id: 'text-action',
              label: const SettingLabel('After recognition'),
              control: SettingsChoice<TextAction>(
                label: 'After recognition',
                choices: const {
                  .copyAndShow: 'Copy and show result',
                  .copyOnly: 'Copy only',
                  .openOnly: 'Open panel without copying',
                },
                selected: preferences.action,
                onSelected: choose('action'),
              ),
            ),
            SettingRow(
              id: 'text-layout',
              label: const SettingLabel(
                'Text layout',
                description:
                    'Auto uses Code for monospaced text and Lines otherwise',
              ),
              control: SettingsChoice<TextLayout?>(
                label: 'Text layout',
                choices: {
                  null: 'Auto',
                  for (final layout in TextLayout.values) layout: layout.label,
                },
                selected: preferences.layout,
                onSelected: save('layout', (value) => value?.name ?? 'auto'),
              ),
            ),
            SettingRow(
              id: 'text-restore-symbols',
              label: const SettingLabel(
                'Restore code symbols',
                description:
                    'Turn ligatures and full-width punctuation back into '
                    'ASCII in Code layout',
              ),
              control: Switch(
                value: preferences.restoreSymbols,
                onChanged: save('restoreSymbols', (value) => value),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Right-click tools',
          children: [
            SettingRow(
              id: 'text-default-tool',
              label: const SettingLabel(
                'Default tool',
                description:
                    'Runs on Enter and on right-click without dragging',
              ),
              control: SettingsSegmentedButton<SelectionTool>.choices(
                choices: const {
                  .extractText: 'Extract text',
                  .scanQr: 'Scan QR',
                },
                selected: preferences.defaultTool,
                onSelected: choose('defaultTool'),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Models',
          trailing: TextButton(
            onPressed: () => unawaited(_openFolder()),
            child: const Text('Open folder'),
          ),
          children: [
            SettingRow(
              id: 'text-model',
              label: const SettingLabel(
                'Model',
                description: 'Used for every recognition',
              ),
              control: SettingsChoice<TextModel>(
                label: 'Model',
                choices: {
                  for (final model in TextModel.values)
                    if (model == preferences.model || installed.contains(model))
                      model: model.label,
                },
                selected: preferences.model,
                onSelected: choose('model'),
              ),
            ),
            for (final model in TextModel.values)
              SettingRow(
                id: 'text-model-${model.name}',
                label: SettingLabel(
                  '${model.label} · ${model.product}',
                  description: [
                    model.size,
                    model.languages,
                    if (installed.contains(model)) 'Installed',
                  ].join(' · '),
                ),
                control: model == _downloading
                    ? _DownloadProgress(
                        model: model,
                        progress: _progress,
                        onCancel: _canceling ? null : _cancelDownload,
                      )
                    : installed.contains(model)
                    ? SettingsButton(
                        label: 'Remove',
                        onPressed: write == null || _removing
                            ? null
                            : () => unawaited(_remove(model)),
                      )
                    : SettingsButton(
                        label: 'Download',
                        onPressed:
                            _installed == null ||
                                _downloading != null ||
                                _removing
                            ? null
                            : () => _startDownload(model, preferences.source),
                      ),
              ),
            SettingRow(
              id: 'text-source',
              label: const SettingLabel(
                'Download source',
                description:
                    'Switches to the other source when one is unreachable',
              ),
              control: SettingsSegmentedButton<ModelSource>.choices(
                choices: {
                  for (final source in ModelSource.values) source: source.label,
                },
                selected: preferences.source,
                onSelected: choose('source'),
              ),
            ),
          ],
        ),
        if (_error case final error?)
          Padding(
            padding: const .only(top: 12),
            child: SettingsErrorCard(message: error, actionLabel: null),
          ),
      ];
    },
  );
}

class _DownloadProgress extends StatelessWidget {
  const _DownloadProgress({
    required this.model,
    required this.progress,
    required this.onCancel,
  });

  final TextModel model;
  final double progress;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(
          value: progress,
          strokeWidth: 3,
          semanticsLabel: 'Downloading ${model.label}',
        ),
      ),
      Text(
        '${(progress * 100).floor()}%',
        style: const TextStyle(fontFeatures: [.tabularFigures()]),
      ),
      SettingsButton(label: 'Cancel', onPressed: onCancel),
    ],
  );
}
