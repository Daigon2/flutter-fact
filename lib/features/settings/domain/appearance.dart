/// Design und Figur, zwei Geräteeinstellungen aus dem Profil, P60.
///
/// Beide liegen in der PWA im Gerätespeicher und bleiben beim Abmelden stehen
/// (`storage.jsx:97`, „Bleibt erhalten: Sprache, Theme, Avatar“). Ein Feld am
/// Server gibt es für keine von beiden, also bleiben sie am Gerät.
library;

/// Das Design der App, `profil.theme` (`screen-profil.jsx:1933-1951`).
enum ThemeChoice {
  /// `profil.themeLight`, die Vorgabe.
  light,

  /// `profil.themeDark`.
  dark;

  /// Der gespeicherte Wert, wie `fact_theme` der PWA.
  String get storageValue => name;

  /// Das andere Design, für den Knopf im Pass (`app.jsx:882-886`).
  ThemeChoice get toggled => this == light ? dark : light;

  /// Liest [value] wie `Storage.getTheme` (`storage.jsx:237`): ohne Eintrag
  /// hell. Ein unbekannter Wert ist hier ebenfalls hell, die PWA nähme ihn
  /// ungeprüft als Klassennamen.
  static ThemeChoice fromStorage(String? value) =>
      value == dark.storageValue ? dark : light;
}

/// Welche Fassung der Figur über die Karte läuft, `profil.avatarLabel`
/// (`screen-profil.jsx:1980-2004`, E-84).
///
/// Eigener Wertebereich und nicht `AvatarGender` aus dem Karten-Host: die
/// Einstellung gehört `settings`, die Figur `lib/map/`, und die
/// App-Komposition übersetzt (`productionOverrides`).
enum FigureChoice {
  /// `profil.avatarMale`, die Vorgabe der Figur selbst.
  male,

  /// `profil.avatarFemale`.
  female;

  /// Der gespeicherte Wert, wie `fact_avatar` der PWA.
  String get storageValue => name;

  /// Liest [value]. `null` heißt: nie gewählt. Daran hängt der Hinweis
  /// `profil.avatarHint`, wie `avatarChosen` in `screen-profil.jsx:1320`.
  static FigureChoice? fromStorage(String? value) => switch (value) {
    'male' => male,
    'female' => female,
    _ => null,
  };
}

/// Ablage des Designs. Synchron lesbar, weil die App-Wurzel es beim ersten
/// Frame braucht; sonst blitzte ein dunkles Design beim Start einmal hell.
abstract interface class ThemeChoiceStore {
  /// Das gespeicherte Design, [ThemeChoice.light] ohne Eintrag.
  ThemeChoice read();

  /// Speichert [choice]. Wirft nicht.
  Future<void> write(ThemeChoice choice);
}

/// Ablage der Figur.
abstract interface class FigureChoiceStore {
  /// Die gespeicherte Wahl, `null`, wenn nie gewählt wurde.
  FigureChoice? read();

  /// Speichert [choice]. Wirft nicht.
  Future<void> write(FigureChoice choice);
}

/// Flüchtige Ablage, Vorgabe für Tests.
class InMemoryThemeChoiceStore implements ThemeChoiceStore {
  /// [choice] ist der Startwert.
  InMemoryThemeChoiceStore({this._choice = ThemeChoice.light});

  ThemeChoice _choice;

  @override
  ThemeChoice read() => _choice;

  @override
  Future<void> write(ThemeChoice choice) async {
    _choice = choice;
  }
}

/// Flüchtige Ablage, Vorgabe für Tests.
class InMemoryFigureChoiceStore implements FigureChoiceStore {
  /// [choice] ist der Startwert, `null` heißt: nie gewählt.
  InMemoryFigureChoiceStore({this._choice});

  FigureChoice? _choice;

  @override
  FigureChoice? read() => _choice;

  @override
  Future<void> write(FigureChoice choice) async {
    _choice = choice;
  }
}
