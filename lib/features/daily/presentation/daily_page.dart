/// Das Vollbild der Geschichte des Tages, `DailyStorySheet` in
/// `daily-story.jsx:504-1056` am Stand `e24d67d` (P22).
///
/// Ratefrage, Stempel, kurze Geschichte, Woche und Statistik, danach
/// „Nächste Geschichte“ quer durch die Städte. Seit P64 auch Reiseliste,
/// „Mehr über …“, „Mehr aus einer Stadt“ und der Hinweis zum gesammelten
/// Fakt (`docs/rebuild/p64-daily.md`). Seit P94 „Teilen“ als Link (J49).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_session.dart';
import 'package:fact_app/features/daily/domain/daily_stats.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_city_extras.dart';
import 'package:fact_app/features/daily/presentation/daily_number_text.dart';
import 'package:fact_app/features/daily/presentation/daily_share_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Vollbild.
class DailyPage extends ConsumerWidget {
  /// Erzeugt das Vollbild.
  const DailyPage({
    required this.onClose,
    required this.onBackToMap,
    this.onOpenCity,
    super.key,
  });

  /// Öffnet eine Stadt aus „Mehr über …“ oder der Reiseliste: ihr Intro,
  /// ohne Intro die Karte dort. Kommt aus der App-Komposition (P64).
  final ValueChanged<String>? onOpenCity;

  /// Schließen.
  final VoidCallback onClose;

  /// „Zurück zur Karte“ am Ende des Feeds.
  final VoidCallback onBackToMap;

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

  /// Die Geschichte nach der Auflösung.
  static const Key storyKey = Key('daily-story');

  /// Eine Möglichkeit.
  static Key choiceKey(String id) => Key('daily-choice-$id');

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
    final FactColors colors = context.factColors;
    final DailyCard? card = state.walk?.card;

    final Widget body = switch (state.phase) {
      DailyPhase.loading => const Center(child: CircularProgressIndicator()),
      DailyPhase.failed => _Message(
        text: strings.text('daily.loadFailed'),
        action: TextButton(
          key: retryLoadKey,
          onPressed: session.reload,
          child: Text(strings.text('creator.locationRetry')),
        ),
      ),
      DailyPhase.ready when card == null => _End(
        state: state,
        onBackToMap: onBackToMap,
        onOpenCity: onOpenCity,
      ),
      DailyPhase.ready => _CardView(
        state: state,
        session: session,
        onOpenCity: onOpenCity,
      ),
    };

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      strings
                          .text(
                            card == null || card.isToday
                                ? 'daily.kicker'
                                : card.inCity
                                ? 'daily.cities.kicker'
                                : 'daily.feed.kicker',
                          )
                          .toUpperCase(),
                      style: FactTypography.mono.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        color: colors.goldText,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.text('daily.close'),
                    onPressed: onClose,
                    icon: Icon(Icons.close, color: colors.ink2),
                  ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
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
            Text(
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

class _End extends ConsumerWidget {
  const _End({
    required this.state,
    required this.onBackToMap,
    required this.onOpenCity,
  });

  final DailySessionState state;
  final VoidCallback onBackToMap;
  final ValueChanged<String>? onOpenCity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final DailyStats? stats = state.stats;
    final bool nothingEver = stats == null || stats.played == 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: <Widget>[
        _Message(
          text: strings.text(nothingEver ? 'daily.none' : 'daily.feed.end'),
          action: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FilledButton(
              onPressed: onBackToMap,
              child: Text(strings.text('daily.feed.endCta')),
            ),
          ),
        ),
        if (!nothingEver) _StatsView(stats: stats),
        DailyWishList(onOpenCity: onOpenCity),
      ],
    );
  }
}

class _CardView extends ConsumerStatefulWidget {
  const _CardView({
    required this.state,
    required this.session,
    required this.onOpenCity,
  });

  final DailySessionState state;
  final DailySession session;
  final ValueChanged<String>? onOpenCity;

  @override
  ConsumerState<_CardView> createState() => _CardViewState();
}

class _CardViewState extends ConsumerState<_CardView> {
  /// Der Wert des Reglers, `null` bis er bewegt wurde. Die Quelle hat keinen
  /// Startwert, weil die Mitte einmal genau auf der Lösung lag (`:550`).
  num? _guess;
  String? _forStory;

  /// Kurz spürbar, ob es stimmte (P131e, `daily-story.jsx:631`). Überspringen
  /// ist keine Antwort und bleibt still.
  @override
  void didUpdateWidget(_CardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String? answered = widget.state.stampFor;
    if (answered == null || answered == oldWidget.state.stampFor) {
      return;
    }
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
    if (_forStory != question.storyId) {
      _forStory = question.storyId;
      _guess = null;
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final DailyRecord? record = walk.recordFor(question.storyId);
    final DailyReveal? reveal = state.reveals[question.storyId];
    final bool answered = record != null;
    final String languageCode = ref.watch(appLanguageProvider).code;

    return ListView(
      // Eine neue Karte beginnt oben (`scrollTop = 0`, `:552`): eine eigene
      // Liste je Geschichte. Sonst stand nach der Wahl einer Stadt unten die
      // Leiste, und die neue Geschichte oben blieb ungesehen.
      key: ValueKey<String>('daily-card-${question.storyId}'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: <Widget>[
        if (state.storyGone)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              strings.text('daily.gone'),
              style: FactTypography.bodyText.copyWith(color: colors.ink3Text),
            ),
          ),
        if (!card.isReadCard) ...<Widget>[
          Text(
            strings.text('daily.fmt.${question.format.code}'),
            style: FactTypography.emphasis.copyWith(
              fontSize: 13,
              color: colors.ink3Text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            question.question,
            style: FactTypography.heading.copyWith(
              fontSize: 22,
              height: 1.25,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 16),
          if (question.format == DailyFormat.estimate)
            _estimate(question, record, reveal, strings, colors, languageCode)
          else
            ..._choices(question, record, reveal, state, strings, colors),
          if (!answered)
            Align(
              child: TextButton(
                key: DailyPage.skipKey,
                onPressed: state.busy ? null : widget.session.skip,
                child: Text(strings.text('daily.skip')),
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
            text: strings.text('daily.sendFailed'),
            action: TextButton(
              key: DailyPage.retryActionKey,
              onPressed: widget.session.retry,
              child: Text(strings.text('creator.locationRetry')),
            ),
          ),
        if (record != null && reveal != null) ...<Widget>[
          if (state.stampFor == question.storyId)
            _stamp(record, question, strings),
          ?_resultLine(record, question, reveal, strings, colors, languageCode),
          const SizedBox(height: 12),
          Column(
            key: DailyPage.storyKey,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                reveal.title,
                style: FactTypography.heading.copyWith(
                  fontSize: 21,
                  height: 1.25,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                reveal.body,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 16,
                  height: 1.55,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${strings.text('daily.source')}: ${reveal.source}',
                style: FactTypography.bodyText.copyWith(
                  fontSize: 12,
                  color: colors.ink3Text,
                ),
              ),
            ],
          ),
          DailyStoryCityActions(
            cityId: reveal.cityId ?? question.cityId ?? record.cityId,
            factId: reveal.factId,
            onOpenCity: widget.onOpenCity,
            share: DailyShareButton(
              question: question,
              record: record,
              reveal: reveal,
            ),
          ),
          if (state.stats case final DailyStats stats) _StatsView(stats: stats),
          if (walk.canAdvance)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: FilledButton(
                key: DailyPage.nextKey,
                onPressed: state.busy ? null : widget.session.next,
                child: Text(strings.text('daily.next')),
              ),
            ),
          if (walk.canAdvance)
            DailyCityStrip(
              choices: walk.cityChoices,
              selected: walk.cityFilter,
              onPick: widget.session.pickCity,
              onClear: widget.session.clearCity,
            ),
        ],
        DailyWishList(onOpenCity: widget.onOpenCity),
      ],
    );
  }

  List<Widget> _choices(
    DailyQuestion question,
    DailyRecord? record,
    DailyReveal? reveal,
    DailySessionState state,
    AppStrings strings,
    FactColors colors,
  ) {
    final bool answered = record != null;
    final String? pendingChoice = state.pending?.storyId == question.storyId
        ? state.pending?.choiceId
        : null;
    return <Widget>[
      for (final DailyChoice choice in question.choices)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Builder(
            builder: (BuildContext context) {
              final bool isAnswer =
                  answered && reveal?.correctChoiceId == choice.id;
              final bool isMine =
                  record?.choiceId == choice.id || pendingChoice == choice.id;
              final bool odd = question.format == DailyFormat.odd;
              Color border = colors.border;
              String? badge;
              if (isAnswer) {
                border = odd ? colors.red : DailyPage.green;
                badge = odd ? strings.text('daily.badge.fake') : '✓';
              } else if (isMine) {
                border = colors.ink3;
                badge = answered ? strings.text('daily.badge.mine') : null;
              }
              return OutlinedButton(
                key: DailyPage.choiceKey(choice.id),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size.fromHeight(54),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  side: BorderSide(color: border, width: 1.5),
                  backgroundColor: colors.surface,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                ),
                onPressed: answered || state.busy
                    ? null
                    : () => widget.session.choose(choice.id),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        choice.label,
                        style: FactTypography.bodyEmphasis.copyWith(
                          fontSize: 15,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    if (badge != null)
                      Text(
                        badge,
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 12,
                          color: border,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
    ];
  }

  Widget _estimate(
    DailyQuestion question,
    DailyRecord? record,
    DailyReveal? reveal,
    AppStrings strings,
    FactColors colors,
    String languageCode,
  ) {
    final num min = question.minimum ?? 0;
    final num max = question.maximum ?? 100;
    final num step = question.step ?? 1;
    final bool answered = record != null;
    final num? shown = answered ? record.number : _guess;
    final int steps = ((max - min) / step).round();
    num snap(num value) {
      final num snapped = min + ((value - min) / step).round() * step;
      return snapped.clamp(min, max);
    }

    void nudge(int direction) {
      final num base = _guess ?? snap((min + max) / 2 + step * 3);
      setState(() => _guess = snap(base + direction * step));
    }

    final String unit = question.unit ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          shown == null ? '–' : '${dailyNumberText(shown, languageCode)} $unit',
          textAlign: TextAlign.center,
          style: FactTypography.displayTitle.copyWith(
            fontSize: 28,
            color: colors.ink,
          ),
        ),
        Row(
          children: <Widget>[
            if (!answered)
              TextButton(
                onPressed: widget.state.busy ? null : () => nudge(-1),
                child: Text(strings.text('daily.estimate.less')),
              ),
            Expanded(
              child: Slider(
                value: (shown ?? (min + max) / 2).toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: steps > 0 && steps <= 2000 ? steps : null,
                onChanged: answered || widget.state.busy
                    ? null
                    : (double value) => setState(() => _guess = snap(value)),
              ),
            ),
            if (!answered)
              TextButton(
                onPressed: widget.state.busy ? null : () => nudge(1),
                child: Text(strings.text('daily.estimate.more')),
              ),
          ],
        ),
        if (!answered) ...<Widget>[
          Text(
            strings.text('daily.estimate.hint'),
            textAlign: TextAlign.center,
            style: FactTypography.bodyText.copyWith(
              fontSize: 13,
              color: colors.ink3Text,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _guess == null || widget.state.busy
                ? null
                : () => widget.session.estimate(_guess!),
            child: Text(strings.text('daily.estimate.cta')),
          ),
        ],
      ],
    );
  }

  /// RICHTIG / KNAPP DANEBEN / ERWISCHT / NICHT GANZ / GELESEN (`:688-695`).
  Widget _stamp(
    DailyRecord record,
    DailyQuestion question,
    AppStrings strings,
  ) {
    final FactColors colors = context.factColors;
    final (String key, Color color) = switch (record) {
      DailyRecord(correct: null) => ('daily.stamp.read', colors.ink3Text),
      DailyRecord(correct: true) => ('daily.stamp.right', DailyPage.green),
      DailyRecord(near: true) => ('daily.stamp.near', colors.goldText),
      _ when question.format == DailyFormat.odd => (
        'daily.stamp.caught',
        colors.redText,
      ),
      _ => ('daily.stamp.wrong', colors.redText),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 2),
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          ),
          child: Text(
            strings.text(key).toUpperCase(),
            style: FactTypography.heading.copyWith(
              fontSize: 16,
              letterSpacing: 1.5,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  /// Die Zeile unter dem Stempel (`resultLine`, `:803-816`).
  Widget? _resultLine(
    DailyRecord record,
    DailyQuestion question,
    DailyReveal reveal,
    AppStrings strings,
    FactColors colors,
    String languageCode,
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

    final String? text = switch (question.format) {
      DailyFormat.estimate when record.number == null => strings.text(
        'daily.res.answer',
        params: <String, String>{'a': reveal.answerLabel ?? ''},
      ),
      DailyFormat.estimate => strings.text(
        'daily.res.estimate',
        params: <String, String>{
          'you': dailyNumberText(record.number!, languageCode),
          'real': reveal.answerLabel ?? '',
        },
      ),
      DailyFormat.odd when record.correct != true => strings.text(
        'daily.res.odd',
        params: <String, String>{'a': label(reveal.correctChoiceId) ?? ''},
      ),
      DailyFormat.city when record.correct != true => strings.text(
        'daily.res.answer',
        params: <String, String>{'a': label(reveal.correctChoiceId) ?? ''},
      ),
      _ => null,
    };
    if (text == null) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        style: FactTypography.bodyText.copyWith(
          fontSize: 14,
          color: colors.ink2,
        ),
      ),
    );
  }
}

/// „Deine Woche“ und drei Zahlen (`:930-955`).
class _StatsView extends ConsumerWidget {
  const _StatsView({required this.stats});

  final DailyStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final List<String> letters = strings.text('daily.week.letters').split(',');
    final int days = stats.week.where((bool d) => d).length;
    TextStyle label() => FactTypography.heading.copyWith(
      fontSize: 11,
      letterSpacing: 1.5,
      color: colors.ink3Text,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(strings.text('daily.week.title').toUpperCase(), style: label()),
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
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: stats.week[i] ? colors.gold : colors.surface2,
                          border: i == stats.todayIndex
                              ? Border.all(color: colors.goldDark, width: 2)
                              : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        i < letters.length ? letters[i] : '',
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 11,
                          color: colors.ink3Text,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              for (final (String value, String key) in <(String, String)>[
                ('${stats.played}', 'daily.stats.played'),
                (
                  stats.rate == null ? '–' : '${stats.rate} %',
                  'daily.stats.rate',
                ),
                ('${stats.cities}', 'daily.stats.cities'),
              ])
                Expanded(
                  child: Column(
                    children: <Widget>[
                      Text(
                        value,
                        style: FactTypography.displayTitle.copyWith(
                          fontSize: 22,
                          color: colors.ink,
                        ),
                      ),
                      Text(
                        strings.text(key),
                        textAlign: TextAlign.center,
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 12,
                          color: colors.ink3Text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
