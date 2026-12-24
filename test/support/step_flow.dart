import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:flutter/material.dart';

/// Die Blätter des Testablaufs, in ihrer Reihenfolge.
enum FlowPage {
  wish(step: 1),
  start(step: 2),
  search(step: 2, kind: StepSheetKind.list),
  time(step: 3),
  overview;

  const FlowPage({this.step, this.kind = StepSheetKind.question});

  final int? step;
  final StepSheetKind kind;
}

/// Ein Ablauf nur für Tests: drei Fragen und eine Übersicht, so lang wie die
/// des Rundgangs (P133). Den richtigen baut S3.
class StepFlow extends StatefulWidget {
  const StepFlow({
    required this.onClose,
    this.mapTop = 0,
    this.first = FlowPage.wish,
    this.stepCount = 3,
    this.above,
    this.onHeight,
    super.key,
  });

  final VoidCallback onClose;
  final double mapTop;
  final FlowPage first;
  final int stepCount;
  final Widget? above;
  final ValueChanged<double>? onHeight;

  @override
  State<StepFlow> createState() => StepFlowState();
}

class StepFlowState extends State<StepFlow> {
  late FlowPage page = widget.first;

  /// Wie oft der rote Knopf gedrückt wurde.
  int pressed = 0;
  final Set<String> chosen = <String>{'Highlights'};
  double minutes = 60;

  void go(FlowPage next) => setState(() => page = next);

  /// Absichtlich so naiv, wie ein Aufrufer sein darf: immer eins weiter.
  void next() => go(FlowPage.values[page.index + 1]);

  @override
  Widget build(BuildContext context) => StepSheet(
    page: page.index,
    step: page.step,
    stepCount: widget.stepCount,
    kind: page.kind,
    mapTop: widget.mapTop,
    above: widget.above,
    onHeight: widget.onHeight,
    title: switch (page) {
      FlowPage.wish => 'Worauf hast du Lust?',
      FlowPage.start => 'Wo geht’s los?',
      FlowPage.search => 'Woanders starten',
      FlowPage.time => 'Wie viel Zeit hast du?',
      FlowPage.overview => 'Dein Rundgang',
    },
    onClose: widget.onClose,
    onBack: page == FlowPage.wish
        ? null
        : () => go(FlowPage.values[page.index - 1]),
    action: switch (page) {
      FlowPage.wish || FlowPage.time || FlowPage.overview => PrimaryButton(
        label: page == FlowPage.overview ? 'Losgehen' : 'Weiter',
        onPressed: () {
          pressed++;
          if (page != FlowPage.overview) {
            next();
          }
        },
      ),
      _ => null,
    },
    children: <Widget>[
      switch (page) {
        FlowPage.wish => _Wishes(
          chosen: chosen,
          onToggle: (String wish) => setState(
            () =>
                chosen.contains(wish) ? chosen.remove(wish) : chosen.add(wish),
          ),
        ),
        FlowPage.start => Column(
          children: <Widget>[
            StepChoice(
              title: 'Marienplatz',
              detail: 'Mitten in den Highlights, 3,0 km von dir',
              leading: const Icon(Icons.star),
              isChosen: true,
              onTap: () => go(FlowPage.time),
            ),
            StepChoice(title: 'Hier, wo ich bin', onTap: next),
            StepChoice(
              title: 'Wittelsbacherplatz',
              detail: '12 Minuten zu Fuß',
              onTap: next,
            ),
            const StepChoice(
              title: 'Woanders',
              detail: 'Suchen oder auf der Karte zeigen',
              onTap: null,
            ),
          ],
        ),
        FlowPage.search => Column(
          children: <Widget>[
            for (int i = 0; i < 6; i++)
              StepChoice(title: 'Startpunkt $i', onTap: next),
            const TextField(decoration: InputDecoration(labelText: 'Adresse')),
          ],
        ),
        FlowPage.time => _Time(
          minutes: minutes,
          onChanged: (double to) => setState(() => minutes = to),
        ),
        FlowPage.overview => Column(
          children: <Widget>[
            for (final (String title, String detail) in <(String, String)>[
              ('Themen', 'Highlights, Geschichte'),
              ('Start', 'Marienplatz'),
              ('Zeit', '60 Minuten'),
              ('Stopps', '7 Geschichten, 2,4 km'),
            ])
              StepChoice(
                title: title,
                detail: detail,
                onTap: () => go(FlowPage.wish),
              ),
            const Text(
              'Die Route ist ein Vorschlag. Achte auf den Verkehr und auf '
              'gesperrte Wege.',
            ),
          ],
        ),
      },
    ],
  );
}

class _Wishes extends StatelessWidget {
  const _Wishes({required this.chosen, required this.onToggle});

  final Set<String> chosen;
  final ValueChanged<String> onToggle;

  static const List<String> _all = <String>[
    'Highlights',
    'Geschichte',
    'Menschen',
    'Architektur',
    'Sagen',
    'Natur',
    'Kurioses',
    'Kunst',
  ];

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final StepSheetRoom room = StepSheet.roomOf(context);
    Widget tile(String wish) => Semantics(
      container: true,
      button: true,
      selected: chosen.contains(wish),
      child: InkWell(
        onTap: () => onToggle(wish),
        child: Container(
          constraints: BoxConstraints(minHeight: room.tileHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: chosen.contains(wish) ? colors.surface3 : colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border2),
          ),
          child: WholeWordText(
            wish,
            style: FactTypography.heading.copyWith(
              fontSize: 15,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = room.isLargeText
            ? constraints.maxWidth
            : (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String wish in _all)
              SizedBox(width: width, child: tile(wish)),
          ],
        );
      },
    );
  }
}

class _Time extends StatelessWidget {
  const _Time({required this.minutes, required this.onChanged});

  final double minutes;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: <Widget>[
      WholeWordText(
        '${minutes.round()} Minuten',
        style: FactTypography.emphasis.copyWith(
          fontSize: 34,
          color: context.factColors.ink,
        ),
      ),
      Slider(
        value: minutes,
        min: 40,
        max: 240,
        divisions: 20,
        label: '${minutes.round()} Minuten',
        onChanged: onChanged,
      ),
      const SizedBox(height: 60),
    ],
  );
}
