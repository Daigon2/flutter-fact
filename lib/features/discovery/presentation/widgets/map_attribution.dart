import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Kartennachweis: erst Text, nach [readingTime] ein kleines „i“ (P83).
///
/// Die Kartendaten stammen von OpenStreetMap und stehen unter der Open
/// Database License. Die OSM Foundation verlangt den Hinweis an der Karte
/// selbst, erlaubt aber, ihn nach fünf Sekunden hinter ein „i“ zu klappen
/// (https://osmfoundation.org/wiki/Licence/Attribution_Guidelines, gelesen am
/// 24.12.2026). Eine Zeile nur im Datenschutz reicht nicht. OpenMapTiles
/// ([schemaCredit]) verlangt die Nennung ebenfalls, OpenFreeMap bittet nur
/// darum und steht deshalb nicht mehr da.
///
/// Das „i“ der Kartenbibliothek läge oft unter Blättern und Leisten. Es lässt
/// sich nicht abschalten und wird deshalb aus dem Bild geschoben, siehe
/// `map_credit_button.dart` (E-248).
class MapAttribution extends ConsumerStatefulWidget {
  /// Erzeugt den Nachweis.
  const MapAttribution({super.key});

  /// So lange steht der Text, bevor er zum „i“ wird. Kürzer erlauben es die
  /// Regeln der OSM Foundation nicht.
  static const Duration readingTime = Duration(seconds: 5);

  /// Die Kartendaten, in der Kurzform, die OpenStreetMap selbst nennt.
  static const String dataCredit = '© OpenStreetMap';

  /// Das Kachelschema. Seine Lizenz verlangt die Nennung.
  static const String schemaCredit = '© OpenMapTiles';

  /// Der Dienst hinter dem Fußweg zu einem Ziel (P41) und über einen ganzen
  /// Rundgang (P142). Seine Bedingungen verlangen die Nennung, sobald ein Weg
  /// von ihm zu sehen ist; OpenStreetMap als Quelle der Daten steht ohnehin da.
  static const String routeCredit = '© openrouteservice by HeiGIT';

  /// Abstand über der Tab-Leiste.
  static const double bottomGap = 4;

  /// So hoch darf er höchstens werden, wo über ihm Karten und Pillen stehen.
  /// Die beginnen 70 über der Tab-Leiste (`FactTeaserCard.bottomOffsetFor`).
  static const double maxHeight = 60;

  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: 4,
    vertical: 2,
  );

  /// Abstand zum linken Rand, bündig mit der Tab-Leiste
  /// (`FloatingTabBar.sideInset`).
  static const double sideInset = 12;

  @override
  ConsumerState<MapAttribution> createState() => _MapAttributionState();
}

class _MapAttributionState extends ConsumerState<MapAttribution> {
  bool _isOpen = true;
  Timer? _closing;

  @override
  void initState() {
    super.initState();
    _closeLater();
  }

  @override
  void dispose() {
    _closing?.cancel();
    super.dispose();
  }

  void _closeLater() {
    _closing?.cancel();
    _closing = Timer(MapAttribution.readingTime, () {
      setState(() => _isOpen = false);
    });
  }

  void _show() {
    setState(() => _isOpen = true);
    _closeLater();
  }

  Future<void> _open() async {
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

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    // Ein neuer Dienst ist zu sehen, also steht auch sein Name wieder da: beim
    // Weg zu einem Ziel und beim Weg über einen ganzen Rundgang (P142).
    ref
      ..listen(wayRouteProvider.select((WayRoute route) => route.kind), (
        WayRouteKind? _,
        WayRouteKind kind,
      ) {
        if (kind == WayRouteKind.onFoot) _show();
      })
      ..listen(tourWalkOnMapProvider, (_, TourWalk? walk) {
        if (walk != null) _show();
      });
    final bool showsWay = ref.watch(
      wayRouteProvider.select(
        (WayRoute route) => route.kind == WayRouteKind.onFoot,
      ),
    );
    final bool showsRoute =
        ref.watch(tourWalkOnMapProvider) != null || showsWay;
    // Wer sich die Karte vorlesen lässt, findet den Nachweis immer.
    if (!_isOpen && !MediaQuery.accessibleNavigationOf(context)) {
      return _InfoButton(
        label: strings.text('map.attribution.show'),
        onTap: _show,
      );
    }
    final String label =
        '${showsRoute ? '${MapAttribution.routeCredit} · ' : ''}'
        '${MapAttribution.dataCredit} · '
        '${MapAttribution.schemaCredit}';
    final TextStyle style = FactTypography.bodyText.copyWith(
      fontSize: 10,
      height: 1.3,
      color: colors.ink2,
    );
    return Semantics(
      link: true,
      container: true,
      excludeSemantics: true,
      label: label,
      hint: strings.text('map.attribution.hint'),
      onTap: () => unawaited(_open()),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(_open()),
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
                  padding: MapAttribution._padding,
                  // Ohne Kürzen, die Lizenz verlangt den ganzen Nachweis. Bei
                  // großer Schrift bricht er um und wird nur so groß, wie Platz
                  // ist: vier Zeilen lagen sonst über „Einsammeln“ (E-612).
                  child: Text(
                    label,
                    textScaler: TextScaler.noScaling,
                    style: style.copyWith(
                      fontSize: fittingFontSize(
                        context,
                        label,
                        style,
                        maxWidth:
                            limits.maxWidth -
                            MapAttribution._padding.horizontal,
                        maxHeight:
                            limits.maxHeight - MapAttribution._padding.vertical,
                      ),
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

/// Das „i“, das den Nachweis wieder aufklappt.
class _InfoButton extends StatelessWidget {
  const _InfoButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: label,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 48,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: 0.9),
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: colors.ink2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
