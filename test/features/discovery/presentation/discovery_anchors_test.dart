import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nagelt die Kartenanker fest.
///
/// Zwei Dinge stehen hier auf dem Spiel. Erstens die **Namen**: sie müssen
/// Zeichen für Zeichen den `data-tour-anchor`-Werten der PWA entsprechen, sonst
/// löst das Tutorial später nichts auf und degradiert lautlos zu einem Schritt
/// ohne Pfeil. Zweitens die **Liste der bekannt fehlenden Anker**: sie ist die
/// einzige Stelle, an der ein Tippfehler von einem noch nicht gebauten Widget
/// unterschieden wird. Wächst sie unbemerkt, verliert der `assert` in
/// `AnchorRegistry.rectOf` seine Wirkung.
void main() {
  group('Namen der Kartenanker', () {
    test('entsprechen den data-tour-anchor-Werten der PWA', () {
      // Belegt an `screen-tour.jsx:140-169` (`balloon`, `user-marker`,
      // `coins`, `mode-tour`, `compass`), `screen-map.jsx:708` (`coins`),
      // `:3154` (`compass`) und `:3217` (`'mode-' + modeBtn.id`).
      // `mode-fact-finder` fragt das Tutorial nicht ab; der Umschalter
      // zeichnet ihn trotzdem, siehe `:3216`.
      expect(
        DiscoveryAnchors.values.map((anchor) => anchor.value).toList(),
        <String>[
          'balloon',
          'balloon-placeholder',
          'user-marker',
          'coins',
          'mode-fact-finder',
          'mode-tour',
          'compass',
        ],
      );
    });

    test('coins gehört der Karte, obwohl Coins fachlich zu progression '
        'gehören', () {
      // Die Regel, die hier festgehalten wird: eine Ankerkennung gehört der
      // Oberfläche, die das Widget zeichnet, nicht der Domäne der Daten darin.
      // `screen-map.jsx:708` setzt das Attribut auf dem Kartenbildschirm.
      // Anders herum bräuchte ein Leuchtring einen feature-übergreifenden
      // Vertrag.
      expect(DiscoveryAnchors.coins, const AnchorId('coins'));
      expect(DiscoveryAnchors.values, contains(DiscoveryAnchors.coins));
    });
  });

  group('Bekannt fehlende Anker', () {
    test('sind nur noch die zwei Knöpfe des Umschalters, solange er aus '
        'ist', () {
      // Wer diesen Anker baut, streicht ihn hier **und** in
      // `DiscoveryAnchors.knownMissing`. Schlägt dieser Test an, ohne dass
      // jemand ihn gebaut hat, ist die Liste gewachsen und der `assert`
      // in `AnchorRegistry.rectOf` deckt mehr zu als er soll.
      //
      // Die zwei Modus-Knöpfe hängen seit P32 an `MapMode.switcherVisible`
      // (J6): in v1 ist der Umschalter aus, die Knöpfe fehlen absichtlich.
      // Seit P33 meldet die Figur sich an; übrig sind die Knöpfe des
      // Umschalters, solange er nach J6 aus ist.
      expect(DiscoveryAnchors.knownMissing, <AnchorId>{
        if (!MapMode.switcherVisible) ...<AnchorId>[
          const AnchorId('mode-fact-finder'),
          const AnchorId('mode-tour'),
        ],
      });
    });

    test('enthalten keinen gebauten Anker', () {
      // Vier Tab-Anker, vier Anker des Top-Chrome und seit
      // `discovery_balloon_anchor.dart` auch der Ballon sind gebaut. Stünde
      // einer davon in der Liste, würde ein Tippfehler an ihm still
      // durchgehen.
      for (final name in <String>[
        'tab-modus',
        'tab-wallet',
        'tab-challenge',
        'tab-profil',
        'balloon',
        'balloon-placeholder',
        'user-marker',
        'coins',
        if (MapMode.switcherVisible) ...<String>[
          'mode-fact-finder',
          'mode-tour',
        ],
        'compass',
      ]) {
        expect(
          DiscoveryAnchors.knownMissing,
          isNot(contains(AnchorId(name))),
          reason: name,
        );
      }
    });

    test('sind unveränderlich', () {
      // `Set.unmodifiable` ersetzt das `const`, das an dieser Stelle nicht
      // möglich ist: eine konstante Menge darf keine Elemente enthalten, die
      // `==` überschreiben.
      expect(
        () => DiscoveryAnchors.knownMissing.add(const AnchorId('x')),
        throwsUnsupportedError,
      );
    });
  });
}
