/// Vertrag für die beiden Merkungen des Tutorials: „schon gezeigt“ und
/// „Neuling seit“.
///
/// Entspricht drei Schlüsseln im `localStorage` der PWA: `fact_tour_shown`
/// (`storage.jsx:220-221`), `fact_device_seen` und `fact_first_launch_at`
/// (`app.jsx:80-104`, seit `178702c`). Die Regel samt Quelle steht in
/// `docs/rebuild/p33-tutorial.md`.
///
/// ## Zwei Fragen, zwei Antworten
///
/// [hasSeenTutorial] sagt, ob die Tour schon einmal durch ist. [firstLaunchAt]
/// sagt, seit wann dieses Gerät die App kennt, und nur dann, wenn es sie vor
/// diesem Zeitpunkt **nicht** kannte. Ein Bestandsgerät hat kein Datum, und
/// genau das macht es zum Nicht-Neuling, auch nach Ab- und Anmelden.
///
/// Beides ist absichtlich synchron: die Entscheidung „Overlay bauen oder
/// nicht“ fällt im Frame. `bootstrap()` lädt den Gerätespeicher vor und
/// überschreibt `tutorialStoreProvider` mit `KeyValueTutorialStore`.
abstract interface class TutorialStore {
  /// Ob das Tutorial schon einmal gezeigt und beendet wurde.
  bool hasSeenTutorial();

  /// Merkt dauerhaft, dass das Tutorial erledigt ist. Idempotent.
  ///
  /// Es gibt bewusst kein Gegenstück zum Zurücksetzen. Die PWA hat eins für
  /// „Tutorial erneut ansehen“ im Profil (`app.jsx:1297-1302`); diesen Punkt
  /// hat der Neubau noch nicht, und ein Weg ohne Aufrufer ist ein Weg, den
  /// niemand testet.
  Future<void> markTutorialSeen();

  /// Seit wann dieses Gerät als neu gilt, oder `null` für ein Bestandsgerät
  /// und für einen beendeten Neuling.
  DateTime? firstLaunchAt();

  /// Beendet den Neuling-Status dauerhaft, `factEndNewcomer` der Quelle.
  ///
  /// Gerufen, wenn ein Konto mit Fortschritt auftaucht (`app.jsx:928-933`).
  Future<void> endNewcomer();
}

/// Wie lange ein Gerät nach dem ersten Start als neu gilt.
///
/// `FACT_NEWCOMER_MS = 3 * 24 * 3600 * 1000`, `app.jsx:86`. Wer am ersten Tag
/// die App schließt, bevor die Karte steht, bekommt die Tour beim nächsten
/// Start noch.
const Duration tutorialNewcomerWindow = Duration(days: 3);

/// Ob ein Gerät mit [firstLaunchAt] um [now] noch Neuling ist.
///
/// Ohne Datum nie. Wörtlich wie `factIsNewcomer` (`app.jsx:96-101`):
/// `!!at && Date.now() - at < FACT_NEWCOMER_MS`. Eine zurückgestellte Uhr
/// ergibt eine negative Spanne und damit „Neuling“, auch das wie dort.
bool isTutorialNewcomerAt({
  required DateTime? firstLaunchAt,
  required DateTime now,
}) {
  if (firstLaunchAt == null) {
    return false;
  }
  return now.difference(firstLaunchAt) < tutorialNewcomerWindow;
}

/// Flüchtiger Speicher, Vorgabe für Tests.
///
/// **Ohne [firstLaunchAt] ist das ein Bestandsgerät**, und die Tour erscheint
/// nie. Das ist der sichere Standard für die vielen Tests, die mit dem
/// Tutorial nichts zu tun haben: vor P33 musste jeder davon die Tour
/// ausdrücklich abschalten. Wer sie sehen will, gibt ein Datum mit.
class InMemoryTutorialStore implements TutorialStore {
  /// [hasSeenTutorial] setzt eine bereits gezeigte Tour, [firstLaunchAt] macht
  /// das Gerät zum Neuling.
  InMemoryTutorialStore({this._hasSeenTutorial = false, this._firstLaunchAt});

  bool _hasSeenTutorial;
  DateTime? _firstLaunchAt;

  @override
  bool hasSeenTutorial() => _hasSeenTutorial;

  @override
  Future<void> markTutorialSeen() async {
    _hasSeenTutorial = true;
  }

  @override
  DateTime? firstLaunchAt() => _firstLaunchAt;

  @override
  Future<void> endNewcomer() async {
    _firstLaunchAt = null;
  }
}
