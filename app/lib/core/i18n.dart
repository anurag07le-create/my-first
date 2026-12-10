import 'package:flutter/widgets.dart';
import 'translations.dart';

/// Lightweight UI translation: the English string IS the key, and it falls back
/// to English when a translation is missing. Reads the current app locale.
String tr(BuildContext context, String en) {
  final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
  if (lang == 'en') return en;
  return (kTranslations[lang] ?? const <String, String>{})[en] ??
      (kShopTranslations[lang] ?? const <String, String>{})[en] ??
      en;
}
