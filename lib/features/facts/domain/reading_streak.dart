/// Die Lese-Serie im Pass, `profil.streakN`, P60.
///
/// Quelle: `screen-profil.jsx:1467-1479` und dieselbe Rechnung in
/// `screen-map.jsx:912-920`. Gezählt werden Kalendertage in Ortszeit, an
/// denen mindestens eine Geschichte gelesen wurde.
///
/// ## Zwei Fehler der Quelle, hier nicht nachgebaut
///
/// 1. **Vor dem ersten Lesen des Tages zeigt die PWA 0.** `if
///    (!days.has(today)) return 0`: wer vier Tage in Folge gelesen hat, sieht
///    am fünften Morgen eine 0, obwohl der Satz darunter (`profil.streakSub`)
///    erst einen ausgelassenen Tag als Ende nennt. Hier zählt die Serie bis
///    gestern weiter, solange heute noch nicht vorbei ist.
/// 2. **Wiederlesen löscht einen Tag.** Die PWA merkt je Geschichte nur den
///    letzten Zeitpunkt (`markRead` entfernt den alten Eintrag derselben
///    Geschichte, `storage.jsx:258-262`). Liest man heute die Geschichte von
///    gestern noch einmal, fällt gestern aus der Liste, und die Serie bricht.
///    Hier werden Tage gemerkt und nicht Geschichten.
library;

/// Ein Kalendertag in Ortszeit.
final class ReadDay {
  const ReadDay._(this.year, this.month, this.day);

  /// Der Tag, auf den [moment] in Ortszeit fällt.
  factory ReadDay.of(DateTime moment) {
    final DateTime local = moment.toLocal();
    return ReadDay._(local.year, local.month, local.day);
  }

  /// Jahr.
  final int year;

  /// Monat, 1 bis 12.
  final int month;

  /// Tag im Monat.
  final int day;

  /// Der Tag davor, über Monats- und Jahreswechsel.
  ReadDay get previous {
    final DateTime before = DateTime(year, month, day - 1);
    return ReadDay._(before.year, before.month, before.day);
  }

  /// `JJJJ-MM-TT`.
  String get storageValue =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  /// Liest [value] im Format von [storageValue], `null` bei allem anderen.
  static ReadDay? fromStorage(String value) {
    final RegExpMatch? match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})$',
    ).firstMatch(value);
    if (match == null) {
      return null;
    }
    final int year = int.parse(match.group(1)!);
    final int month = int.parse(match.group(2)!);
    final int day = int.parse(match.group(3)!);
    final DateTime check = DateTime(year, month, day);
    if (check.month != month || check.day != day) {
      return null;
    }
    return ReadDay._(year, month, day);
  }

  @override
  bool operator ==(Object other) =>
      other is ReadDay &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => 'ReadDay($storageValue)';
}

/// Wie viele Tage in Folge bis heute gelesen wurde.
///
/// Ist heute noch nichts gelesen, zählt die Serie ab gestern; erst ein ganzer
/// Tag ohne Lesen setzt sie auf 0.
int readingStreak(Set<ReadDay> days, {required DateTime now}) {
  ReadDay cursor = ReadDay.of(now);
  if (!days.contains(cursor)) {
    cursor = cursor.previous;
  }
  int count = 0;
  while (days.contains(cursor)) {
    count++;
    cursor = cursor.previous;
  }
  return count;
}

/// Ablage der gelesenen Tage.
///
/// Synchron lesbar wie die übrigen Gerätespeicher: der Pass zeigt die Serie
/// beim ersten Frame.
abstract interface class ReadDaysStore {
  /// Die gemerkten Tage von [account], `null` ist der Gast.
  Set<ReadDay> read(String? account);

  /// Speichert [days] für [account]. Wirft nicht.
  Future<void> write(String? account, Set<ReadDay> days);
}

/// Flüchtige Ablage, Vorgabe für Tests.
class InMemoryReadDaysStore implements ReadDaysStore {
  /// [days] ist der Startwert des Gastes; wer angemeldet ist, übernimmt ihn.
  InMemoryReadDaysStore([Set<ReadDay> days = const <ReadDay>{}])
    : _days = <String?, Set<ReadDay>>{null: Set<ReadDay>.of(days)};

  final Map<String?, Set<ReadDay>> _days;

  @override
  Set<ReadDay> read(String? account) =>
      Set<ReadDay>.unmodifiable(_days[account] ?? const <ReadDay>{});

  @override
  Future<void> write(String? account, Set<ReadDay> days) async {
    _days[account] = Set<ReadDay>.of(days);
  }
}
