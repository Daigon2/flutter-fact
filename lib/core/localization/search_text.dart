import 'dart:math' as math;

/// Wie gut Getipptes zu einem Namen passt, das Beste zuerst.
enum SearchFit {
  /// Der ganze Name.
  whole,

  /// Der Anfang des Namens.
  start,

  /// Der Anfang anderer Wörter.
  word,

  /// Mitten im Wort, „tor“ in „Isartor“.
  inside,

  /// Nur mit einem Tippfehler.
  typo,
}

/// Ein Text, so zerlegt, dass Schreibweisen nicht zählen (P174, Abschnitt 2.2).
///
/// Umlaute stehen in zwei Formen nebeneinander, „muenchen“ und „munchen“, denn
/// beides wird getippt. Gezeigt wird immer der echte Name, nie eine der Formen.
final class SearchText {
  /// Zerlegt [text].
  factory SearchText(String text) {
    final String lower = text
        .toLowerCase()
        .replaceAllMapped(
          RegExp('([aou])\u0308'),
          (Match match) => _joined[match[1]]!,
        )
        .replaceAll(RegExp("[\u0300-\u036f'’‘`´]"), '');
    return SearchText._(
      _wordsOf(lower.replaceAllMapped(_umlaut, (Match m) => _long[m[0]]!)),
      _wordsOf(lower),
    );
  }

  const SearchText._(this._longWords, this._shortWords);

  /// Mit ae, oe und ue.
  final List<String> _longWords;

  /// Mit a, o und u.
  final List<String> _shortWords;

  /// Ob kein Buchstabe und keine Ziffer darin steht.
  bool get isEmpty => _shortWords.isEmpty;

  /// Wie gut dieser getippte Text zu [name] passt, `null`, wenn gar nicht.
  SearchFit? fitOf(SearchText name) {
    if (isEmpty) {
      return null;
    }
    final SearchFit? long = _fit(_longWords, name._longWords);
    final SearchFit? short = _fit(_shortWords, name._shortWords);
    if (long == null || short == null) {
      return long ?? short;
    }
    return long.index < short.index ? long : short;
  }

  SearchFit? _fit(List<String> typed, List<String> name) {
    final String typedJoined = typed.join();
    final String nameJoined = name.join();
    if (typedJoined == nameJoined) {
      return SearchFit.whole;
    }
    if (nameJoined.startsWith(typedJoined)) {
      return SearchFit.start;
    }
    SearchFit worst = SearchFit.word;
    for (final (int index, String word) in typed.indexed) {
      // Die kurze Form zählt: „Köln“ hat vier Zeichen, nicht fünf.
      final int length = _shortWords[index].length;
      final SearchFit? fit = _wordFit(word, length, name);
      if (fit == null) {
        return null;
      }
      if (fit.index > worst.index) {
        worst = fit;
      }
    }
    return worst;
  }

  static SearchFit? _wordFit(String typed, int length, List<String> name) {
    final Iterable<String> words = name.expand(_alsoWritten);
    if (words.any((String word) => word.startsWith(typed))) {
      return SearchFit.word;
    }
    if (length >= 3 && words.any((String word) => word.contains(typed))) {
      return SearchFit.inside;
    }
    final int allowed = length >= 9
        ? 2
        : length >= 5
        ? 1
        : 0;
    if (allowed > 0 &&
        words.any((String word) => _isClose(typed, word, allowed))) {
      return SearchFit.typo;
    }
    return null;
  }

  static Iterable<String> _alsoWritten(String word) => switch (word) {
    'st' || 'sankt' => const <String>['st', 'sankt'],
    _ => <String>[word],
  };

  /// Ob [typed] mit höchstens [allowed] Fehlern der Anfang von [word] ist.
  /// Zwei vertauschte Nachbarn sind ein Fehler. Der erste Buchstabe muss
  /// stimmen, sonst wird aus Hamberg Bamberg.
  static bool _isClose(String typed, String word, int allowed) {
    if (typed[0] != word[0] || word.length < typed.length - allowed) {
      return false;
    }
    final int width = math.min(word.length, typed.length + allowed);
    List<int> beforeLast = const <int>[];
    List<int> last = List<int>.generate(width + 1, (int column) => column);
    for (int row = 1; row <= typed.length; row++) {
      final List<int> now = List<int>.filled(width + 1, row);
      for (int column = 1; column <= width; column++) {
        final bool isSame = typed[row - 1] == word[column - 1];
        int cost = math.min(
          math.min(last[column], now[column - 1]) + 1,
          last[column - 1] + (isSame ? 0 : 1),
        );
        if (row > 1 &&
            column > 1 &&
            typed[row - 1] == word[column - 2] &&
            typed[row - 2] == word[column - 1]) {
          cost = math.min(cost, beforeLast[column - 2] + 1);
        }
        now[column] = cost;
      }
      beforeLast = last;
      last = now;
    }
    return last.reduce(math.min) <= allowed;
  }

  static List<String> _wordsOf(String lower) => lower
      .replaceAllMapped(_accented, (Match match) => _plain[match[0]]!)
      .split(_gap)
      .where((String word) => word.isNotEmpty)
      .toList();

  static final RegExp _gap = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  static final RegExp _umlaut = RegExp('[äöü]');

  static const Map<String, String> _joined = <String, String>{
    'a': 'ä',
    'o': 'ö',
    'u': 'ü',
  };

  static const Map<String, String> _long = <String, String>{
    'ä': 'ae',
    'ö': 'oe',
    'ü': 'ue',
  };

  static final Map<String, String> _plain = <String, String>{
    for (final MapEntry<String, String> entry in const <String, String>{
      'a': 'äàáâãåą',
      'ae': 'æ',
      'c': 'çćč',
      'd': 'ďđ',
      'e': 'èéêëęě',
      'i': 'ìíîï',
      'l': 'ł',
      'n': 'ñńň',
      'o': 'öòóôõøő',
      'oe': 'œ',
      'r': 'ř',
      's': 'śš',
      'ss': 'ß',
      't': 'ť',
      'u': 'üùúûůű',
      'y': 'ýÿ',
      'z': 'źżž',
    }.entries)
      for (final String letter in entry.value.split('')) letter: entry.key,
  };

  static final RegExp _accented = RegExp('[${_plain.keys.join()}]');
}

/// Was von [items] zu [typed] passt, das Beste zuerst, gleich gute in ihrer
/// Reihenfolge. Ein leerer Text lässt alles stehen. Geraten wird nur, wenn
/// sonst nichts passt.
List<T> searchByName<T>(
  Iterable<T> items,
  String typed, {
  required String Function(T item) nameOf,
}) {
  if (typed.trim().isEmpty) {
    return items.toList();
  }
  final SearchText text = SearchText(typed);
  final Map<SearchFit, List<T>> found = <SearchFit, List<T>>{};
  for (final T item in items) {
    final SearchFit? fit = text.fitOf(SearchText(nameOf(item)));
    if (fit != null) {
      (found[fit] ??= <T>[]).add(item);
    }
  }
  final List<T> sure = <T>[
    for (final SearchFit fit in SearchFit.values)
      if (fit != SearchFit.typo) ...?found[fit],
  ];
  return sure.isEmpty ? found[SearchFit.typo] ?? <T>[] : sure;
}
