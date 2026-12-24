import 'package:fact_app/app/onboarding/tutorial_overlay.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'controls.dart';
import 'main_screens.dart';
import 'text_layout.dart';

/// Bedienelemente, die ein Finger dort nicht treffen muss, mit Grund.
String? _whyNotHit(MainScreen screen, String name) => switch (name) {
  'Geschichte zur Kartenmitte schreiben' =>
    'steht nur im Vorlesebaum, ein Finger drückt lang auf die Karte',
  'Weiter' || 'Zurück' when screen == MainScreen.cityIntro =>
    'steht nur im Vorlesebaum, ein Finger tippt auf die Karte',
  'Deine Figur jubeln lassen' =>
    'steht auf der Karte und lässt sich mit ihr verschieben',
  _ => null,
};

/// Was an einem Hauptbildschirm nicht stimmt, gesammelt beim Rollen.
class MainScreenFindings {
  /// Noch ohne Befund.
  MainScreenFindings(this.screen);

  /// Der geprüfte Bildschirm.
  final MainScreen screen;

  final Set<String> broken = <String>{};
  final Set<String> cutOff = <String>{};
  final Set<String> overlapping = <String>{};

  /// Bedienelemente ohne Namen oder Wirkung.
  final Set<String> silent = <String>{};
  final Set<String> errors = <String>{};
  final Map<String, String> _seen = <String, String>{};
  final Set<String> _hit = <String>{};

  /// Prüft, was gerade zu sehen ist.
  void look(WidgetTester tester) {
    if (tester.takeException() case final Object error) {
      errors.add('$error'.split('\n').first);
    }
    broken.addAll(wordsBrokenApart());
    cutOff.addAll(labelsCutOff());
    overlapping.addAll(textsOverlapping(where: _counts));
    final Finder? front = _front;
    for (final Control control
        in front == null
            ? controlsOnScreen(tester)
            : controlsWithin(tester, front)) {
      if (control.name.isEmpty ||
          !control.canBeTriggered && !control.isDisabled) {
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
      isApart = isApart || parent.widget is FloatingTabBar;
      return true;
    });
    return isInFront && !isApart;
  }

  /// Alles zusammen, leer heißt in Ordnung.
  List<String> get problems => <String>[
    for (final String error in errors) 'Fehler: $error',
    for (final String word in broken) 'zerteilt: $word',
    for (final String label in cutOff) 'abgeschnitten: $label',
    for (final String pair in overlapping) 'übereinander: $pair',
    for (final MapEntry<String, String> control in _seen.entries)
      if (!_hit.contains(control.key)) 'nicht zu treffen: ${control.value}',
    for (final String control in silent) 'ohne Name oder Wirkung: $control',
  ];
}
