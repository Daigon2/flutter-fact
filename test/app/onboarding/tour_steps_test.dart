import 'package:fact_app/app/onboarding/tour_steps.dart';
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
      TourSteps.forSwitcher(switcherVisible: false).map((s) => s.id),
      <String>['you', 'balloon', 'play', 'journal'],
    );
    expect(
      TourSteps.forSwitcher(switcherVisible: true).map((s) => s.id),
      <String>['you', 'balloon', 'route', 'more'],
    );
  });

  test('dieser Build folgt dem Schalter für den Umschalter', () {
    expect(
      TourSteps.all.map((s) => s.id),
      TourSteps.forSwitcher(
        switcherVisible: MapMode.switcherVisible,
      ).map((s) => s.id),
    );
  });

  test('jeder Schritt zeigt auf seine Anker', () {
    expect(TourSteps.you.anchors, <AnchorId>[DiscoveryAnchors.userMarker]);
    expect(TourSteps.balloon.anchors, <AnchorId>[DiscoveryAnchors.balloon]);
    expect(TourSteps.route.anchors, <AnchorId>[DiscoveryAnchors.modeTour]);
    expect(TourSteps.play.anchors, <AnchorId>[ShellTab.challenges.anchorId]);
    // J10: Schritt 4 zeigt nur noch auf das Reisebuch, Spielen hat Schritt 3.
    expect(TourSteps.journal.anchors, <AnchorId>[ShellTab.collection.anchorId]);
  });

  test('Form und Rand wie `tourSpotFromRect`-Aufrufe der Quelle', () {
    expect(TourSteps.you.shape, TourSpotShape.circle);
    expect(TourSteps.you.padding, 16);
    expect(TourSteps.balloon.shape, TourSpotShape.circle);
    expect(TourSteps.balloon.padding, 10);
    for (final step in <TourStep>[
      TourSteps.route,
      TourSteps.play,
      TourSteps.journal,
      TourSteps.more,
    ]) {
      expect(step.shape, TourSpotShape.pill, reason: step.id);
      expect(step.padding, 6, reason: step.id);
    }
  });

  test('Texte: die neuen Schlüssel, Schritt 3 in v1 der alte Schritt 7', () {
    expect(TourSteps.you.titleKey, 'tour.v3.you.title');
    expect(TourSteps.balloon.bodyKey, 'tour.v3.balloon.body');
    expect(TourSteps.route.titleKey, 'tour.v3.route.title');
    expect(TourSteps.play.titleKey, 'tour.step7.title');
    expect(TourSteps.play.bodyKey, 'tour.step7.body');
    expect(TourSteps.journal.titleKey, 'tab.facts');
    expect(TourSteps.journal.bodyKey, 'tour.journal.body');
    expect(TourSteps.more.bodyKey, 'tour.v3.more.body');
  });

  test('nur Figur und Ballon dürfen fehlen', () {
    expect(TourSteps.you.optionalAnchors, isTrue);
    expect(TourSteps.balloon.optionalAnchors, isTrue);
    expect(TourSteps.play.optionalAnchors, isFalse);
    expect(TourSteps.journal.optionalAnchors, isFalse);
    expect(TourSteps.more.optionalAnchors, isFalse);
  });

  test('die Liste ist nicht veränderbar', () {
    expect(() => TourSteps.all.add(TourSteps.you), throwsUnsupportedError);
  });
}
