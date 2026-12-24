import 'package:fact_app/core/localization/app_language.dart';

/// Eine Zahl, wie man sie in [language] schreibt (`dailyFmtNum`,
/// `daily-story.jsx:128`): Tausender mit Punkt auf Deutsch, mit Komma auf
/// Englisch.
String numberText(num value, AppLanguage language) {
  final bool german = language == AppLanguage.de;
  final num absolute = value.abs();
  final String raw = absolute == absolute.roundToDouble()
      ? absolute.round().toString()
      : absolute.toString();
  final List<String> parts = raw.split('.');
  final String whole = parts.first;
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) {
      out.write(german ? '.' : ',');
    }
    out.write(whole[i]);
  }
  if (parts.length > 1) {
    out
      ..write(german ? ',' : '.')
      ..write(parts[1]);
  }
  return '${value < 0 ? '-' : ''}$out';
}

/// Ein Anteil: „80 %“, auf Englisch „80%“ (P121, E-560).
String percentText(int value, AppLanguage language) =>
    language == AppLanguage.de ? '$value %' : '$value%';
