/// „Schon gelesen“ am Buchdeckel einer Stadt (P63),
/// `daily-story.jsx:419-458` (`DailyReadList`).
///
/// Bewusst schlicht und getrennt von den gesammelten Fakten: gelesen ist nicht
/// gesammelt. Antippen öffnet die Geschichte noch einmal zum Lesen, ohne
/// Rätsel und ohne neue Abgabe.
///
/// Abweichungen von der Quelle:
///
/// * Die Quelle zeigt die Liste nur, wenn die Stadt ein Willkommens-Intro hat
///   (`{introKey && window.DailyReadList && …}`, `screen-wallet.jsx:583`),
///   weil sie den Schlüssel der Intros als Stadtnamen benutzt. Eine Stadt ohne
///   Intro verschluckte so ihre gelesenen Geschichten. Hier hängt die Liste
///   nur an der Stadt (E-164).
/// * Die Quelle springt zum Lesen auf die Karte und öffnet dort das Blatt der
///   Geschichte des Tages (`onNav('map')` und `fact-open-daily` nach 250 ms).
///   Hier öffnet sich die Geschichte über dem Buch, wo sie angetippt wurde.
/// * Schrift Weiß 85 und 92 Prozent statt 70 und 60: auf dem hellsten
///   Deckel-Grund der Städte sonst unter 4,5 : 1 (wie `smallTextColor` am
///   Deckel, J36). Ohne die leichte Fläche der Quelle, die den Grund weiter
///   aufhellt.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_read_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die gelesenen Geschichten einer Stadt, auf dunklem Grund.
class DailyReadList extends ConsumerStatefulWidget {
  /// Erzeugt die Liste für [cityId] (Kennung aus `app.cities`).
  const DailyReadList({required this.cityId, super.key});

  /// Die Stadt.
  final String cityId;

  /// Die Kennung der Liste, für Tests.
  static const Key listKey = Key('daily-read-list');

  /// Der Knopf „Alle N zeigen“ / „Weniger zeigen“.
  static const Key toggleKey = Key('daily-read-toggle');

  /// Das Blatt mit der Geschichte.
  static const Key sheetKey = Key('daily-read-sheet');

  /// So viele stehen zugeklappt da (`list.slice(0, 3)`).
  static const int collapsedCount = 3;

  @override
  ConsumerState<DailyReadList> createState() => _DailyReadListState();
}

class _DailyReadListState extends ConsumerState<DailyReadList> {
  bool _open = false;

  static const Color _quiet = Color(0xD9FFFFFF);
  static const Color _row = Color(0xEBFFFFFF);
  static const Color _line = Color(0x1AFFFFFF);

  @override
  Widget build(BuildContext context) {
    final String languageCode = ref.watch(appLanguageProvider).code;
    final List<DailyReadStory> list =
        ref
            .watch(
              dailyReadListProvider((
                account: ref.watch(dailyAccountProvider),
                languageCode: languageCode,
                cityId: widget.cityId,
              )),
            )
            .value ??
        const <DailyReadStory>[];
    if (list.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final List<DailyReadStory> shown = _open
        ? list
        : list.take(DailyReadList.collapsedCount).toList();

    return Container(
      key: DailyReadList.listKey,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      // Die Tintenwelle der Zeilen auf dem Deckel und nicht unter ihm.
      child: Material(
        type: MaterialType.transparency,
        child: _column(list, shown, strings),
      ),
    );
  }

  Widget _column(
    List<DailyReadStory> list,
    List<DailyReadStory> shown,
    AppStrings strings,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Semantics(
        header: true,
        child: WholeWordText(
          '${strings.text('daily.readList.title')} · ${list.length}'
              .toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 11,
            letterSpacing: 0.9,
            color: _quiet,
          ),
        ),
      ),
      const SizedBox(height: 2),
      WholeWordText(
        strings.text('daily.readList.sub'),
        style: FactTypography.bodyText.copyWith(fontSize: 12.5, color: _quiet),
      ),
      const SizedBox(height: 6),
      for (final DailyReadStory story in shown) _rowFor(story, strings),
      if (list.length > DailyReadList.collapsedCount)
        TextButton(
          key: DailyReadList.toggleKey,
          onPressed: () => setState(() => _open = !_open),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
            foregroundColor: _quiet,
          ),
          child: WholeWordText(
            _open
                ? strings.text('daily.readList.less')
                : strings.text(
                    'daily.readList.all',
                    params: <String, String>{'n': '${list.length}'},
                  ),
            style: FactTypography.bodyText.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
              color: _quiet,
              decoration: TextDecoration.underline,
              decorationColor: _quiet,
            ),
          ),
        ),
    ],
  );

  Widget _rowFor(DailyReadStory story, AppStrings strings) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: _line)),
    ),
    child: InkWell(
      onTap: () => _showStory(context, story, strings),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: WholeWordText(
                  story.reveal.title,
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    height: 1.25,
                    color: _row,
                  ),
                ),
              ),
              const ExcludeSemantics(
                child: Text('›', style: TextStyle(color: Color(0x80FFFFFF))),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Die Geschichte zum Lesen: Titel, Text, Quelle, wie nach dem Raten auf
/// der Seite der Geschichte des Tages (`daily_page.dart`).
Future<void> _showStory(
  BuildContext context,
  DailyReadStory story,
  AppStrings strings,
) => showModalBottomSheet<void>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  isScrollControlled: true,
  backgroundColor: context.factColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (BuildContext sheetContext) {
    final FactColors colors = sheetContext.factColors;
    return SafeArea(
      child: SingleChildScrollView(
        key: DailyReadList.sheetKey,
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: WholeWordText(
                story.reveal.title,
                style: FactTypography.heading.copyWith(
                  fontSize: 21,
                  height: 1.25,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            WholeWordText(
              story.reveal.body,
              style: FactTypography.bodyText.copyWith(
                fontSize: 16,
                height: 1.55,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 10),
            WholeWordText(
              '${strings.text('daily.source')}: ${story.reveal.source}',
              style: FactTypography.bodyText.copyWith(
                fontSize: 12,
                color: colors.ink3Text,
              ),
            ),
          ],
        ),
      ),
    );
  },
);
