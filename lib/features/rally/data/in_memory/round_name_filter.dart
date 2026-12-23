/// Die Prüfung auf verbotene Wörter, wie `private.round_name_allowed` sie
/// machen soll (`nv1-rallye-faelle.md` 1.7, E-443).
library;

/// Ein Eintrag aus `private.username_blocked_terms`.
final class BlockedTerm {
  /// Erzeugt einen Eintrag.
  const BlockedTerm(this.term, {this.isWholeWord = false});

  /// Kleinbuchstaben und Ziffern.
  final String term;

  /// Nur als eigenes Wort verboten, sonst auch mitten in einem.
  final bool isWholeWord;
}

/// Wendet eine Liste auf Namen und Codes an.
final class RoundNameFilter {
  /// Mit den verbotenen [terms].
  const RoundNameFilter(this.terms);

  /// Die Liste.
  final Iterable<BlockedTerm> terms;

  static final RegExp _separator = RegExp('[^a-z0-9]+');
  static final RegExp _digit = RegExp('[0-9]');
  static final RegExp _accent = RegExp(r'\p{M}', unicode: true);

  /// Darf jemand so heißen?
  ///
  /// Akzente fallen weg, jedes andere Zeichen trennt. Gesucht wird je Wort,
  /// nie über eine Wortgrenze, sonst fiele „Thomas Pastor“ durch. Ziffern
  /// zählen wie bei Benutzernamen auch als Buchstaben. Aufeinanderfolgende
  /// Einzelbuchstaben gelten zusammen als ein weiteres Wort.
  bool allows(String name) {
    final List<String> words = _withoutAccents(
      name.toLowerCase(),
    ).split(_separator).where((String word) => word.isNotEmpty).toList();
    final StringBuffer spelled = StringBuffer();
    final List<String> chains = <String>[];
    for (final String word in <String>[...words, '--']) {
      if (word.length == 1) {
        spelled.write(word);
      } else {
        chains.add('$spelled');
        spelled.clear();
      }
    }
    return <String>[...words, ...chains].every(_allowsWord);
  }

  bool _allowsWord(String word) {
    final Set<String> readings = <String>{
      word,
      _digitsAsLetters(word),
      word.replaceAll(_digit, ''),
    };
    return !terms.any(
      (BlockedTerm t) => readings.any(
        (String reading) =>
            t.isWholeWord ? reading == t.term : reading.contains(t.term),
      ),
    );
  }

  static String _digitsAsLetters(String word) => word
      .replaceAll('0', 'o')
      .replaceAll('1', 'i')
      .replaceAll('3', 'e')
      .replaceAll('4', 'a')
      .replaceAll('5', 's')
      .replaceAll('7', 't')
      .replaceAll('8', 'b');

  static const Map<String, String> _bases = <String, String>{
    'a': 'àáâãäåāăą',
    'c': 'çćĉċč',
    'd': 'ďđ',
    'e': 'èéêëēĕėęě',
    'g': 'ĝğġģ',
    'h': 'ĥħ',
    'i': 'ìíîïĩīĭįı',
    'j': 'ĵ',
    'k': 'ķ',
    'l': 'ĺļľŀł',
    'n': 'ñńņňŉ',
    'o': 'òóôõöøōŏő',
    'r': 'ŕŗř',
    's': 'śŝşšș',
    't': 'ţťŧț',
    'u': 'ùúûüũūŭůűų',
    'w': 'ŵ',
    'y': 'ýÿŷ',
    'z': 'źżž',
    'ss': 'ß',
  };

  static final Map<String, String> _baseOf = <String, String>{
    for (final MapEntry<String, String>(:String key, :String value)
        in _bases.entries)
      for (final String accented in value.split('')) accented: key,
  };

  static String _withoutAccents(String text) => text
      .replaceAll(_accent, '')
      .split('')
      .map((String c) => _baseOf[c] ?? c)
      .join();
}
