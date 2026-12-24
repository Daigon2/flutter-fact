import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Kartennachweis, immer sichtbar auf der Karte (P83).
///
/// Die Kartendaten stammen von OpenStreetMap und stehen unter der Open
/// Database License; die verlangt einen Hinweis, den man sieht, und einen Weg
/// zur Lizenz. Die Kacheln, Schriften und Symbole kommen von OpenFreeMap
/// (`assets/map/fact_map_style.json`), gebaut nach dem Schema von
/// OpenMapTiles ([schemaCredit]). Die PWA schaltet den Nachweis auf der
/// Hauptkarte ab (`attributionControl: false`, `screen-map.jsx:2934`, E-247).
///
/// ## Was MapLibre selbst zeigt, und warum das nicht reicht
///
/// `maplibre_gl 0.26.2` zeigt nur einen kleinen Knopf „i“ unten rechts, der
/// einen Dialog mit dem Nachweis aus der TileJSON von OpenFreeMap öffnet. Der
/// Text selbst ist nicht zu sehen. Abschalten lässt sich der Knopf aus Dart
/// nicht (`MapLibreMapBuilder.java:19` setzt `attributionEnabled(true)`); er
/// liegt daneben, siehe `map_credit_button.dart` (E-248). Dieser Nachweis
/// zeigt deshalb den Text und verlinkt die Urheberrechtsseite von
/// OpenStreetMap.
///
/// Ein Tipp öffnet die Seite über `LinkOpener`; geht kein Browser auf, nennt
/// eine Meldung die Adresse.
class MapAttribution extends ConsumerWidget {
  /// Erzeugt den Nachweis.
  const MapAttribution({super.key});

  /// Der Name des Kachel-Dienstes, eine Marke und keine Übersetzung.
  static const String tileProvider = 'OpenFreeMap';

  /// Das Kachelschema, nach dem OpenFreeMap seine Kacheln baut. Die TileJSON
  /// von OpenFreeMap nennt es selbst als Nachweis (gelesen am 22.12.2026 auf
  /// `tiles.openfreemap.org/planet`: „OpenFreeMap © OpenMapTiles Data from
  /// OpenStreetMap“), deshalb steht es hier mit.
  static const String schemaCredit = '© OpenMapTiles';

  /// Der Dienst hinter dem Fußweg (P41). Seine Bedingungen verlangen die
  /// Nennung, sobald ein Weg von ihm zu sehen ist; OpenStreetMap als Quelle der
  /// Daten steht ohnehin da.
  static const String routeCredit = '© openrouteservice by HeiGIT';

  /// Abstand über der Tab-Leiste.
  static const double bottomGap = 4;

  /// So hoch darf er höchstens werden, wo über ihm Karten und Pillen stehen.
  /// Die beginnen 70 über der Tab-Leiste (`FactTeaserCard.bottomOffsetFor`).
  static const double maxHeight = 60;

  static const double _fontSize = 11;
  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: 4,
    vertical: 2,
  );

  /// Abstand zum linken Rand, bündig mit der Tab-Leiste
  /// (`FloatingTabBar.sideInset`).
  static const double sideInset = 12;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    // Vor der Lücke holen: danach ist der Kontext womöglich nicht mehr da.
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    final AppStrings strings = ref.read(appStringsProvider);
    final bool opened = await ref
        .read(linkOpenerProvider)
        .open(openStreetMapCopyrightUri);
    if (opened) return;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            strings.text(
              'map.attribution.openFailed',
              params: const <String, String>{
                'address': openStreetMapCopyrightAddress,
              },
            ),
          ),
        ),
      );
  }

  /// Die Schriftgröße des Geräts, höchstens so weit verkleinert, dass der ganze
  /// Nachweis in [limits] passt, und nie unter seine Größe ohne Vergrößerung.
  ///
  /// Umbrechen allein reicht nicht: bei doppelter Schrift waren es vier Zeilen,
  /// und die lagen über „Einsammeln“ (E-612). Kürzen geht auch nicht, die
  /// Lizenz verlangt den ganzen Nachweis.
  static double _fittingSize(
    BuildContext context,
    String label,
    TextStyle style,
    BoxConstraints limits,
  ) {
    double size = MediaQuery.textScalerOf(context).scale(_fontSize);
    if (!limits.hasBoundedHeight || !limits.hasBoundedWidth) return size;
    final TextPainter painter = TextPainter(
      textDirection: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    while (size > _fontSize) {
      painter
        ..text = TextSpan(
          text: label,
          style: style.copyWith(fontSize: size),
        )
        ..layout(maxWidth: limits.maxWidth - _padding.horizontal);
      if (painter.height <= limits.maxHeight - _padding.vertical) break;
      size = math.max(_fontSize, size - 0.5);
    }
    painter.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool showsRoute = ref.watch(
      wayRouteProvider.select(
        (WayRoute route) => route.kind == WayRouteKind.onFoot,
      ),
    );
    final String label =
        '${showsRoute ? '$routeCredit · ' : ''}'
        '${strings.text('map.attribution.osm')} · $tileProvider · '
        '$schemaCredit';
    final TextStyle style = FactTypography.bodyText.copyWith(
      height: 1.3,
      // Etwas enger, damit die Zeile mit 11 Pixeln auf 390
      // neben den Knopf passt (E-248).
      letterSpacing: -0.1,
      color: colors.ink2,
    );
    return Semantics(
      link: true,
      container: true,
      excludeSemantics: true,
      label: label,
      hint: strings.text('map.attribution.hint'),
      onTap: () => unawaited(_open(context, ref)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(_open(context, ref)),
        // 48 hoch für den Finger, sichtbar ist nur die schmale Zeile darin.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints limits) => Align(
              alignment: Alignment.bottomLeft,
              widthFactor: 1,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.9),
                  borderRadius: const BorderRadius.all(Radius.circular(6)),
                ),
                child: Padding(
                  padding: _padding,
                  // Ohne Kürzen: bei großer Schrift bricht die Zeile um, statt
                  // den Nachweis abzuschneiden.
                  child: Text(
                    label,
                    textScaler: TextScaler.noScaling,
                    style: style.copyWith(
                      fontSize: _fittingSize(context, label, style, limits),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
