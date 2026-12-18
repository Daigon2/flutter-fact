/// Vertrag für die Merkung "diese App wurde auf diesem Gerät schon gestartet".
///
/// Entspricht `fact_has_launched` im `localStorage` der PWA (`app.jsx:68-70`
/// liest es, `app.jsx:477` schreibt es). Das Flag entscheidet ausschließlich,
/// ob der Startbildschirm erscheint. Es ist **keine** Sitzung und **keine**
/// Berechtigung: Autorisierung liegt beim Server, hier geht es um Bequemlichkeit
/// beim Start.
///
/// ## Die Bedingung der Quelle hat zwei Hälften, dieser Speicher trägt eine
///
/// `app.jsx:69` lautet vollständig:
///
/// ```js
/// !localStorage.getItem('fact_has_launched') && !Storage.getUser() ? 'onboarding' : 'map'
/// ```
///
/// Die zweite Hälfte prüft die Weiche in `lib/app/routing/route_guards.dart`,
/// nicht dieser Vertrag: ob jemand angemeldet ist, ist keine Eigenschaft
/// dieses Speichers. Ein angemeldeter Nutzer ohne Flag sieht deshalb wie in
/// der PWA keinen Startbildschirm. Der Fall kann eintreten, weil
/// `app.jsx:525-527` das Flag als Nachbesserung im Anmeldeweg setzt, statt es
/// dort von Anfang an zu führen.
///
/// [hasLaunched] ist absichtlich synchron, aus demselben Grund wie
/// `LanguagePreferenceStore.readLanguage`: die Weiche im Router muss beim ersten
/// Redirect antworten können. Ein `Future` hier würde jede Route in einen
/// Ladezustand zwingen, obwohl der Wert beim ersten Frame längst feststeht.
/// `bootstrap()` lädt vor und überschreibt `firstLaunchStoreProvider` mit
/// `KeyValueFirstLaunchStore`.
abstract interface class FirstLaunchStore {
  /// Ob der Startbildschirm schon durchlaufen wurde.
  bool hasLaunched();

  /// Merkt dauerhaft, dass der Startbildschirm durchlaufen wurde.
  ///
  /// Idempotent: ein zweiter Aufruf ist erlaubt und ändert nichts.
  Future<void> markLaunched();

  /// Vergisst die Merkung, P40: beim Abmelden über den Knopf entfernt die PWA
  /// `fact_has_launched` (`app.jsx:1013`), und der Startbildschirm kommt
  /// wieder. Idempotent.
  Future<void> forget();
}

/// Flüchtiger Speicher, Vorgabe für Tests.
///
/// Die Merkung überlebt den Neustart nicht. Die laufende App bekommt von
/// `bootstrap()` stattdessen den `KeyValueFirstLaunchStore`.
class InMemoryFirstLaunchStore implements FirstLaunchStore {
  /// [hasLaunched] setzt einen bereits erfolgten Start, etwa in einem Test.
  InMemoryFirstLaunchStore({this._hasLaunched = false});

  bool _hasLaunched;

  @override
  bool hasLaunched() => _hasLaunched;

  @override
  Future<void> markLaunched() async {
    _hasLaunched = true;
  }

  @override
  Future<void> forget() async {
    _hasLaunched = false;
  }
}
