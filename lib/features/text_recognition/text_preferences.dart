import 'package:remya_client/remya_client.dart';

import 'text_layout.dart';
import 'text_models.dart';

enum TextAction { copyAndShow, copyOnly, openOnly }

const textPreferencesKey = 'text-recognition';

class TextPreferences {
  const TextPreferences({
    this.action = .copyAndShow,
    this.layout,
    this.restoreSymbols = true,
    this.model = .small,
    this.source = .huggingFace,
  });

  final TextAction action;

  /// Null picks the layout from the recognized text.
  final TextLayout? layout;
  final bool restoreSymbols;
  final TextModel model;
  final ModelSource source;

  static TextPreferences fromJson(Object? json) {
    if (json case {
      'action': final String action,
      'layout': final String layout,
      'restoreSymbols': final bool restoreSymbols,
      'model': final String model,
      'source': final String source,
    }) {
      try {
        return TextPreferences(
          action: TextAction.values.byName(action),
          layout: layout == 'auto' ? null : TextLayout.values.byName(layout),
          restoreSymbols: restoreSymbols,
          model: TextModel.values.byName(model),
          source: ModelSource.values.byName(source),
        );
      } on ArgumentError {
        // Reported below.
      }
    }
    throw const FormatException(
      'Invalid text recognition preferences from Remy\'a Core.',
    );
  }

  Map<String, Object> toJson() => {
    'action': action.name,
    'layout': layout?.name ?? 'auto',
    'restoreSymbols': restoreSymbols,
    'model': model.name,
    'source': source.name,
  };

  static Future<TextPreferences> read() async {
    final preferences = AppPreferences('remya-screen-capture');
    try {
      final reply = await preferences.get(textPreferencesKey);
      return fromJson(reply['value']);
    } finally {
      await preferences.close();
    }
  }
}
