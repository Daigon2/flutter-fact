/// Der Name, unter dem jemand in einer Runde mitspielt
/// (`nv1-rallye-faelle.md` 1.7).
library;

import 'package:fact_app/features/rally/domain/round_rules.dart';

/// Was an einem Namen nicht geht, bevor der Server ihn sieht.
enum RoundNameProblem {
  /// Nichts eingegeben.
  empty,

  /// Zu lang.
  tooLong,

  /// Kein Buchstabe und keine Ziffer.
  noLetterOrDigit,

  /// Unsichtbare Zeichen, Steuerzeichen oder gestapelte Akzente.
  hiddenCharacter,
}

/// Die Regeln, die jeder kennen darf. Die Liste verbotener Wörter kennt nur der
/// Server, ein hier erlaubter Name kann dort also noch durchfallen.
abstract final class RoundName {
  static final RegExp _spaces = RegExp(r'\p{Zs}+', unicode: true);
  static final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

  // Steuerzeichen, Zeichen ohne Breite, Umkehrungen der Schreibrichtung,
  // Zeilentrenner, die leer aussehenden Hangul-Füller und mehr als zwei
  // Akzente übereinander.
  static final RegExp _hidden = RegExp(
    r'[\p{Cc}\p{Cf}\p{Zl}\p{Zp}\u115F\u1160\u3164\uFFA0]|\p{M}{3,}',
    unicode: true,
  );

  // Der Verbinder ohne Breite gehört zu Emoji wie der Astronautin. Erlaubt ist
  // er nur zwischen zwei Emoji.
  static final RegExp _emojiJoiner = RegExp(
    r'(?<=\p{Extended_Pictographic}[\uFE0F\u{1F3FB}-\u{1F3FF}]?)'
    r'\u200D(?=\p{Extended_Pictographic})',
    unicode: true,
  );

  /// Kürzt vorn und hinten und fasst Leerzeichen zusammen.
  static String clean(String input) => input.replaceAll(_spaces, ' ').trim();

  /// Was an [input] nicht geht, oder `null`. Titel und Teamnamen folgen denselben
  /// Regeln mit eigener [maxLength].
  static RoundNameProblem? problemOf(
    String input, {
    int maxLength = RoundRules.maxNameLength,
  }) {
    if (input.replaceAll(_emojiJoiner, '').contains(_hidden)) {
      return RoundNameProblem.hiddenCharacter;
    }
    final String name = clean(input);
    if (name.isEmpty) {
      return RoundNameProblem.empty;
    }
    if (name.runes.length > maxLength) {
      return RoundNameProblem.tooLong;
    }
    if (!name.contains(_letterOrDigit)) {
      return RoundNameProblem.noLetterOrDigit;
    }
    return null;
  }
}
