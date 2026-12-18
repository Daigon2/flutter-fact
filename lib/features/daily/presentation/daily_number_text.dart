/// Eine Zahl wie `toLocaleString` in `dailyFmtNum` (`daily-story.jsx:128`):
/// Tausender mit Punkt auf Deutsch, mit Komma auf Englisch.
String dailyNumberText(num value, String languageCode) {
  final bool german = languageCode == 'de';
  final String group = german ? '.' : ',';
  final String decimal = german ? ',' : '.';
  final bool negative = value < 0;
  final num absolute = value.abs();
  final String raw = absolute == absolute.roundToDouble()
      ? absolute.round().toString()
      : absolute.toString();
  final List<String> parts = raw.split('.');
  final String whole = parts.first;
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) {
      out.write(group);
    }
    out.write(whole[i]);
  }
  if (parts.length > 1) {
    out
      ..write(decimal)
      ..write(parts[1]);
  }
  return '${negative ? '-' : ''}$out';
}
