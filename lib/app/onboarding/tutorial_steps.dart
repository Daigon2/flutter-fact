/// Die vier Schritte des Tutorials als reine Daten,
/// `02_Frontend/app/screen-tour.jsx:23-28` (Stand `35d734b`).
///
/// Spezifikation: `docs/rebuild/p33-tutorial.md`.
///
/// ## Warum die Anker hier nur referenziert und nicht benannt werden
///
/// E-27: die Kennung gehört der Oberfläche, die das Widget zeichnet. Diese
/// Datei ist die Abfragestelle und schreibt keine einzige Kennung selbst,
/// sondern nimmt `ShellTab.anchorId` und `DiscoveryAnchors`.
library;

import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:flutter/foundation.dart' show immutable;

/// Wie das Loch im Verdunkler um das Ziel liegt, `tourSpotFromRect`
/// (`screen-tour.jsx:44-52`).
enum TutorialSpotShape {
  /// Ein Kreis mit dem Durchmesser der längeren Seite plus Rand.
  circle,

  /// Das Rechteck plus Rand, mit Radius der halben kürzeren Seite.
  pill,
}

/// Ein Schritt des Tutorials.
@immutable
final class TutorialStep {
  /// Erzeugt einen Schritt.
  const TutorialStep({
    required this.id,
    required this.anchors,
    required this.shape,
    required this.padding,
    required this.titleKey,
    required this.bodyKey,
    this.optionalAnchors = false,
  });

  /// Die Kennung der Quelle, `you`, `balloon`, `route`, `more`, dazu `play`
  /// und `journal` als Ersatz für `route` und `more` in v1.
  final String id;

  /// Die Ziele. Mehr als eines heißt: das Loch umschließt alle
  /// (`screen-tour.jsx:242-249`, Reisebuch und Spielen).
  final List<AnchorId> anchors;

  /// Kreis oder Pille.
  final TutorialSpotShape shape;

  /// Rand um das Ziel.
  final double padding;

  /// Schlüssel der Überschrift.
  final String titleKey;

  /// Schlüssel des Fließtextes.
  final String bodyKey;

  /// Ob die Ziele fehlen dürfen, ohne dass das ein Fehler ist.
  ///
  /// Die Figur gibt es nur mit Ortung, und den echten Ballon nur, wenn einer
  /// im Bild steht. Für diese Anker fragt die Tour vorher, ob sie angemeldet
  /// sind, und der `assert` der Registry für vertippte Kennungen schweigt.
  /// Die Tab-Anker dagegen müssen da sein; fehlt einer, soll es knallen.
  final bool optionalAnchors;
}

/// Die Schrittliste.
abstract final class TutorialSteps {
  /// Schritt 1, die eigene Figur. Fällt weg, wenn sie beim Start der Tour
  /// nicht im Bild steht (`screen-tour.jsx:165-173`).
  static const TutorialStep you = TutorialStep(
    id: 'you',
    anchors: <AnchorId>[DiscoveryAnchors.userMarker],
    shape: TutorialSpotShape.circle,
    padding: 16,
    titleKey: 'tour.v3.you.title',
    bodyKey: 'tour.v3.you.body',
    optionalAnchors: true,
  );

  /// Schritt 2, ein Ballon. Ohne echten Ballon im Bild zeigt die Tour einen
  /// Muster-Ballon auf `DiscoveryAnchors.balloonPlaceholder`.
  static const TutorialStep balloon = TutorialStep(
    id: 'balloon',
    anchors: <AnchorId>[DiscoveryAnchors.balloon],
    shape: TutorialSpotShape.circle,
    padding: 10,
    titleKey: 'tour.v3.balloon.title',
    bodyKey: 'tour.v3.balloon.body',
    optionalAnchors: true,
  );

  /// Schritt 3 der Quelle, der Rundgang-Knopf im Modus-Umschalter.
  ///
  /// Gilt nur, wenn `MapMode.switcherVisible` an ist (J6).
  static const TutorialStep route = TutorialStep(
    id: 'route',
    anchors: <AnchorId>[DiscoveryAnchors.modeTour],
    shape: TutorialSpotShape.pill,
    padding: 6,
    titleKey: 'tour.v3.route.title',
    bodyKey: 'tour.v3.route.body',
  );

  /// Schritt 3 in v1, der Spielen-Tab.
  ///
  /// Eigener Wortlaut (J35): `tour.step7` der PWA heißt „Gegen Freunde.“, und
  /// die Gruppen-Jagd gibt es in v1 nicht.
  static final TutorialStep play = TutorialStep(
    id: 'play',
    anchors: <AnchorId>[ShellTab.challenges.anchorId],
    shape: TutorialSpotShape.pill,
    padding: 6,
    titleKey: 'tour.hunt.title',
    bodyKey: 'tour.hunt.body',
  );

  /// Schritt 4 in v1, nur das Reisebuch (J10). Das Spielen erklärt schon
  /// [play], sonst liest man zweimal dasselbe.
  ///
  /// Überschrift ist der Name des Reiters, auf den das Loch zeigt; die der
  /// Quelle heißt „Reisebuch und Spiele“.
  static final TutorialStep journal = TutorialStep(
    id: 'journal',
    anchors: <AnchorId>[ShellTab.collection.anchorId],
    shape: TutorialSpotShape.pill,
    padding: 6,
    titleKey: 'tab.facts',
    bodyKey: 'tour.journal.body',
  );

  /// Schritt 4 der Quelle, Reisebuch und Spielen zusammen. Gilt nur neben
  /// [route], dann erklärt sonst niemand das Spielen.
  ///
  /// Der Text sagt „allein oder mit Freunden“. Kommt der Modus-Umschalter vor
  /// der Gruppen-Jagd, braucht dieser Schritt vorher einen anderen (J35).
  static final TutorialStep more = TutorialStep(
    id: 'more',
    anchors: <AnchorId>[
      ShellTab.collection.anchorId,
      ShellTab.challenges.anchorId,
    ],
    shape: TutorialSpotShape.pill,
    padding: 6,
    titleKey: 'tour.v3.more.title',
    bodyKey: 'tour.v3.more.body',
  );

  /// Die Schritte, je nachdem, ob der Modus-Umschalter sichtbar ist und ob
  /// es „Spielen“ gibt. Ohne den Reiter (P157) fällt [play] weg und [journal]
  /// steht für [more].
  static List<TutorialStep> forSwitcher({
    required bool switcherVisible,
    bool playVisible = true,
  }) => List<TutorialStep>.unmodifiable(<TutorialStep>[
    you,
    balloon,
    if (switcherVisible) route else if (playVisible) play,
    if (switcherVisible && playVisible) more else journal,
  ]);

  /// Die Schritte dieses Builds.
  static final List<TutorialStep> all = forSwitcher(
    switcherVisible: MapMode.switcherVisible,
  );
}
