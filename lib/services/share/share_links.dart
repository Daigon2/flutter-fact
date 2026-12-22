/// Die Adressen, die die App teilt (P94, J49, J71).
///
/// ## Die Form ist ein Versprechen
///
/// Ein geteilter Link steht danach in fremden Chats und lässt sich nie mehr
/// zurückholen. Deshalb ist die Form schlicht und fest:
///
/// * `https://www.fact-guide.com/fact/<Kennung>`, die Zahl aus `facts.id`.
/// * `https://www.fact-guide.com/daily/<Kennung>`, die UUID aus
///   `daily_stories.id`, über alle Fassungen einer Geschichte dieselbe.
///
/// Englische Pfadwörter, weil derselbe Link in jeder Sprache geteilt wird und
/// die Website die Sprache selbst wählt. Zwei feste Präfixe, weil App-Links
/// später (J49, Möglichkeit 2) genau solche Pfadmuster brauchen.
///
/// ## Was nie hineinkommt
///
/// Keine Nutzerkennung, keine Sprache, kein Werbe-Parameter, kein Fragment.
/// Der Link sagt, **was** geteilt wird, nie **wer** teilt. Beide Kennungen
/// sind Inhaltskennungen, die die App ohnehin von öffentlichen Abfragen
/// bekommt.
///
/// Die Website liefert diese Seiten noch nicht aus (J80 in
/// `docs/rebuild/fragen.md`).
library;

/// Die eigene Website, J71.
const String shareHost = 'www.fact-guide.com';

/// Der Link auf einen Fakt.
///
/// [factId] ist `facts.id` und immer positiv; eine andere Zahl ist ein
/// Programmfehler und kein Link.
Uri factShareUri(int factId) {
  if (factId <= 0) {
    throw ArgumentError.value(factId, 'factId', 'muss positiv sein');
  }
  return Uri(
    scheme: 'https',
    host: shareHost,
    pathSegments: <String>['fact', '$factId'],
  );
}

/// Der Link auf eine Geschichte des Tages.
///
/// [storyId] ist `daily_stories.id`. Über `pathSegments` gebaut und nicht
/// zusammengeklebt: käme vom Server je ein `/`, `?` oder `#`, bliebe es im
/// eigenen Pfadstück.
Uri dailyShareUri(String storyId) {
  if (storyId.trim().isEmpty) {
    throw ArgumentError.value(storyId, 'storyId', 'darf nicht leer sein');
  }
  return Uri(
    scheme: 'https',
    host: shareHost,
    pathSegments: <String>['daily', storyId],
  );
}
