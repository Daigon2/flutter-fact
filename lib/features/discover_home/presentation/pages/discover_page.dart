/// Der Reiter „Entdecken“ (E20), hinter dem Schalter `discover`.
library;

import 'dart:async';

import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gerüst um [DiscoverContentView]: eigener Rollbalken, Neumischen durch
/// Ziehen von oben.
class DiscoverPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const DiscoverPage({
    required this.citySlug,
    required this.cityName,
    required this.onOpenCities,
    required this.onOpen,
    required this.pictureOf,
    required this.hasGames,
    required this.onRetry,
    this.blockedNews = const <NewsKind>{},
    this.overviewRequests = 0,
    super.key,
  });

  /// Die aktuelle Stadt, `null` ohne.
  final String? citySlug;

  /// Ihr Name in der Sprache der App, `null` ohne.
  final String? cityName;

  /// Öffnet die Stadtwahl.
  final VoidCallback onOpenCities;

  /// Öffnet das Ziel einer Karte.
  final ValueChanged<DiscoverTarget> onOpen;

  /// Die mitgelieferten Bilder.
  final DiscoverPictureOf pictureOf;

  /// Ob „Spielen“ an ist.
  final bool hasGames;

  /// Lädt nach, was an der Verbindung scheiterte.
  final VoidCallback onRetry;

  /// Anlässe, die in diesem Stand der App nicht erscheinen dürfen.
  final Set<NewsKind> blockedNews;

  /// Steigt, wenn der Reiter erneut angetippt wird: dann nach oben.
  final int overviewRequests;

  /// Kennung des Stadtnamens, für Tests.
  static const Key cityKey = DiscoverContentView.cityKey;

  /// Kennung der Zeile „kein Netz“, für Tests.
  static const Key missingKey = DiscoverContentView.missingKey;

  /// „Nochmal versuchen“, für Tests.
  static const Key retryKey = DiscoverContentView.retryKey;

  /// Kennung der Tür am Ende, für Tests.
  static const Key doorKey = DiscoverContentView.doorKey;

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage> {
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(DiscoverPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.overviewRequests != oldWidget.overviewRequests &&
        _scroll.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(0);
      } else {
        unawaited(
          _scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () async =>
            ref.read(discoverMixProvider.notifier).reshuffle(),
        child: DiscoverContentView(
          scrollController: _scroll,
          // Ein verdeckter Reiter hält seine Ticker an.
          isShown: TickerMode.valuesOf(context).enabled,
          citySlug: widget.citySlug,
          cityName: widget.cityName,
          onOpenCities: widget.onOpenCities,
          onOpen: widget.onOpen,
          pictureOf: widget.pictureOf,
          hasGames: widget.hasGames,
          onRetry: widget.onRetry,
          blockedNews: widget.blockedNews,
        ),
      ),
    ),
  );
}
