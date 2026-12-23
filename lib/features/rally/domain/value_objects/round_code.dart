/// Der Code, mit dem man einer Runde beitritt.
library;

/// Fünf Zeichen aus 32, ohne die verwechselbaren I, O, 0 und 1.
final class RoundCode {
  /// Ein Code, wie ihn der Server nennt. Eingaben gehen durch [read].
  const RoundCode(this.value);

  /// Die erlaubten Zeichen.
  static const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// So viele Zeichen hat ein Code.
  static const int length = 5;

  static final RegExp _separators = RegExp(r'[\s\-]+');

  /// Liest, was jemand getippt oder eingefügt hat. Kleinbuchstaben,
  /// Leerzeichen und Bindestriche stören nicht.
  ///
  /// Ein falsches Zeichen geht vor der Länge: „K7MQ0“ hat fünf Zeichen und ist
  /// trotzdem kein Code, und bei „0“ hilft kein weiteres Tippen.
  static RoundCodeReading read(String input) {
    final String text = input.replaceAll(_separators, '').toUpperCase();
    for (final int rune in text.runes) {
      final String character = String.fromCharCode(rune);
      if (!alphabet.contains(character)) {
        return RoundCodeWrongCharacter(character);
      }
    }
    if (text.length < length) {
      return const RoundCodeTooShort();
    }
    if (text.length > length) {
      return const RoundCodeTooLong();
    }
    return RoundCodeRead(RoundCode(text));
  }

  /// Die fünf Zeichen in Großbuchstaben.
  final String value;

  @override
  bool operator ==(Object other) => other is RoundCode && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// Was beim Lesen einer Eingabe herauskommt.
sealed class RoundCodeReading {
  const RoundCodeReading();
}

/// Ein Code, der so aussieht, wie Codes aussehen.
final class RoundCodeRead extends RoundCodeReading {
  /// Mit dem gelesenen [code].
  const RoundCodeRead(this.code);

  /// Der Code.
  final RoundCode code;
}

/// Es fehlen Zeichen.
final class RoundCodeTooShort extends RoundCodeReading {
  /// Erzeugt den Befund.
  const RoundCodeTooShort();
}

/// Es sind zu viele.
final class RoundCodeTooLong extends RoundCodeReading {
  /// Erzeugt den Befund.
  const RoundCodeTooLong();
}

/// Dieses Zeichen kommt in keinem Code vor.
final class RoundCodeWrongCharacter extends RoundCodeReading {
  /// Mit dem ersten falschen [character].
  const RoundCodeWrongCharacter(this.character);

  /// Das Zeichen, wie man es der Person zeigen kann.
  final String character;
}
