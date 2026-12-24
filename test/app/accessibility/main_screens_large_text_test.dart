import 'package:fact_app/app/onboarding/tutorial_overlay.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_balloon.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';
import '../../support/text_layout.dart';

/// Alle Hauptbildschirme bei großer Schrift (E-620, P121).
///
/// Nichts läuft über, kein Wort wird zerteilt, kein Text liegt auf einem
/// anderen, und jedes Bedienelement lässt sich treffen, notfalls nach dem
/// Rollen. Dazu hat jedes einen Namen und tut etwas, wenn ein Vorleser es
/// auslöst.
void main() {
  setUpAll(loadAppFonts);

  for (final (double width, double scale) in const <(double, double)>[
    (320, 2),
    (390, 2),
    (320, 3),
    (390, 3),
  ]) {
    group('$width breit, Schrift ${(scale * 100).round()} % und „Groß“:', () {
      for (final MainScreen screen in MainScreen.values) {
        testWidgets(screen.name, (WidgetTester tester) async {
          final ProviderContainer app = await showMainScreen(
            tester,
            screen,
            size: Size(width, 700),
            textScale: scale,
            textSize: TextSize.large,
          );
          final _Findings found = _Findings(screen);
          await scrollThroughEverything(tester, () => found.look(tester));
          expect(found.problems, isEmpty);
          await leaveMainScreen(tester, app);
        });
      }
    });
  }

  group('bei normaler Schrift hat jeder Knopf Namen und Wirkung:', () {
    for (final MainScreen screen in MainScreen.values) {
      testWidgets(screen.name, (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(tester, screen);
        final _Findings found = _Findings(screen);
        await scrollThroughEverything(tester, () => found.look(tester));
        expect(found.silent, isEmpty);
        await leaveMainScreen(tester, app);
      });
    }
  });
}

/// Bedienelemente, die ein Finger dort nicht treffen muss, mit Grund.
String? _whyNotHit(MainScreen screen, String name) => switch (name) {
  'Geschichte zur Kartenmitte schreiben' =>
    'steht nur im Vorlesebaum, ein Finger drückt lang auf die Karte',
  'Weiter' || 'Zurück' when screen == MainScreen.cityIntro =>
    'steht nur im Vorlesebaum, ein Finger tippt auf die Karte',
  'Deine Figur jubeln lassen' =>
    'steht auf der Karte und lässt sich mit ihr verschieben',
  'Geschichte des Tages öffnen' =>
    'der Ballon steht auf der Karte, die Karte unten öffnet dasselbe',
  _ => null,
};

/// Der goldene Ballon der Tagesgeschichte wird mit P134 neu gebaut. Er hat
/// keine Tipp-Aktion, und seine Blase liegt unter der Pille zum Standort.
const String _dailyBalloon = 'Geschichte des Tages öffnen';

class _Findings {
  _Findings(this.screen);

  final MainScreen screen;

  final Set<String> broken = <String>{};
  final Set<String> overlapping = <String>{};
  final Set<String> silent = <String>{};
  final Set<String> errors = <String>{};
  final Map<String, String> _seen = <String, String>{};
  final Set<String> _hit = <String>{};

  void look(WidgetTester tester) {
    if (tester.takeException() case final Object error) {
      errors.add('$error'.split('\n').first);
    }
    broken.addAll(wordsBrokenApart());
    overlapping.addAll(textsOverlapping(where: _counts));
    final Finder? front = _front;
    for (final Control control
        in front == null
            ? controlsOnScreen(tester)
            : controlsWithin(tester, front)) {
      if (control.name != _dailyBalloon &&
          (control.name.isEmpty ||
              !control.canBeTriggered && !control.isDisabled)) {
        silent.add('$control');
      }
      final String key = '${control.name} ${control.data.role}';
      _seen[key] = '$control';
      if (_whyNotHit(screen, control.name) != null ||
          isHitInTheMiddle(tester, control)) {
        _hit.add(key);
      }
    }
  }

  /// Was den Bildschirm verdeckt, ohne eine eigene Seite zu sein. Dann zählt
  /// nur, was darauf steht.
  Finder? get _front => switch (screen) {
    MainScreen.tutorial => find.byType(TutorialOverlay),
    MainScreen.mapLocationQuestion => find.byType(LocationPrimeCard),
    _ => null,
  };

  /// Die Leiste unten ist Milchglas: Text rollt absichtlich darunter durch.
  bool _counts(Element text) {
    bool isInFront = _front == null;
    bool isApart = false;
    final Set<Widget> front = <Widget>{
      ...?_front?.evaluate().map((Element element) => element.widget),
    };
    text.visitAncestorElements((Element parent) {
      isInFront = isInFront || front.contains(parent.widget);
      isApart =
          isApart ||
          parent.widget is FloatingTabBar ||
          parent.widget is MapDailyBalloon;
      return true;
    });
    return isInFront && !isApart;
  }

  List<String> get problems => <String>[
    for (final String error in errors) 'Fehler: $error',
    for (final String word in broken) 'zerteilt: $word',
    for (final String pair in overlapping) 'übereinander: $pair',
    for (final MapEntry<String, String> control in _seen.entries)
      if (!_hit.contains(control.key)) 'nicht zu treffen: ${control.value}',
    for (final String control in silent) 'ohne Name oder Wirkung: $control',
  ];
}
