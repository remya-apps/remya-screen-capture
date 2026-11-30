part of 'image_editor.dart';

typedef _SystemFonts = ({
  List<String> families,
  Set<String> noLatin,

  /// The installed family behind each generic name.
  Map<String, String> generic,
});

class _FontPicker extends StatefulWidget {
  const _FontPicker({required this.selected});

  static const _genericFonts = {
    'sans-serif': 'Sans',
    'serif': 'Serif',
    'monospace': 'Monospace',
  };

  final String selected;

  static String label(String family) => _genericFonts[family] ?? family;

  @override
  State<_FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<_FontPicker> {
  late final _systemFonts = _loadSystemFonts();
  String _query = '';

  // One shell for every query: starting a process blocks the UI thread.
  static const _fontQuery = r"""
set -e
families() { fc-list "$@" --format '%{[]family{%{family}\n}}'; }
families
printf '\f'
families ':charset=41 61 7a:symbol=false'
for name in sans-serif serif monospace; do
  printf '\f'
  fc-match --format '%{family[0]}' "$name"
done
""";

  Future<_SystemFonts> _loadSystemFonts() async {
    final result = await runCommand('sh', [
      '-c',
      _fontQuery,
    ], timeout: const Duration(seconds: 5));
    if (result.exitCode != 0) throw StateError('fc-list failed');
    final [all, latin, sans, serif, mono] = [
      for (final section in (result.stdout as String).split('\f'))
        {
          for (final line in section.split('\n'))
            if (line.trim().isNotEmpty) line.trim(),
        },
    ];
    return (
      families: all.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
      noLatin: all.difference(latin),
      generic: {
        'sans-serif': ?sans.firstOrNull,
        'serif': ?serif.firstOrNull,
        'monospace': ?mono.firstOrNull,
      },
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Font'),
    content: SizedBox(
      width: 380,
      height: 380,
      child: Column(
        spacing: 8,
        children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Search fonts'),
            onChanged: (value) => setState(() {
              _query = value.trim().toLowerCase();
            }),
          ),
          Expanded(
            child: FutureBuilder<_SystemFonts>(
              future: _systemFonts,
              builder: (context, snapshot) {
                if (snapshot.connectionState != .done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final fonts = snapshot.data;
                final options =
                    {
                      widget.selected,
                      ..._FontPicker._genericFonts.keys,
                      ...?fonts?.families,
                    }.where((family) {
                      return _FontPicker.label(family)
                          .toLowerCase()
                          .contains(_query);
                    }).toList();
                if (options.isEmpty && !snapshot.hasError) {
                  return const Center(child: Text('No matching fonts'));
                }
                return ListView.builder(
                  // A fixed extent lets long jumps skip the rows in between.
                  itemExtent: 48,
                  itemCount: options.length + (snapshot.hasError ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == options.length) {
                      return const ListTile(
                        title: Text('System fonts could not be loaded'),
                      );
                    }
                    final family = options[index];
                    return _FontRow(
                      key: ValueKey(family),
                      family: family,
                      preview: fonts?.generic[family] ?? family,
                      latin: !(fonts?.noLatin.contains(family) ?? false),
                      selected: family == widget.selected,
                      onTap: () => Navigator.pop(context, family),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}

/// A family name drawn in its own typeface. Loading a typeface blocks the UI
/// thread for several ms, so rows start in the app font and load one per frame;
/// rows that scroll away first are never loaded.
class _FontRow extends StatefulWidget {
  const _FontRow({
    super.key,
    required this.family,
    required this.preview,
    required this.latin,
    required this.selected,
    required this.onTap,
  });

  final String family;

  /// The family to draw with; the engine is slow to resolve generic names.
  final String preview;

  /// Whether the family can draw its own name.
  final bool latin;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FontRow> createState() => _FontRowState();
}

class _FontRowState extends State<_FontRow> {
  // The engine keeps loaded typefaces for the process lifetime.
  static final _loaded = <String>{};
  static final _queue = <_FontRowState>[];
  static bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    if (!widget.latin || _loaded.contains(widget.preview)) return;
    _queue.add(this);
    _schedule();
  }

  @override
  void dispose() {
    _queue.remove(this);
    super.dispose();
  }

  static void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (_queue.isEmpty) return;
      final row = _queue.removeAt(0);
      _loaded.add(row.widget.preview);
      row.setState(() {});
      if (_queue.isNotEmpty) _schedule();
    });
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _loaded.contains(widget.preview);
    final preview = loaded
        ? TextStyle(
            fontFamily: widget.preview,
            fontSize: 16,
            // The engine resolves every fallback again for each new family,
            // which made a row ten times slower with the theme's list.
            fontFamilyFallback: const [],
          )
        : null;
    // Keeps rows aligned whatever the line metrics of the previewed font.
    const strut = StrutStyle(fontSize: 16, forceStrutHeight: true);
    return ListTile(
      title: Text(
        _FontPicker.label(widget.family),
        maxLines: 1,
        overflow: .ellipsis,
        style: widget.latin ? preview : null,
        strutStyle: strut,
      ),
      trailing: widget.latin ? null : const Text('No Latin letters'),
      selected: widget.selected,
      onTap: widget.onTap,
    );
  }
}
