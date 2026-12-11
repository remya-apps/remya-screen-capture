import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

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
            label: const SettingLabel(
              'Startup mode',
              description:
                  'Fast startup keeps Screen Capture ready in the background.',
            ),
            control: SettingsSegmentedButton<bool>.choices(
              choices: const {false: 'On demand', true: 'Fast startup'},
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
            title: 'System audio',
            subtitle: 'Record the default output device',
            value: options.systemAudio,
            onChanged: write == null
                ? null
                : (value) => write(options.copyWith(systemAudio: value)),
          ),
          _Switch(
            title: 'Microphone',
            subtitle: 'Record an input device',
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
            title: 'Cursor',
            subtitle: 'Show the pointer in recordings',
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
          title: 'Picking',
          children: [
            _Row(
              title: 'After picking',
              trailing: SettingsChoice<ColorPickAction>(
                label: 'After picking',
                choices: const {
                  ColorPickAction.copyAndOpen: 'Copy and open panel',
                  ColorPickAction.copyOnly: 'Copy only',
                  ColorPickAction.openOnly: 'Open panel without copying',
                },
                selected: preferences.action,
                onSelected: write == null
                    ? null
                    : (value) => write(change(action: value)),
              ),
            ),
            _Row(
              title: 'Default copy format',
              trailing: SettingsChoice<ColorFormat>(
                label: 'Default copy format',
                choices: {for (final format in enabled) format: format.label},
                selected: preferences.defaultFormat,
                onSelected: write == null
                    ? null
                    : (value) => write(change(defaultFormat: value)),
              ),
            ),
            if (enabled.contains(ColorFormat.hex))
              _Row(
                title: 'HEX case',
                trailing: SettingsChoice<bool>(
                  label: 'HEX case',
                  choices: const {true: 'Upper', false: 'Lower'},
                  selected: preferences.uppercase,
                  onSelected: write == null
                      ? null
                      : (value) => write(change(uppercase: value)),
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: 'History',
          children: [
            SettingsSliderTile(
              title: 'History size',
              detail: preferences.historySize == 0
                  ? 'Picked colors are not kept'
                  : 'Keep the last ${preferences.historySize} colors',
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
          title: 'Visible formats',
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
      if (mounted) setState(() => _error = 'Could not list input devices.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return SettingRow(
      id: 'microphone-device',
      label: SettingLabel(
        'Input device',
        description: _error ?? 'Used when the microphone is recorded',
      ),
      control: SettingsChoice<String>(
        label: 'Input device',
        choices: {
          '': 'System default',
          ..._devices,
          if (selected.isNotEmpty && !_devices.containsKey(selected))
            selected: 'Disconnected device',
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
        description: shown ? null : 'Hidden from the color panel',
      ),
      control: Row(
        mainAxisSize: .min,
        children: [
          if (shown) ...[
            IconButton(
              tooltip: 'Move ${format.label} up',
              onPressed: change == null || index == 0 ? null : () => _move(-1),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
            IconButton(
              tooltip: 'Move ${format.label} down',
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
              'File name',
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
        title: const Text('Screenshot file name'),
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
                  labelText: 'Template',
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
            child: const Text('Reset'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: error == null ? _submit : null,
            child: const Text('Save'),
          ),
        ],
      );
    },
  );
}
