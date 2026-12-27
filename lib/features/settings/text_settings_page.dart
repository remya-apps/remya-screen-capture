import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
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
          title: l10n.result,
          children: [
            SettingRow(
              id: 'text-action',
              label: SettingLabel(l10n.afterRecognition),
              control: SettingsChoice<TextAction>(
                label: l10n.afterRecognition,
                choices: {
                  .copyAndShow: l10n.copyAndShowResult,
                  .copyOnly: l10n.copyOnly,
                  .openOnly: l10n.openPanelWithoutCopying,
                },
                selected: preferences.action,
                onSelected: choose('action'),
              ),
            ),
            SettingRow(
              id: 'text-layout',
              label: SettingLabel(
                l10n.textLayout,
                description: l10n.autoUsesCodeForMonospacedTextAnd,
              ),
              control: SettingsChoice<TextLayout?>(
                label: l10n.textLayout,
                choices: {
                  null: l10n.auto,
                  for (final layout in TextLayout.values) layout: layout.label,
                },
                selected: preferences.layout,
                onSelected: save('layout', (value) => value?.name ?? 'auto'),
              ),
            ),
            SettingRow(
              id: 'text-restore-symbols',
              label: SettingLabel(
                l10n.restoreCodeSymbols,
                description: l10n.turnLigaturesAndFullWidthPunctuationBack,
              ),
              control: Switch(
                value: preferences.restoreSymbols,
                onChanged: save('restoreSymbols', (value) => value),
              ),
            ),
          ],
        ),
        SettingsSection(
          title: l10n.models,
          trailing: TextButton(
            onPressed: () => unawaited(_openFolder()),
            child: Text(l10n.openFolder),
          ),
          children: [
            if (_error case final error?)
              SettingsErrorCard(message: error, actionLabel: null),
            SettingsSurface(
              padding: .zero,
              child: settingsRows([
                SettingRow(
                  id: 'text-model',
                  label: SettingLabel(
                    l10n.model,
                    description: l10n.usedForEveryRecognition,
                  ),
                  control: SettingsChoice<TextModel>(
                    label: l10n.model,
                    choices: {
                      for (final model in TextModel.values)
                        if (model == preferences.model ||
                            installed.contains(model))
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
                      '${model.label} (${model.product})',
                      description:
                          '${model.size} (${model.languages})'
                          '${installed.contains(model) ? ' (${l10n.installed})' : ''}',
                    ),
                    control: model == _downloading
                        ? _DownloadProgress(
                            model: model,
                            progress: _progress,
                            onCancel: _canceling ? null : _cancelDownload,
                          )
                        : installed.contains(model)
                        ? SettingsButton(
                            label: l10n.remove,
                            onPressed: write == null || _removing
                                ? null
                                : () => unawaited(_remove(model)),
                          )
                        : SettingsButton(
                            label: l10n.download,
                            onPressed:
                                _installed == null ||
                                    _downloading != null ||
                                    _removing
                                ? null
                                : () =>
                                      _startDownload(model, preferences.source),
                          ),
                  ),
                SettingRow(
                  id: 'text-source',
                  label: SettingLabel(
                    l10n.downloadSource,
                    description: l10n.switchesToTheOtherSourceWhenOne,
                  ),
                  control: SettingsSegmentedButton<ModelSource>.choices(
                    choices: {
                      for (final source in ModelSource.values)
                        source: source.label,
                    },
                    selected: preferences.source,
                    onSelected: choose('source'),
                  ),
                ),
              ]),
            ),
          ],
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
          semanticsLabel: l10n.downloading(label: model.label),
        ),
      ),
      Text(
        '${(progress * 100).floor()}%',
        style: const TextStyle(fontFeatures: [.tabularFigures()]),
      ),
      SettingsButton(label: l10n.cancel, onPressed: onCancel),
    ],
  );
}
