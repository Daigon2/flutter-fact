/// Das Vollbild der Geschichte des Tages, `DailyStorySheet` in
/// `daily-story.jsx:504-1056` am Stand `e24d67d` (P22).
///
/// Ratefrage, Stempel, kurze Geschichte, Woche und Statistik, danach
/// „Nächste Geschichte“ quer durch die Städte. Seit P64 auch Reiseliste,
/// „Mehr über …“, „Mehr aus einer Stadt“ und der Hinweis zum gesammelten
/// Fakt (`docs/rebuild/p64-daily.md`). Seit P94 „Teilen“ als Link (J49).
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/localization/number_text.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_session.dart';
import 'package:fact_app/features/daily/domain/daily_stats.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_city_extras.dart';
import 'package:fact_app/features/daily/presentation/daily_header.dart';
import 'package:fact_app/features/daily/presentation/daily_red_button.dart';
import 'package:fact_app/features/daily/presentation/daily_share_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Vollbild.
class DailyPage extends ConsumerWidget {
  /// Erzeugt das Vollbild.
  const DailyPage({
    required this.onClose,
    required this.onBackToMap,
    this.backLabel,
    this.onOpenCity,
    this.creditBuilder,
    super.key,
  });

  /// Der Bildnachweis zum Bild im Kopf (P95), aus der App-Komposition.
  final Widget? Function(BuildContext context, String cityId)? creditBuilder;

  /// Öffnet eine Stadt aus „Mehr über …“ oder der Reiseliste: ihr Intro,
  /// ohne Intro die Karte dort. Kommt aus der App-Komposition (P64).
  final ValueChanged<String>? onOpenCity;

  /// Schließen.
  final VoidCallback onClose;

  /// Der Ausgang am Ende des Feeds.
  final VoidCallback onBackToMap;

  /// Seine Beschriftung, `null`: „Zurück zur Karte“. Wer von woanders kommt,
  /// geht dorthin zurück.
  final String? backLabel;

  /// Kennungen für Tests.
  static const Key retryLoadKey = Key('daily-retry-load');

  /// „Noch einmal senden“.
  static const Key retryActionKey = Key('daily-retry-action');

  /// „Nächste Geschichte“.
  static const Key nextKey = Key('daily-next');

  /// „Direkt lesen“.
  static const Key skipKey = Key('daily-skip');

  /// „Teilen“ unter der aufgelösten Geschichte (P94).
  static const Key shareKey = DailyShareButton.buttonKey;

  /// Die Leiste hinter Uhr und ×, sobald der Kopf weggescrollt ist (P121).
  static const Key topBarKey = Key('daily-top-bar');

  /// Die Geschichte nach der Auflösung.
  static const Key storyKey = Key('daily-story');

  /// Eine Möglichkeit.
  static Key choiceKey(String id) => Key('daily-choice-$id');

  /// `dailyNextIn 0.32s`.
  static const Duration nextDuration = Duration(milliseconds: 320);

  /// Grün der Quelle, `GREEN` in `daily-story.jsx:613`.
  static const Color green = Color(0xFF16A34A);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DailyKey key = (
      account: ref.watch(dailyAccountProvider),
      languageCode: ref.watch(appLanguageProvider).code,
    );
    final DailySessionState state = ref.watch(dailySessionProvider(key));
    final DailySession session = ref.read(dailySessionProvider(key).notifier);
    final AppStrings strings = ref.watch(appStringsProvider);
    final DailyWalk? walk = state.walk;
    final DailyCard? card = walk?.card;
    final bool shown =
        card != null &&
        walk!.canAdvance &&
        state.reveals.containsKey(card.question.storyId);
    final DailyCard? ahead = shown ? walk.advance().card : null;

    Widget plain(Widget child, {String kicker = 'daily.kicker'}) => ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        DailyHeader(kicker: strings.text(kicker)),
        child,
      ],
    );

    return Scaffold(
      backgroundColor: context.factColors.bg,
      // Der Knopf unten liegt über der Geschichte und blendet sie aus.
      extendBody: true,
      bottomNavigationBar: ahead == null
          ? null
          : _NextBar(card: ahead, onPressed: state.busy ? null : session.next),
      body: _PinnedClose(
        onClose: onClose,
        label: strings.text('daily.close'),
        child: switch (state.phase) {
          DailyPhase.loading => plain(
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          DailyPhase.failed => plain(
            _Message(
              text: ref.watch(failedTextProvider('daily.loadFailed')),
              action: TextButton(
                key: retryLoadKey,
                onPressed: session.reload,
                child: Text(strings.text('creator.locationRetry')),
              ),
            ),
          ),
          DailyPhase.ready when card == null => _End(
            state: state,
            onBackToMap: onBackToMap,
            backLabel: backLabel ?? strings.text('daily.feed.endCta'),
            onOpenCity: onOpenCity,
            creditBuilder: creditBuilder,
          ),
          DailyPhase.ready => _CardView(
            // Eine neue Geschichte beginnt oben und ohne alten Zustand
            // (`key={story.id}`, `scrollTop = 0`).
            key: ValueKey<String>('daily-card-${card!.question.storyId}'),
            state: state,
            session: session,
            isLast: shown && ahead == null,
            onBackToMap: onBackToMap,
            backLabel: backLabel ?? strings.text('daily.feed.endCta'),
            onOpenCity: onOpenCity,
            creditBuilder: creditBuilder,
          ),
        },
      ),
    );
  }
}

/// Das × bleibt stehen, der Rest scrollt darunter durch (P121, E-514).
///
/// Ist der Kopf mit dem Bild weg, liegt hinter dem × eine Leiste in der Farbe
/// der Seite. Ohne sie liefe der Text durch Uhr und Akkuanzeige.
class _PinnedClose extends StatefulWidget {
  const _PinnedClose({
    required this.child,
    required this.onClose,
    required this.label,
  });

  final Widget child;
  final VoidCallback onClose;
  final String label;

  @override
  State<_PinnedClose> createState() => _PinnedCloseState();
}

class _PinnedCloseState extends State<_PinnedClose> {
  /// Abstand des × nach oben, unter der Statusleiste. Sichtbar 44, für den
  /// Finger 48.
  static const double _inset = 6;
  static const double _button = 48;

  bool _isPastHeader = false;

  double get _barHeight =>
      MediaQuery.paddingOf(context).top + _inset + _button + _inset;

  bool _onMetrics(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) {
      return false;
    }
    final bool past = metrics.pixels > DailyHeader.height - _barHeight;
    if (past != _isPastHeader) {
      setState(() => _isPastHeader = past);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final double top = MediaQuery.paddingOf(context).top;
    final Color bg = context.factColors.bg;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (ScrollMetricsNotification n) =>
          n.depth == 0 && _onMetrics(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (ScrollUpdateNotification n) =>
            n.depth == 0 && _onMetrics(n.metrics),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            widget.child,
            if (_isPastHeader)
              Positioned(
                key: DailyPage.topBarKey,
                top: 0,
                left: 0,
                right: 0,
                height: _barHeight,
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value:
                      ThemeData.estimateBrightnessForColor(bg) ==
                          Brightness.dark
                      ? SystemUiOverlayStyle.light
                      : SystemUiOverlayStyle.dark,
                  child: ColoredBox(color: bg),
                ),
              ),
            Positioned(
              top: top + _inset,
              right: 10,
              child: IconButton(
                tooltip: widget.label,
                onPressed: widget.onClose,
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(44),
                  backgroundColor: const Color(0x730E0B09),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.close, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `cubic-bezier(.2,.8,.2,1)`, die Kurve aller Bewegungen dieses Blatts.
const Cubic _ease = Cubic(0.2, 0.8, 0.2, 1);

/// „Nächste Geschichte“, immer erreichbar, sobald die Geschichte da ist
/// (`daily-story.jsx:1022-1042`).
class _NextBar extends ConsumerWidget {
  const _NextBar({required this.card, required this.onPressed});

  final DailyCard card;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final Color bg = context.factColors.bg;
    final DailyQuestion question = card.question;
    // „Rätselstadt“ nur, wenn auch gefragt wird. Eine Lese-Karte nennt die
    // Stadt gleich oben, und vorher weiß sie die App nicht (P121, E-510).
    final String? city = question.format == DailyFormat.city
        ? card.isReadCard
              ? null
              : strings.text('daily.mystery')
        : ref
              .watch(dailyCitiesProvider)[question.cityId]
              ?.nameIn(ref.watch(appLanguageProvider).code);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0, 0.38],
          colors: <Color>[bg.withValues(alpha: 0), bg],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.paddingOf(context).bottom + 16,
        ),
        child: DailyRedButton(
          key: DailyPage.nextKey,
          minHeight: 56,
          radius: 16,
          onPressed: onPressed,
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: <Widget>[
              WholeWordText(
                strings.text('daily.next'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17.5),
              ),
              // Bei großer Schrift ohne die Stadt, sonst nähme der Knopf auf
              // kleinen Geräten ein Drittel der Seite ein.
              if (city != null &&
                  MediaQuery.textScalerOf(context).scale(10) <= 14)
                WholeWordText(
                  city.toUpperCase(),
                  style: FactTypography.mono.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                    letterSpacing: 0.9,
                  ),
                ),
              // Der Pfeil fiele dann in eine eigene Zeile (P121, E-622).
              if (MediaQuery.textScalerOf(context).scale(10) <= 14)
                SymbolIcon(
                  TextSymbols.arrow,
                  size: MediaQuery.textScalerOf(context).scale(22),
                  colors: SymbolColors.ink(Colors.white),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            WholeWordText(
              text,
              textAlign: TextAlign.center,
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                height: 1.45,
                color: colors.ink2,
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// Das Ende des Vorrats: kein stummes Ende, sondern klare Auskunft und ein
/// Ausgang (`daily-story.jsx:1003-1014`).
class _EndCard extends ConsumerWidget {
  const _EndCard({required this.onBackToMap, required this.backLabel});

  final VoidCallback onBackToMap;
  final String backLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WholeWordText(
            strings.text('daily.feed.end'),
            textAlign: TextAlign.center,
            style: FactTypography.emphasis.copyWith(
              fontSize: 17,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 12),
          DailyRedButton(
            minHeight: 50,
            fontSize: 16,
            onPressed: onBackToMap,
            child: Text(backLabel, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// Nichts Offenes mehr beim Öffnen (`mode === 'empty'`).
class _End extends ConsumerWidget {
  const _End({
    required this.state,
    required this.onBackToMap,
    required this.backLabel,
    required this.onOpenCity,
    required this.creditBuilder,
  });

  final DailySessionState state;
  final VoidCallback onBackToMap;
  final String backLabel;
  final ValueChanged<String>? onOpenCity;
  final Widget? Function(BuildContext context, String cityId)? creditBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final DailyStats? stats = state.stats;
    final bool nothingEver = stats == null || stats.played == 0;
    final DailyEntry? today = state.walk?.today;
    return ListView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 28,
      ),
      children: <Widget>[
        DailyHeader(
          kicker: strings.text(
            nothingEver ? 'daily.kicker' : 'daily.feed.kicker',
          ),
          cityId: today?.question.cityId ?? today?.reveal?.cityId,
          creditBuilder: creditBuilder,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (nothingEver)
                _Message(
                  text: strings.text('daily.none'),
                  action: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: DailyRedButton(
                      minHeight: 50,
                      fontSize: 16,
                      onPressed: onBackToMap,
                      child: Text(backLabel, textAlign: TextAlign.center),
                    ),
                  ),
                )
              else ...<Widget>[
                _EndCard(onBackToMap: onBackToMap, backLabel: backLabel),
                _StatsView(stats: stats),
              ],
              DailyWishList(onOpenCity: onOpenCity),
            ],
          ),
        ),
      ],
    );
  }
}

class _CardView extends ConsumerStatefulWidget {
  const _CardView({
    required this.state,
    required this.session,
    required this.isLast,
    required this.onBackToMap,
    required this.backLabel,
    required this.onOpenCity,
    required this.creditBuilder,
    super.key,
  });

  final DailySessionState state;
  final DailySession session;

  /// Ist nach dieser Geschichte nichts mehr offen?
  final bool isLast;
  final VoidCallback onBackToMap;
  final String backLabel;
  final ValueChanged<String>? onOpenCity;
  final Widget? Function(BuildContext context, String cityId)? creditBuilder;

  @override
  ConsumerState<_CardView> createState() => _CardViewState();
}

class _CardViewState extends ConsumerState<_CardView>
    with SingleTickerProviderStateMixin {
  /// Der Wert des Reglers, `null` bis er bewegt wurde. Die Quelle hat keinen
  /// Startwert, weil die Mitte einmal genau auf der Lösung lag (`:550`).
  num? _guess;

  final ScrollController _scroll = ScrollController();
  final GlobalKey _result = GlobalKey();
  double _swipe = 0;

  /// Die Pause, bevor die Geschichte ins Bild rückt (`setTimeout(…, 700)`).
  late final AnimationController _beforeScroll;

  @override
  void initState() {
    super.initState();
    _beforeScroll = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..addStatusListener(_showResult);
  }

  @override
  void didUpdateWidget(_CardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String? stamped = widget.state.stampFor;
    if (stamped != null && stamped != oldWidget.state.stampFor) {
      _feelResult(stamped);
      unawaited(_beforeScroll.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _beforeScroll.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Nur so weit, dass die Überschrift der Geschichte sichtbar wird; die
  /// eigene Antwort bleibt oben noch im Blick (`:640-647`).
  void _showResult(AnimationStatus status) {
    final RenderObject? box = _result.currentContext?.findRenderObject();
    if (status != AnimationStatus.completed ||
        box == null ||
        !_scroll.hasClients) {
      return;
    }
    final ScrollPosition position = _scroll.position;
    final double target =
        (RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset -
                position.viewportDimension * 0.38)
            .clamp(0, position.maxScrollExtent);
    if (target <= position.pixels) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      unawaited(
        position.animateTo(
          target,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        ),
      );
    }
  }

  /// Kurz spürbar, ob es stimmte (P131e, `daily-story.jsx:631`). Überspringen
  /// ist keine Antwort und bleibt still.
  void _feelResult(String answered) {
    final bool? correct = widget.state.walk?.recordFor(answered)?.correct;
    if (correct != null) {
      reportDetached(
        correct
            ? HapticFeedback.successNotification()
            : HapticFeedback.mediumImpact(),
        origin: 'daily.haptics',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final DailySessionState state = widget.state;
    final DailyWalk walk = state.walk!;
    final DailyCard card = walk.card!;
    final DailyQuestion question = card.question;
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final DailyRecord? record = walk.recordFor(question.storyId);
    final DailyReveal? reveal = state.reveals[question.storyId];
    final bool answered = record != null;
    final String? cityId = reveal?.cityId ?? question.cityId ?? record?.cityId;
    final bool still = MediaQuery.disableAnimationsOf(context);

    final Widget list = ListView(
      controller: _scroll,
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 28,
      ),
      children: <Widget>[
        DailyHeader(
          kicker: strings.text(
            card.isToday
                ? 'daily.kicker'
                : card.inCity
                ? 'daily.cities.kicker'
                : 'daily.feed.kicker',
          ),
          cityId: cityId,
          hidesCity: question.format == DailyFormat.city && !answered,
          stamp: record == null ? null : _stampOf(record, question, strings),
          animatesStamp: state.stampFor == question.storyId,
          creditBuilder: widget.creditBuilder,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (state.storyGone)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: WholeWordText(
                    strings.text('daily.gone'),
                    style: FactTypography.bodyText.copyWith(
                      color: colors.ink3Text,
                    ),
                  ),
                ),
              if (!card.isReadCard) ...<Widget>[
                WholeWordText(
                  strings
                      .text('daily.fmt.${question.format.code}')
                      .toUpperCase(),
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 11,
                    letterSpacing: 1.5,
                    color: colors.redText,
                  ),
                ),
                const SizedBox(height: 6),
                WholeWordText(
                  question.question,
                  style: FactTypography.heading.copyWith(
                    fontSize: 20,
                    height: 1.3,
                    color: colors.ink,
                  ),
                ),
                if (question.format == DailyFormat.estimate)
                  _estimate(question, record, reveal, strings, colors)
                else ...<Widget>[
                  const SizedBox(height: 16),
                  ..._choices(question, record, reveal, state, strings, colors),
                ],
                if (!answered)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      child: TextButton(
                        key: DailyPage.skipKey,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          foregroundColor: colors.ink2,
                          textStyle: FactTypography.bodyText.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        onPressed: state.busy ? null : widget.session.skip,
                        child: Text(strings.text('daily.skip')),
                      ),
                    ),
                  ),
              ],
              if (state.busy)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: LinearProgressIndicator(),
                ),
              if (state.actionFailure != null && !state.busy)
                _Message(
                  text: ref.watch(failedTextProvider('daily.sendFailed')),
                  action: TextButton(
                    key: DailyPage.retryActionKey,
                    onPressed: widget.session.retry,
                    child: Text(strings.text('creator.locationRetry')),
                  ),
                ),
              if (record != null && reveal != null)
                _Reveal(
                  key: _result,
                  // Lese-Karten stehen gleich da (`readMode`).
                  animates: !card.isReadCard && !still,
                  child: Padding(
                    padding: EdgeInsets.only(top: card.isReadCard ? 0 : 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (!card.isReadCard)
                          ?_resultLine(
                            record,
                            question,
                            reveal,
                            strings,
                            colors,
                          ),
                        const SizedBox(height: 8),
                        _story(reveal, strings, colors),
                        DailyStoryCityActions(
                          cityId: cityId,
                          factId: reveal.factId,
                          onOpenCity: widget.onOpenCity,
                          share: DailyShareButton(
                            question: question,
                            record: record,
                            reveal: reveal,
                          ),
                        ),
                        if (state.stats case final DailyStats stats)
                          _StatsView(stats: stats),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Erst nach der Auflösung, wie „Nächste Geschichte“ (P64): sonst ließe
        // sich die Frage von heute ohne Eintrag überspringen.
        if (record != null && reveal != null)
          DailyCityStrip(
            choices: walk.cityChoices,
            selected: walk.cityFilter,
            onPick: widget.session.pickCity,
            onClear: widget.session.clearCity,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DailyWishList(onOpenCity: widget.onOpenCity),
              if (widget.isLast)
                _EndCard(
                  onBackToMap: widget.onBackToMap,
                  backLabel: widget.backLabel,
                ),
            ],
          ),
        ),
      ],
    );

    return GestureDetector(
      // Nach links wischen: nächste Geschichte, erst nach der Auflösung
      // (`onTouchEnd`, `:684-690`).
      onHorizontalDragStart: !walk.canAdvance ? null : (_) => _swipe = 0,
      onHorizontalDragUpdate: !walk.canAdvance
          ? null
          : (DragUpdateDetails details) => _swipe += details.delta.dx,
      onHorizontalDragEnd: !walk.canAdvance
          ? null
          : (_) {
              if (_swipe < -70 && !widget.isLast) {
                unawaited(widget.session.next());
              }
            },
      child: card.isToday || card.inCity || still
          ? list
          // `dailyNextIn 0.32s`: die nächste Geschichte kommt von rechts.
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: DailyPage.nextDuration,
              curve: _ease,
              builder: (BuildContext context, double t, Widget? child) =>
                  Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(36 * (1 - t), 0),
                      child: child,
                    ),
                  ),
              child: list,
            ),
    );
  }

  Widget _story(DailyReveal reveal, AppStrings strings, FactColors colors) =>
      Column(
        key: DailyPage.storyKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            child: WholeWordText(
              reveal.title,
              style: FactTypography.emphasis.copyWith(
                fontSize: 25,
                height: 1.15,
                letterSpacing: -0.25,
                color: colors.ink,
              ),
            ),
          ),
          const SizedBox(height: 10),
          WholeWordText(
            reveal.body,
            style: FactTypography.bodyEmphasis.copyWith(
              fontSize: 16,
              height: 1.6,
              color: colors.ink,
            ),
          ),
          if (reveal.source.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            WholeWordText(
              '${strings.text('daily.source')}: ${reveal.source}',
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                letterSpacing: 0.44,
                color: colors.ink3Text,
              ),
            ),
          ],
        ],
      );

  List<Widget> _choices(
    DailyQuestion question,
    DailyRecord? record,
    DailyReveal? reveal,
    DailySessionState state,
    AppStrings strings,
    FactColors colors,
  ) {
    final bool answered = record != null;
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final String? pendingChoice = state.pending?.storyId == question.storyId
        ? state.pending?.choiceId
        : null;
    return <Widget>[
      for (final (int index, DailyChoice choice) in question.choices.indexed)
        Padding(
          padding: EdgeInsets.only(
            bottom: index == question.choices.length - 1 ? 0 : 10,
          ),
          child: Builder(
            builder: (BuildContext context) {
              final bool isAnswer =
                  answered && reveal?.correctChoiceId == choice.id;
              final bool isMine =
                  record?.choiceId == choice.id || pendingChoice == choice.id;
              final bool odd = question.format == DailyFormat.odd;
              Color border = colors.border;
              Color ink = colors.ink3Text;
              Color fill = colors.surface;
              ({AppSymbol symbol, String? text, String spoken})? badge;
              if (isAnswer) {
                // Grün auch für das Erfundene (P121, E-559): es ist die
                // gesuchte Antwort. Die Quelle malt es rot, und wer richtig
                // lag, glaubte sich im Irrtum.
                border = DailyPage.green;
                ink = dailyGreenText(context);
                fill = Color.alphaBlend(const Color(0x1A16A34A), colors.bg);
                final String right = strings.text('daily.res.right');
                final String? fake = odd
                    ? strings.text('daily.badge.fake')
                    : null;
                badge = (
                  symbol: TextSymbols.check,
                  text: fake,
                  spoken: fake == null ? right : '$right: $fake',
                );
              } else if (isMine) {
                border = colors.ink3;
                final String mine = strings.text('daily.badge.mine');
                badge = answered
                    ? (
                        symbol: TextSymbols.cross,
                        text: mine,
                        spoken: '$mine: ${strings.text('daily.res.wrong')}',
                      )
                    : null;
              }
              final TextStyle style = FactTypography.bodyText.copyWith(
                fontSize: 15.5,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: colors.ink,
              );
              return AnimatedOpacity(
                // Die Quelle nimmt 0,55; damit wäre die Schrift unter 4,5 : 1.
                opacity: answered && !isAnswer && !isMine ? 0.62 : 1,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    boxShadow: <BoxShadow>[
                      if (!answered && isLight)
                        const BoxShadow(
                          color: Color(0x0F1A1208),
                          offset: Offset(0, 2),
                        ),
                    ],
                  ),
                  child: OutlinedButton(
                    key: DailyPage.choiceKey(choice.id),
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      minimumSize: const Size.fromHeight(54),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      side: BorderSide(color: border, width: 1.5),
                      backgroundColor: fill,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(14)),
                      ),
                    ),
                    onPressed: answered || state.busy
                        ? null
                        : () => widget.session.choose(choice.id),
                    child: Row(
                      spacing: 10,
                      children: <Widget>[
                        Expanded(
                          child: WholeWordText(choice.label, style: style),
                        ),
                        if (badge != null) _badge(context, badge, ink),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
    ];
  }

  /// Haken oder Kreuz an einer Antwort. Der Vorleser hört, was es heißt.
  Widget _badge(
    BuildContext context,
    ({AppSymbol symbol, String? text, String spoken}) badge,
    Color ink,
  ) => Semantics(
    label: badge.spoken,
    excludeSemantics: true,
    child: switch (badge.text) {
      final String text => SymbolText(
        text,
        symbol: badge.symbol,
        style: FactTypography.emphasis.copyWith(
          fontSize: 12,
          letterSpacing: 0.4,
          color: ink,
        ),
      ),
      null => SymbolIcon(
        badge.symbol,
        size: MediaQuery.textScalerOf(context).scale(17),
        colors: SymbolColors.ink(ink),
      ),
    },
  );

  Widget _estimate(
    DailyQuestion question,
    DailyRecord? record,
    DailyReveal? reveal,
    AppStrings strings,
    FactColors colors,
  ) {
    final num min = question.minimum ?? 0;
    final num max = question.maximum ?? 100;
    final num step = question.step ?? 1;
    final bool answered = record != null;
    final num? shown = answered ? record.number : _guess;
    final num? expected = answered ? reveal?.expectedNumber : null;
    final int steps = ((max - min) / step).round();
    num snap(num value) {
      final num snapped = min + ((value - min) / step).round() * step;
      return snapped.clamp(min, max);
    }

    void nudge(int direction) {
      final num base = _guess ?? snap((min + max) / 2 + step * 3);
      setState(() => _guess = snap(base + direction * step));
    }

    // `stepBtn`, 44 × 44 mit „−“ und „+“.
    Widget stepButton(int direction, String label) => Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: widget.state.busy ? null : () => nudge(direction),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          fixedSize: const Size.square(44),
          minimumSize: const Size.square(44),
          padding: EdgeInsets.zero,
          backgroundColor: colors.surface,
          foregroundColor: colors.ink,
          side: BorderSide(color: colors.border, width: 1.5),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
        onPressed: widget.state.busy ? null : () => nudge(direction),
        child: Text(
          direction < 0 ? '−' : '+',
          textScaler: TextScaler.noScaling,
          style: FactTypography.emphasis.copyWith(fontSize: 22, height: 1),
        ),
      ),
    );

    TextStyle scale() =>
        FactTypography.mono.copyWith(fontSize: 11, color: colors.ink3Text);
    const double thumb = 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 14,
          children: <Widget>[
            if (!answered) stepButton(-1, strings.text('daily.estimate.less')),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 150),
                child: Column(
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: WholeWordText(
                        shown == null ? '?' : strings.number(shown),
                        style: FactTypography.displayTitle.copyWith(
                          fontSize: 40,
                          height: 1.2,
                          letterSpacing: -0.4,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    if (question.unit case final String unit)
                      WholeWordText(
                        unit,
                        textAlign: TextAlign.center,
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 14,
                          color: colors.ink2,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (!answered) stepButton(1, strings.text('daily.estimate.more')),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 44,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) =>
                Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: Semantics(
                        label: question.question,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: colors.red,
                            inactiveTrackColor: colors.border2,
                            disabledActiveTrackColor: colors.red.withValues(
                              alpha: 0.5,
                            ),
                            disabledInactiveTrackColor: colors.border2,
                            thumbColor: colors.red,
                            disabledThumbColor: colors.ink3,
                            trackHeight: 5,
                            tickMarkShape: SliderTickMarkShape.noTickMark,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: thumb,
                              disabledThumbRadius: thumb,
                            ),
                            overlayShape: SliderComponentShape.noOverlay,
                          ),
                          child: Slider(
                            value: (shown ?? min).toDouble(),
                            min: min.toDouble(),
                            max: max.toDouble(),
                            divisions: steps > 0 && steps <= 2000
                                ? steps
                                : null,
                            semanticFormatterCallback: (double value) =>
                                '${strings.number(snap(value))} '
                                '${question.unit ?? ''}',
                            onChanged: answered || widget.state.busy
                                ? null
                                : (double value) =>
                                      setState(() => _guess = snap(value)),
                          ),
                        ),
                      ),
                    ),
                    // Der richtige Wert als grüner Strich auf der Skala.
                    if (expected != null && max > min)
                      Positioned(
                        left:
                            thumb -
                            1.5 +
                            (constraints.maxWidth - 2 * thumb) *
                                ((expected - min) / (max - min)).clamp(0, 1),
                        top: 0,
                        bottom: 0,
                        width: 3,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: DailyPage.green,
                            borderRadius: BorderRadius.all(Radius.circular(2)),
                          ),
                        ),
                      ),
                  ],
                ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            WholeWordText(strings.number(min), style: scale()),
            WholeWordText(strings.number(max), style: scale()),
          ],
        ),
        if (!answered) ...<Widget>[
          if (_guess == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: WholeWordText(
                strings.text('daily.estimate.hint'),
                textAlign: TextAlign.center,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 13,
                  color: colors.ink3Text,
                ),
              ),
            ),
          const SizedBox(height: 16),
          DailyRedButton(
            onPressed: _guess == null || widget.state.busy
                ? null
                : () => widget.session.estimate(_guess!),
            child: Text(
              strings.text('daily.estimate.cta'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }

  /// RICHTIG / KNAPP DANEBEN / ERWISCHT / NICHT GANZ / GELESEN (`:688-695`).
  /// Der Stempel ist auch im Dunkeln cremefarben, die Farben sind deshalb
  /// immer die lesbaren des hellen Aussehens. Lese-Karten haben keinen.
  static DailyStamp? _stampOf(
    DailyRecord record,
    DailyQuestion question,
    AppStrings strings,
  ) {
    if (record.action == DailyAction.read) {
      return null;
    }
    const FactColors light = FactColors.light;
    final (String key, Color color) = switch (record) {
      DailyRecord(correct: null) => ('daily.stamp.read', light.ink3Text),
      DailyRecord(correct: true) => (
        'daily.stamp.right',
        const Color(0xFF166534),
      ),
      DailyRecord(near: true) => ('daily.stamp.near', light.goldText),
      _ when question.format == DailyFormat.odd => (
        'daily.stamp.caught',
        light.redText,
      ),
      _ => ('daily.stamp.wrong', light.redText),
    };
    return (text: strings.text(key).toUpperCase(), color: color);
  }

  /// Die Zeile über der Geschichte (`resultLine`, `:803-816`).
  ///
  /// Anders als dort steht sie auch bei „Richtig!“ da (P121, E-559): der
  /// Stempel oben rutscht aus dem Bild, sobald die Geschichte aufrückt.
  Widget? _resultLine(
    DailyRecord record,
    DailyQuestion question,
    DailyReveal reveal,
    AppStrings strings,
    FactColors colors,
  ) {
    if (record.action == DailyAction.read) {
      return null;
    }
    String? label(String? id) {
      for (final DailyChoice choice in question.choices) {
        if (choice.id == id) {
          return choice.label;
        }
      }
      return null;
    }

    final num? guessed = record.number;
    final String? compared =
        question.format == DailyFormat.estimate && guessed != null
        ? strings.text(
            'daily.res.estimate',
            params: <String, String>{
              'you': strings.number(guessed),
              'real': reveal.answerLabel ?? '',
            },
          )
        : null;
    if (record.correct ?? false) {
      return SymbolText(
        <String>[strings.text('daily.stamp.right'), ?compared].join(' '),
        symbol: TextSymbols.check,
        style: FactTypography.emphasis.copyWith(
          fontSize: 15,
          color: dailyGreenText(context),
        ),
      );
    }

    final String text = switch (question.format) {
      DailyFormat.estimate =>
        compared ??
            strings.text(
              'daily.res.answer',
              params: <String, String>{'a': reveal.answerLabel ?? ''},
            ),
      DailyFormat.odd => strings.text(
        'daily.res.odd',
        params: <String, String>{'a': label(reveal.correctChoiceId) ?? ''},
      ),
      _ => strings.text(
        'daily.res.answer',
        params: <String, String>{'a': label(reveal.correctChoiceId) ?? ''},
      ),
    };
    return WholeWordText(
      text,
      style: FactTypography.bodyText.copyWith(fontSize: 14, color: colors.ink2),
    );
  }
}

/// `cityInviteIn 0.4s`: die Geschichte steigt von unten auf.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.animates, required this.child, super.key});

  final bool animates;
  final Widget child;

  @override
  Widget build(BuildContext context) => !animates
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 400),
          curve: _ease,
          builder: (BuildContext context, double t, Widget? child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 16 * (1 - t)),
              child: Transform.scale(scale: 0.97 + 0.03 * t, child: child),
            ),
          ),
          child: child,
        );
}

/// „Deine Woche“ und drei Zahlen (`:930-965`).
class _StatsView extends ConsumerWidget {
  const _StatsView({required this.stats});

  final DailyStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final List<String> letters = strings.text('daily.week.letters').split(',');
    final int days = stats.week.where((bool d) => d).length;
    final TextStyle labelStyle = FactTypography.bodyText.copyWith(
      fontSize: 12,
      color: colors.ink3Text,
    );
    final List<({String value, String label})> numbers =
        <({String value, String label})>[
          (value: '${stats.played}', label: strings.text('daily.stats.played')),
          (
            value: switch (stats.rate) {
              final int rate => percentText(rate, strings.language),
              null => '–',
            },
            label: strings.text('daily.stats.rate'),
          ),
          (
            value: '${stats.cities}',
            label: strings.text(
              stats.cities == 1 ? 'daily.stats.cityOne' : 'daily.stats.cities',
            ),
          ),
        ];
    Widget value(String text) => WholeWordText(
      text,
      style: FactTypography.displayTitle.copyWith(
        fontSize: 22,
        color: colors.ink,
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 26),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DailySectionLabel(strings.text('daily.week.title')),
          const SizedBox(height: 10),
          Semantics(
            label: strings.text(
              'daily.week.aria',
              params: <String, String>{'n': '$days'},
            ),
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                for (int i = 0; i < 7; i++)
                  Column(
                    children: <Widget>[
                      _DayDot(
                        isDone: stats.week[i],
                        isAhead: i > stats.todayIndex,
                      ),
                      const SizedBox(height: 5),
                      WholeWordText(
                        i < letters.length ? letters[i] : '',
                        style: FactTypography.mono.copyWith(
                          fontSize: 11,
                          fontWeight: i == stats.todayIndex
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i == stats.todayIndex
                              ? colors.ink
                              : colors.ink3Text,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              const double gap = 8;
              final double third = (constraints.maxWidth - 2 * gap) / 3;
              final bool fits = numbers.every(
                (({String value, String label}) number) =>
                    longestWordWidth(context, number.label, labelStyle) <=
                    third,
              );
              return fits
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: gap,
                      children: <Widget>[
                        for (final number in numbers)
                          Expanded(
                            child: Column(
                              children: <Widget>[
                                value(number.value),
                                WholeWordText(
                                  number.label,
                                  textAlign: TextAlign.center,
                                  style: labelStyle,
                                ),
                              ],
                            ),
                          ),
                      ],
                    )
                  // Bei großer Schrift je Zahl eine Zeile.
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final number in numbers)
                          Wrap(
                            spacing: gap,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              value(number.value),
                              WholeWordText(number.label, style: labelStyle),
                            ],
                          ),
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }
}

/// Ein Tag der Woche: gold mit „!“, sonst ein Ring, gestrichelt für die Tage,
/// die noch kommen.
class _DayDot extends StatelessWidget {
  const _DayDot({required this.isDone, required this.isAhead});

  static const double _size = 28;

  final bool isDone;
  final bool isAhead;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    if (isDone) {
      return Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.gold,
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Color(0xFFB8860B), offset: Offset(0, 2)),
          ],
        ),
        child: Text(
          '!',
          textScaler: TextScaler.noScaling,
          style: FactTypography.emphasis.copyWith(
            fontSize: 13,
            color: const Color(0xFF3D2F00),
          ),
        ),
      );
    }
    return SizedBox.square(
      dimension: _size,
      child: isAhead
          ? CustomPaint(
              painter: DashedBorderPainter(
                color: colors.border,
                strokeWidth: 2,
                borderRadius: const BorderRadius.all(
                  Radius.circular(_size / 2),
                ),
              ),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: colors.border, width: 2),
              ),
            ),
    );
  }
}
