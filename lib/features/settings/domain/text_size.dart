/// Die Schriftgröße der App, `profil.textSize` in der PWA (Grill G3), P40.
///
/// Zwei Stufen wie in der Quelle (`screen-profil.jsx:1954-1967`). Der Faktor
/// ist der `zoom: 1.15` aus `styles.css:393`.
///
/// Eine Geräteeinstellung ohne Kontobezug (`storage.jsx:143`): sie bleibt
/// beim Abmelden stehen.
enum TextSize {
  /// `profil.textSizeNormal`, keine Vergrößerung.
  normal(1),

  /// `profil.textSizeLarge`, 15 Prozent größer.
  large(1.15);

  const TextSize(this.factor);

  /// Faktor auf die Schriftgröße, zusätzlich zur Einstellung des Systems.
  final double factor;

  /// Der gespeicherte Wert, wie `fact_text_scale` der PWA: `'large'` oder
  /// `'normal'`.
  String get storageValue => name;

  /// Liest [value] wie `Storage.getTextScale` (`storage.jsx:144`): alles
  /// außer `'large'` ist [normal].
  static TextSize fromStorage(String? value) =>
      value == large.storageValue ? large : normal;
}

/// Ablage der [TextSize].
///
/// Synchron lesbar aus demselben Grund wie `AudioModeStore`: die App-Wurzel
/// braucht den Wert beim ersten Frame, sonst springt die Schrift nach dem
/// Start einmal um.
abstract interface class TextSizeStore {
  /// Die gespeicherte Größe, [TextSize.normal], wenn nichts gespeichert ist.
  TextSize read();

  /// Speichert [size]. Wirft nicht.
  Future<void> write(TextSize size);
}

/// Flüchtige Ablage, Vorgabe für Tests. `bootstrap()` setzt die dauerhafte
/// ein.
class InMemoryTextSizeStore implements TextSizeStore {
  /// [size] ist der Startwert.
  InMemoryTextSizeStore({this._size = TextSize.normal});

  TextSize _size;

  @override
  TextSize read() => _size;

  @override
  Future<void> write(TextSize size) async {
    _size = size;
  }
}
