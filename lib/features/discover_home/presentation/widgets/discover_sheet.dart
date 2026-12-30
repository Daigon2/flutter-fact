/// Das Blatt „Entdecken“ über der Karte (P173, S3): drei Raststufen, zu jeder
/// führen Ziehen und ein Knopf. Aussehen vorläufig, bis zur Skizze (S8).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/discover_home/domain/sheet_heights.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Steht in [stage] und meldet über [onStage], was jemand wünscht.
///
/// Damit sich beide nicht im Kreis rufen: Ein Knopf meldet nur, das Blatt
/// fährt erst, wenn [stage] sich ändert. Nach dem Ziehen meldet es nur eine
/// Stufe, auf der es ruht und die nicht schon gilt.
class DiscoverSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt.
  const DiscoverSheet({
    required this.stage,
    required this.onStage,
    required this.content,
    this.topRequests = 0,
    this.surfaceAnchor,
    this.pillAnchor,
    super.key,
  });

  /// Steigt der Zähler, rollt der Inhalt nach oben und das Blatt steht in
  /// [stage], auch wenn es gerade woanders hinfuhr.
  final int topRequests;

  /// Unter diesen Kennungen melden sich Fläche und Pille, damit die Karte
  /// ihnen ausweichen kann.
  final AnchorId? surfaceAnchor;

  /// Siehe [surfaceAnchor].
  final AnchorId? pillAnchor;

  /// Die gewünschte Stufe.
  final SheetStage stage;

  /// Meldet eine neue.
  final ValueChanged<SheetStage> onStage;

  /// Der Inhalt. Er rollt im übergebenen Controller, dann zieht er das Blatt
  /// mit.
  final ScrollableWidgetBuilder content;

  /// Die Blattfläche, für Tests wie die folgenden.
  static const Key surfaceKey = Key('discover-sheet');

  /// Der Griff.
  static const Key gripKey = Key('discover-sheet-grip');

  /// „Größer“.
  static const Key largerKey = Key('discover-sheet-larger');

  /// „Kleiner“.
  static const Key smallerKey = Key('discover-sheet-smaller');

  /// Die Pille „Entdecken“.
  static const Key pillKey = Key('discover-sheet-pill');

  /// Der Knopf „Karte“.
  static const Key toMapKey = Key('discover-sheet-to-map');

  /// Griff und Knöpfe, mindestens so groß zum Tippen.
  static const double tapSize = 48;

  /// Abstand der Pille zur Leiste.
  static const double pillGap = 12;

  @override
  ConsumerState<DiscoverSheet> createState() => _DiscoverSheetState();
}

class _DiscoverSheetState extends ConsumerState<DiscoverSheet> {
  static const Duration _moveTime = Duration(milliseconds: 280);

  /// Auf diesem Weg über „klein“ wird aus der Pille das Blatt.
  static const double _fadeWay = 60;

  final DraggableScrollableController _sheet = DraggableScrollableController();
  late final SheetStage _firstStage = widget.stage;
  ScrollController? _scroll;
  SheetHeights? _heights;

  /// Dieselbe Liste, solange sich nichts ändert: Eine neue ließe das
  /// SDK-Blatt neu einrasten.
  List<double>? _snapSizes;

  /// Wohin es gerade fährt. Unterwegs meldet es nichts.
  SheetStage? _target;

  /// Ob ein Finger es an Griff oder Pille zieht.
  bool _isHeld = false;

  @override
  void initState() {
    super.initState();
    _sheet.addListener(_onSize);
  }

  @override
  void didUpdateWidget(DiscoverSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool wantsTop = oldWidget.topRequests != widget.topRequests;
    if (wantsTop || oldWidget.stage != widget.stage) {
      _afterFrame(() {
        // Zurück mitten im Ziehen gilt, wie am Inhalt.
        _isHeld = false;
        _moveTo(_shown);
        // Danach: Die Fahrt hält jedes Rollen an.
        if (wantsTop) {
          _rollToTop();
        }
      });
    }
  }

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  /// Die gewünschte Stufe, wie sie auf diesem Bildschirm steht.
  SheetStage get _shown => _heights!.shown(widget.stage);

  double _share(SheetStage stage) =>
      (_heights!.of(stage) / _heights!.height).clamp(0, 1);

  double get _pixels =>
      (_sheet.isAttached ? _sheet.size : _share(_firstShown)) *
      _heights!.height;

  SheetStage get _firstShown => _heights!.shown(_firstStage);

  /// Während des Bauens darf sich das Blatt nicht bewegen.
  void _afterFrame(VoidCallback act) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _heights != null && _sheet.isAttached) {
          act();
        }
      });

  /// Verdeckt stehen die Ticker still, dann käme eine Fahrt nie an.
  bool get _canAnimate =>
      !MediaQuery.disableAnimationsOf(context) &&
      TickerMode.valuesOf(context).enabled;

  void _rollToTop() {
    final ScrollController scroll = _scroll!;
    if (!scroll.hasClients || scroll.offset <= 0) {
      return;
    }
    if (_canAnimate) {
      unawaited(
        scroll.animateTo(0, duration: _moveTime, curve: Curves.easeOutCubic),
      );
    } else {
      scroll.jumpTo(0);
    }
  }

  void _moveTo(SheetStage stage, {bool isAnimated = true}) {
    _target = stage;
    final double size = _share(stage);
    if (!isAnimated || _heights!.at(_pixels) == stage || !_canAnimate) {
      _sheet.jumpTo(size);
    } else {
      unawaited(
        _sheet.animateTo(size, duration: _moveTime, curve: Curves.easeOutCubic),
      );
    }
    _reportRest();
  }

  void _onSize() {
    final bool isBuilding =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    final bool isListDragged =
        _scroll!.hasClients && _scroll!.position.isScrollingNotifier.value;
    if (!isBuilding && !isListDragged) {
      _reportRest();
    }
  }

  void _reportRest() {
    final SheetStage? at = _heights!.at(_pixels);
    if (_isHeld || at == null || (_target != null && at != _target)) {
      return;
    }
    _target = null;
    if (at != _shown) {
      widget.onStage(at);
    }
  }

  /// Der Inhalt zieht das Blatt über das SDK. Nur dessen Anfang und Ende
  /// zählen, nicht das Wischen der Bühne darin.
  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0) {
      if (notification is ScrollStartNotification &&
          notification.dragDetails != null) {
        _target = null;
      } else if (notification is ScrollEndNotification) {
        _reportRest();
      }
    }
    return false;
  }

  /// Griff und Pille bewegen das Blatt selbst. Über die Liste ginge es nicht:
  /// Ist sie gerollt, rollte sie erst zurück.
  Widget _pullable(Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onVerticalDragStart: (_) {
      _isHeld = true;
      _target = null;
    },
    onVerticalDragUpdate: (DragUpdateDetails details) {
      if (_isHeld) {
        _sheet.jumpTo(
          (_sheet.size - details.primaryDelta! / _heights!.height).clamp(0, 1),
        );
      }
    },
    onVerticalDragEnd: (DragEndDetails details) {
      if (_isHeld) {
        _isHeld = false;
        _moveTo(
          _heights!.restingAt(
            _pixels,
            velocity: -(details.primaryVelocity ?? 0),
          ),
        );
      }
    },
    onVerticalDragCancel: () {
      if (_isHeld) {
        _isHeld = false;
        _moveTo(_heights!.restingAt(_pixels));
      }
    },
    child: child,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      if (constraints.maxHeight <= 0) {
        return const SizedBox.shrink();
      }
      final EdgeInsets padding = MediaQuery.paddingOf(context);
      _measure(
        SheetHeights(
          height: constraints.maxHeight,
          topInset: padding.top,
          bottomInset: padding.bottom,
        ),
      );
      return _build(context, padding.bottom);
    },
  );

  void _measure(SheetHeights next) {
    final double? before = _heights == null ? null : _share(_shown);
    _heights = next;
    final List<double>? snaps = next.stages.contains(SheetStage.medium)
        ? <double>[_share(SheetStage.medium)]
        : null;
    if (snaps?.single != _snapSizes?.single) {
      _snapSizes = snaps;
    }
    // Gedreht oder die Leiste ist gewachsen: dieselbe Stufe, neue Höhe.
    if (before != null && before != _share(_shown) && !_isHeld) {
      _afterFrame(() => _moveTo(_shown, isAnimated: false));
    }
  }

  Widget _build(BuildContext context, double barHeight) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final SheetStage shown = _shown;
    final SheetStage? smaller = _heights!.smaller(shown);
    // Voll liegt es über allem auf der Karte, auch für Vorleser.
    return BlockSemantics(
      blocking: shown == SheetStage.full,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: _share(_firstShown),
              minChildSize: _share(_heights!.stages.first),
              maxChildSize: _share(_heights!.stages.last),
              snap: true,
              snapSizes: _snapSizes,
              builder: (BuildContext context, ScrollController scroll) {
                _scroll = scroll;
                return _surface(context, strings, shown, scroll);
              },
            ),
          ),
          _floating(
            barHeight,
            fadesAway: true,
            anchor: widget.pillAnchor,
            _Pill(
              key: DiscoverSheet.pillKey,
              icon: Icons.explore_outlined,
              text: strings.text('tab.discover'),
              onTap: () => _show(_heights!.larger(SheetStage.small)),
            ),
          ),
          if (shown == SheetStage.full && smaller != null)
            _floating(
              barHeight,
              _Pill(
                key: DiscoverSheet.toMapKey,
                icon: Icons.map_outlined,
                text: strings.text('tab.map'),
                label: strings.text('hunt.backToMap'),
                onTap: () => _show(smaller),
              ),
            ),
        ],
      ),
    );
  }

  void _show(SheetStage? stage) {
    if (stage != null) {
      widget.onStage(stage);
    }
  }

  /// 0, solange nur die Pille da ist, 1, sobald das Blatt ganz deckt.
  double get _emerged {
    final double small = _heights!.of(SheetStage.small);
    final double above = _pixels - small;
    final double way = math.min(
      _fadeWay,
      _heights!.of(_heights!.stages.last) - small,
    );
    return above < 0.5 ? 0 : (above / way).clamp(0, 1);
  }

  /// Unten in der Mitte, knapp über der Leiste. Daneben liegt nichts, was
  /// Finger schluckt.
  Widget _floating(
    double barHeight,
    Widget pill, {
    bool fadesAway = false,
    AnchorId? anchor,
  }) {
    final Widget placed = _pullable(pill);
    return Positioned(
      left: 12,
      right: 12,
      bottom: barHeight + DiscoverSheet.pillGap,
      child: Center(
        heightFactor: 1,
        child: _anchored(
          anchor,
          fadesAway
              ? ListenableBuilder(
                  listenable: _sheet,
                  child: placed,
                  builder: (BuildContext context, Widget? child) => _Present(
                    share: 1 - _emerged,
                    isActive: _emerged == 0,
                    child: child,
                  ),
                )
              : placed,
        ),
      ),
    );
  }

  /// Außen um das Ausblenden: ein unsichtbarer Anker gälte als keiner.
  static Widget _anchored(AnchorId? id, Widget child) =>
      id == null ? child : AnchorTarget(anchorId: id, child: child);

  Widget _surface(
    BuildContext context,
    AppStrings strings,
    SheetStage shown,
    ScrollController scroll,
  ) {
    final MediaQueryData media = MediaQuery.of(context);
    final Widget page = MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(
          top: 0,
          // Das Ende des Inhalts bleibt über dem Knopf „Karte“.
          bottom: media.padding.bottom + SheetHeights.smallRoom,
        ),
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: <Widget>[
            _pullable(_header(strings, shown)),
            Expanded(child: widget.content(context, scroll)),
          ],
        ),
      ).inColumn(maxWidth: PageColumn.tiles),
    );
    final Widget surface = ListenableBuilder(
      listenable: _sheet,
      builder: (BuildContext context, Widget? child) =>
          _Present(share: _emerged, isActive: _emerged > 0, child: child),
      child: Material(
        key: DiscoverSheet.surfaceKey,
        color: context.factColors.bg,
        elevation: 8,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        // Unter „mittel“ wird es unten abgeschnitten statt gestaucht.
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double height = math.max(
              _heights!.of(SheetStage.medium),
              constraints.maxHeight,
            );
            return OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: height,
              maxHeight: height,
              child: page,
            );
          },
        ),
      ),
    );
    return _anchored(widget.surfaceAnchor, surface);
  }

  Widget _header(AppStrings strings, SheetStage shown) {
    final SheetStage? larger = _heights!.larger(shown);
    final SheetStage? smaller = _heights!.smaller(shown);
    final bool isFull = larger == null;
    final Widget grip = TapArea(
      key: DiscoverSheet.gripKey,
      behavior: HitTestBehavior.opaque,
      onTap: () => _show(larger ?? smaller),
      child: SizedBox(
        height: DiscoverSheet.tapSize,
        child: Center(
          child: Container(
            width: 40,
            height: 5,
            decoration: BoxDecoration(
              color: context.factColors.ink3,
              borderRadius: const BorderRadius.all(Radius.circular(3)),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: <Widget>[
          if (isFull)
            const SizedBox(width: DiscoverSheet.tapSize)
          else
            _RoundButton(
              key: DiscoverSheet.smallerKey,
              icon: Icons.expand_more,
              label: strings.text('discover.sheet.smaller'),
              onPressed: () => _show(smaller),
            ),
          Expanded(
            // Neben „größer“ hörte man dasselbe zweimal.
            child: isFull
                ? Semantics(
                    container: true,
                    button: true,
                    label: strings.text('discover.sheet.smaller'),
                    child: grip,
                  )
                : ExcludeSemantics(child: grip),
          ),
          if (isFull)
            const SizedBox(width: DiscoverSheet.tapSize)
          else
            _RoundButton(
              key: DiscoverSheet.largerKey,
              icon: Icons.expand_less,
              label: strings.text('discover.sheet.larger'),
              onPressed: () => _show(larger),
            ),
        ],
      ),
    );
  }
}

/// Blendet [child] ein. Nicht [isActive] ist es für Finger, Vorleser und
/// Tastatur weg, bleibt aber im Baum, damit Rollposition und Geste halten.
class _Present extends StatelessWidget {
  const _Present({
    required this.share,
    required this.isActive,
    required this.child,
  });

  final double share;
  final bool isActive;
  final Widget? child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !isActive,
    child: ExcludeSemantics(
      excluding: !isActive,
      child: ExcludeFocus(
        excluding: !isActive,
        child: Opacity(opacity: share, child: child),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, semanticLabel: label),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
        padding: EdgeInsets.zero,
        // Zu sehen sind 40, zu treffen 48.
        tapTargetSize: MaterialTapTargetSize.padded,
        backgroundColor: colors.surface2,
        foregroundColor: colors.ink,
      ),
    );
  }
}

/// Eine schwebende Pille mit Zeichen und Wort.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.text,
    required this.onTap,
    this.label,
    super.key,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  /// Was ein Vorleser sagt, sonst [text].
  final String? label;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    const BorderRadius round = BorderRadius.all(Radius.circular(999));
    return Semantics(
      container: true,
      button: true,
      label: label ?? text,
      excludeSemantics: true,
      onTap: onTap,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: DiscoverSheet.tapSize),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: round,
            border: Border.all(color: colors.border2),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.22),
                offset: Offset(0, 6),
                blurRadius: 18,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 20, color: colors.ink),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  text,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
