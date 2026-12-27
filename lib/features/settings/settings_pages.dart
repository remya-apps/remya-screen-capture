import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
import '../color_picker/color_data.dart';
import '../recording/recording_backend.dart';
import '../screenshot/screenshot_name.dart';
import 'preference_controller.dart';

class StartupSettingsPage extends StatelessWidget {
  const StartupSettingsPage(this.controller, {super.key});

  final PreferenceController<bool> controller;

  @override
  Widget build(BuildContext context) => PreferencePage(
    controller: controller,
    builder: (resident, write) => [
      SettingsSurface(
        padding: .zero,
        child: settingsRows([
          SettingRow(
            id: 'resident-startup',
            label: SettingLabel(
              l10n.startupMode,
              description: l10n.fastStartupKeepsScreenCaptureReadyIn,
            ),
            control: SettingsSegmentedButton<bool>.choices(
              choices: {false: l10n.onDemand, true: l10n.fastStartup},
              selected: resident,
              onSelected: write,
            ),
          ),
        ]),
      ),
    ],
  );
}

class RecordingSettingsPage extends StatelessWidget {
  const RecordingSettingsPage(
    this.controller, {
    super.key,
    this.microphones = listMicrophones,
  });

  final PreferenceController<RecordingOptions> controller;
  final Future<Map<String, String>> Function() microphones;

  @override
  Widget build(BuildContext context) => PreferencePage(
    controller: controller,
    builder: (options, write) => [
      SettingsSurface(
        padding: .zero,
        child: settingsRows([
          _Switch(
            title: l10n.systemAudio2,
            subtitle: l10n.recordTheDefaultOutputDevice,
            value: options.systemAudio,
            onChanged: write == null
                ? null
                : (value) => write(options.copyWith(systemAudio: value)),
          ),
          _Switch(
            title: l10n.microphone,
            subtitle: l10n.recordAnInputDevice,
            value: options.microphone,
            onChanged: write == null
                ? null
                : (value) => write(options.copyWith(microphone: value)),
          ),
          _MicrophoneDevice(
            load: microphones,
            selected: options.microphoneDevice,
            onSelected: write == null
                ? null
                : (value) => write(options.copyWith(microphoneDevice: value)),
          ),
          _Switch(
            title: l10n.cursor,
            subtitle: l10n.showThePointerInRecordings,
            value: options.cursor,
            onChanged: write == null
                ? null
                : (value) => write(options.copyWith(cursor: value)),
          ),
        ]),
      ),
    ],
  );
}

class ColorPickerSettingsPage extends StatelessWidget {
  const ColorPickerSettingsPage(this.controller, {super.key});

  final PreferenceController<ColorPickerPreferences> controller;

  @override
  Widget build(BuildContext context) => PreferencePage(
    controller: controller,
    builder: (preferences, write) {
      ColorPickerPreferences change({
        ColorPickAction? action,
        ColorFormat? defaultFormat,
        bool? uppercase,
        List<ColorFormat>? formats,
        int? historySize,
      }) => ColorPickerPreferences(
        action: action ?? preferences.action,
        defaultFormat: defaultFormat ?? preferences.defaultFormat,
        uppercase: uppercase ?? preferences.uppercase,
        formats: formats ?? preferences.formats,
        historySize: historySize ?? preferences.historySize,
      );
      final enabled = preferences.formats;
      return [
        SettingsGroup(
          title: l10n.picking,
          children: [
            _Row(
              title: l10n.afterPicking,
              trailing: SettingsChoice<ColorPickAction>(
                label: l10n.afterPicking,
                choices: {
                  ColorPickAction.copyAndOpen: l10n.copyAndOpenPanel,
                  ColorPickAction.copyOnly: l10n.copyOnly,
                  ColorPickAction.openOnly: l10n.openPanelWithoutCopying,
                },
                selected: preferences.action,
                onSelected: write == null
                    ? null
                    : (value) => write(change(action: value)),
              ),
            ),
            _Row(
              title: l10n.defaultCopyFormat,
              trailing: SettingsChoice<ColorFormat>(
                label: l10n.defaultCopyFormat,
                choices: {for (final format in enabled) format: format.label},
                selected: preferences.defaultFormat,
                onSelected: write == null
                    ? null
                    : (value) => write(change(defaultFormat: value)),
              ),
            ),
            if (enabled.contains(ColorFormat.hex))
              _Row(
                title: l10n.hexCase,
                trailing: SettingsChoice<bool>(
                  label: l10n.hexCase,
                  choices: {true: l10n.upper, false: l10n.lower},
                  selected: preferences.uppercase,
                  onSelected: write == null
                      ? null
                      : (value) => write(change(uppercase: value)),
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: l10n.history,
          children: [
            SettingsSliderTile(
              title: l10n.historySize,
              detail: preferences.historySize == 0
                  ? l10n.pickedColorsAreNotKept
                  : l10n.keepLastColors(count: preferences.historySize),
              value: preferences.historySize,
              min: 0,
              max: 128,
              suffix: '',
              onChanged: write == null
                  ? null
                  : (value) => write(change(historySize: value)),
            ),
          ],
        ),
        SettingsGroup(
          title: l10n.visibleFormats,
          children: [
            for (final format in [
              ...enabled,
              ...ColorFormat.values.where(
                (format) => !enabled.contains(format),
              ),
            ])
              _FormatRow(
                format: format,
                enabled: enabled,
                onChanged: write == null
                    ? null
                    : (formats) => write(change(formats: formats)),
              ),
          ],
        ),
      ];
    },
  );
}

/// Shows the watched value, its loading state and any remyad error.
class PreferencePage<T> extends StatelessWidget {
  const PreferencePage({
    super.key,
    required this.controller,
    required this.builder,
  });

  final PreferenceController<T> controller;

  /// `write` is null while a save is in progress.
  final List<Widget> Function(T value, ValueChanged<T>? write) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final value = controller.value;
      final error = controller.error;
      return Column(
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          if (error != null)
            SettingsErrorCard(
              message: describePreferenceError(error),
              onRetry: controller.saving ? null : controller.start,
            ),
          // The window shows the loading bar until the first value arrives.
          if (value != null)
            ...builder(value, controller.saving ? null : controller.write),
        ],
      );
    },
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.trailing});

  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) =>
      SettingRow(id: title, label: SettingLabel(title), control: trailing);
}

class _MicrophoneDevice extends StatefulWidget {
  const _MicrophoneDevice({
    required this.load,
    required this.selected,
    required this.onSelected,
  });

  final Future<Map<String, String>> Function() load;
  final String selected;
  final ValueChanged<String>? onSelected;

  @override
  State<_MicrophoneDevice> createState() => _MicrophoneDeviceState();
}

class _MicrophoneDeviceState extends State<_MicrophoneDevice> {
  Map<String, String> _devices = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final devices = await widget.load();
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = l10n.couldNotListInputDevices);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return SettingRow(
      id: 'microphone-device',
      label: SettingLabel(
        l10n.inputDevice,
        description: _error ?? l10n.usedWhenTheMicrophoneIsRecorded,
      ),
      control: SettingsChoice<String>(
        label: l10n.inputDevice,
        choices: {
          '': l10n.systemDefault,
          ..._devices,
          if (selected.isNotEmpty && !_devices.containsKey(selected))
            selected: l10n.disconnectedDevice,
        },
        selected: selected,
        onSelected: widget.onSelected,
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SettingRow(
    id: title,
    label: SettingLabel(title, description: subtitle),
    control: Switch(value: value, onChanged: onChanged),
  );
}

class _FormatRow extends StatelessWidget {
  const _FormatRow({
    required this.format,
    required this.enabled,
    required this.onChanged,
  });

  final ColorFormat format;

  /// Enabled formats in their saved order.
  final List<ColorFormat> enabled;
  final ValueChanged<List<ColorFormat>>? onChanged;

  void _move(int offset) {
    final formats = [...enabled];
    final index = formats.indexOf(format);
    formats.insert(index + offset, formats.removeAt(index));
    onChanged?.call(formats);
  }

  @override
  Widget build(BuildContext context) {
    final index = enabled.indexOf(format);
    final shown = index >= 0;
    final change = onChanged;
    return SettingRow(
      id: 'format-${format.name}',
      label: SettingLabel(
        format.label,
        description: shown ? null : l10n.hiddenFromTheColorPanel,
      ),
      control: Row(
        mainAxisSize: .min,
        children: [
          if (shown) ...[
            IconButton(
              tooltip: l10n.moveFormatUp(format: format.label),
              onPressed: change == null || index == 0 ? null : () => _move(-1),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
            IconButton(
              tooltip: l10n.moveFormatDown(format: format.label),
              onPressed: change == null || index == enabled.length - 1
                  ? null
                  : () => _move(1),
              icon: const Icon(Icons.arrow_downward_rounded),
            ),
            const SizedBox(width: 8),
          ],
          Switch(
            value: shown,
            // At least one format must stay visible.
            onChanged: change == null || shown && enabled.length == 1
                ? null
                : (value) => change(
                    value
                        ? [...enabled, format]
                        : [...enabled.where((other) => other != format)],
                  ),
          ),
        ],
      ),
    );
  }
}

class ScreenshotSettingsPage extends StatelessWidget {
  const ScreenshotSettingsPage(this.controller, {super.key});

  final PreferenceController<String> controller;

  @override
  Widget build(BuildContext context) => PreferencePage(
    controller: controller,
    builder: (template, write) => [
      SettingsSurface(
        padding: .zero,
        child: settingsRows([
          SettingRow(
            id: 'file-name',
            label: SettingLabel(
              l10n.fileName,
              description: screenshotFileName(
                template,
                DateTime.now(),
                width: 1920,
                height: 1080,
              ),
            ),
            control: SettingsButton(
              label: template,
              icon: const Icon(Icons.edit_rounded),
              onPressed: write == null
                  ? null
                  : () async {
                      final next = await showDialog<String>(
                        context: context,
                        builder: (_) => _FileNameDialog(template),
                      );
                      if (next != null && next != template) write(next);
                    },
            ),
          ),
        ]),
      ),
    ],
  );
}

class _FileNameDialog extends StatefulWidget {
  const _FileNameDialog(this.initial);

  final String initial;

  @override
  State<_FileNameDialog> createState() => _FileNameDialogState();
}

class _FileNameDialogState extends State<_FileNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _insert(String variable) {
    final value = _controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _controller.value = value.replaced(selection, variable);
  }

  void _submit() {
    if (fileNameTemplateError(_controller.text) == null) {
      Navigator.pop(context, _controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final template = _controller.text;
      final error = fileNameTemplateError(template);
      return AlertDialog(
        title: Text(l10n.screenshotFileName),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.template,
                  errorText: error,
                  helperText: error == null
                      ? screenshotFileName(
                          template,
                          DateTime.now(),
                          width: 1920,
                          height: 1080,
                        )
                      : null,
                ),
                onSubmitted: (_) => _submit(),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final MapEntry(key: variable, value: description)
                      in fileNameVariables.entries)
                    Tooltip(
                      message: description,
                      child: ActionChip(
                        label: Text(variable),
                        onPressed: () => _insert(variable),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _controller.text = defaultFileNameTemplate,
            child: Text(l10n.reset),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: error == null ? _submit : null,
            child: Text(l10n.save),
          ),
        ],
      );
    },
  );
}
