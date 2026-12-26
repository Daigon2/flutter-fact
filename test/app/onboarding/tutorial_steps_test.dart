import 'package:fact_app/app/onboarding/tutorial_steps.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die vier Schritte gegen `screen-tour.jsx:23-28` (Stand `35d734b`) und
/// `docs/rebuild/p33-tutorial.md`.
void main() {
  test('vier Schritte in der Reihenfolge der Quelle, Schritt 3 nach J6', () {
    expect(
      TutorialSteps.forSwitcher(switcherVisible: false).map((s) => s.id),
      <String>['you', 'balloon', 'play', 'journal'],
    );
    expect(
      TutorialSteps.forSwitcher(switcherVisible: true).map((s) => s.id),
      <String>['you', 'balloon', 'route', 'more'],
    );
  });

  test('ohne „Spielen“ zeigt kein Schritt auf den Reiter (P157)', () {
    for (final bool switcherVisible in <bool>[false, true]) {
      final List<TutorialStep> steps = TutorialSteps.forSwitcher(
        switcherVisible: switcherVisible,
        playVisible: false,
      );
      expect(steps.map((s) => s.id), <String>[
        'you',
        'balloon',
        if (switcherVisible) 'route',
        'journal',
      ]);
      expect(
        steps.expand((s) => s.anchors),
        isNot(contains(ShellTab.challenges.anchorId)),
      );
    }
  });

  test('dieser Build folgt dem Schalter für den Umschalter', () {
    expect(
      TutorialSteps.all.map((s) => s.id),
      TutorialSteps.forSwitcher(
        switcherVisible: MapMode.switcherVisible,
      ).map((s) => s.id),
    );
  });

  test('jeder Schritt zeigt auf seine Anker', () {
    expect(TutorialSteps.you.anchors, <AnchorId>[DiscoveryAnchors.userMarker]);
    expect(TutorialSteps.balloon.anchors, <AnchorId>[DiscoveryAnchors.balloon]);
    expect(TutorialSteps.route.anchors, <AnchorId>[DiscoveryAnchors.modeTour]);
    expect(TutorialSteps.play.anchors, <AnchorId>[
      ShellTab.challenges.anchorId,
    ]);
    // J10: Schritt 4 zeigt nur noch auf das Reisebuch, Spielen hat Schritt 3.
    expect(TutorialSteps.journal.anchors, <AnchorId>[
      ShellTab.collection.anchorId,
    ]);
  });

  test('Form und Rand wie `tourSpotFromRect`-Aufrufe der Quelle', () {
    expect(TutorialSteps.you.shape, TutorialSpotShape.circle);
    expect(TutorialSteps.you.padding, 16);
    expect(TutorialSteps.balloon.shape, TutorialSpotShape.circle);
    expect(TutorialSteps.balloon.padding, 10);
    for (final step in <TutorialStep>[
      TutorialSteps.route,
      TutorialSteps.play,
      TutorialSteps.journal,
      TutorialSteps.more,
    ]) {
      expect(step.shape, TutorialSpotShape.pill, reason: step.id);
      expect(step.padding, 6, reason: step.id);
    }
  });

  test('Texte: die neuen Schlüssel, Schritt 3 in v1 ohne Freunde (J35)', () {
    expect(TutorialSteps.you.titleKey, 'tour.v3.you.title');
    expect(TutorialSteps.balloon.bodyKey, 'tour.v3.balloon.body');
    expect(TutorialSteps.route.titleKey, 'tour.v3.route.title');
    expect(TutorialSteps.play.titleKey, 'tour.hunt.title');
    expect(TutorialSteps.play.bodyKey, 'tour.hunt.body');
    expect(TutorialSteps.journal.titleKey, 'tab.facts');
    expect(TutorialSteps.journal.bodyKey, 'tour.journal.body');
    expect(TutorialSteps.more.bodyKey, 'tour.v3.more.body');
  });

  test('nur Figur und Ballon dürfen fehlen', () {
    expect(TutorialSteps.you.optionalAnchors, isTrue);
    expect(TutorialSteps.balloon.optionalAnchors, isTrue);
    expect(TutorialSteps.play.optionalAnchors, isFalse);
    expect(TutorialSteps.journal.optionalAnchors, isFalse);
    expect(TutorialSteps.more.optionalAnchors, isFalse);
  });

  test('die Liste ist nicht veränderbar', () {
    expect(
      () => TutorialSteps.all.add(TutorialSteps.you),
      throwsUnsupportedError,
    );
  });
}
