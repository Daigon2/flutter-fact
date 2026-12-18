# P19 Overrides ohne Widget-Baum

Stand 18.12.2026. Ein Umbau ohne neues Verhalten.

Vorher gab `productionProviderScope({child, preferences})` in
`lib/app/bootstrap.dart` eine ganze `ProviderScope` zurück. Begründet war das in
`REBUILD_STATUS.md` (Schritt 9) mit der Annahme, `Override` sei aus
`flutter_riverpod 3.4.2` nicht exportiert. Gemessen im Pub-Cache stimmt das nur
für `flutter_riverpod.dart`. `lib/misc.dart` derselben Version führt `Override`
in seiner `show`-Liste, ebenso `ProviderException`.

## Was jetzt gilt

- `List<Override> productionOverrides({required KeyValueStore preferences})`
  ist reine Komposition. `bootstrap()` setzt sie selbst in
  `ProviderScope(overrides: …, child: FactApp(…))`. `productionProviderScope`
  gibt es nicht mehr, weil niemand sonst es brauchte.
- Der Inhalt der Liste ist unverändert, Eintrag für Eintrag.
- `test/app/bootstrap_test.dart` baut seine Container direkt aus der Liste.
  Der Test „reicht das Kind unverändert durch“ ist entfallen, weil es kein
  Kind mehr gibt.
- Neu ist `test/app/production_overrides_test.dart`. Es liest Senke,
  Startspeicher, Sammlung und Jagd aus einem `ProviderContainer` **ohne
  Flutter-Bindung** und zeigt, dass zwei Container aus derselben Liste
  getrennte Instanzen bekommen. Das ist die Voraussetzung für einen
  Hintergrunddienst mit eigenem Container.

## Was offen bleibt

`deviceLanguageProvider` liest beim ersten Zugriff `WidgetsBinding.instance`.
Ein Dienst ohne Bindung darf ihn nicht lesen oder muss ihn selbst
überschreiben. Die Plattform-Adapter (Sprache, Ton, Ortung) brauchen ohnehin
eine Engine; welche davon im Hintergrund laufen, entscheidet erst der
Hintergrunddienst selbst.
