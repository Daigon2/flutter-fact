/// Was alle Schritte der Redaktionsseite teilen (P141).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/keyboard_scroll_padding.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Ob die Schrift so groß ist, dass die Knöpfe mitrollen müssen, statt dem Text
/// den Platz zu nehmen.
bool hasEditorialLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// Fließtext.
TextStyle editorialText(FactColors colors, [double size = 15]) => FactTypography
    .bodyText
    .copyWith(fontSize: size, height: 1.5, color: colors.ink2);

/// „seit heute“ oder „seit 3 Tagen“, nach Kalendertagen am Gerät.
String waitingSinceText(AppStrings strings, DateTime since, DateTime now) {
  DateTime day(DateTime moment) {
    final DateTime local = moment.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  final int days = day(now).difference(day(since)).inDays;
  return days < 1
      ? strings.text('editorial.sinceToday')
      : strings.plural('editorial.since', days);
}

/// Ein Schritt: Zurück, was er zeigt, unten seine Knöpfe.
class EditorialFrame extends StatelessWidget {
  /// Erzeugt ihn.
  const EditorialFrame({
    required this.backLabel,
    required this.onBack,
    required this.children,
    this.actions = const <Widget>[],
    this.aside,
    this.banner,
    this.pinsActions = true,
    super.key,
  });

  /// „Zurück“.
  static const Key backKey = Key('editorial-back');

  /// Name des Zurück-Knopfs.
  final String backLabel;

  /// Einen Schritt zurück.
  final VoidCallback onBack;

  /// Der Inhalt, untereinander.
  final List<Widget> children;

  /// Die Knöpfe am unteren Rand.
  final List<Widget> actions;

  /// Oben rechts.
  final Widget? aside;

  /// Die letzte Entscheidung, über den Knöpfen.
  final Widget? banner;

  /// Ob die Knöpfe stehen bleiben. Wo getippt wird, rollen sie mit, sonst
  /// bliebe über der Tastatur nichts vom Feld.
  final bool pinsActions;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isLarge = hasEditorialLargeText(context);
    final bool pins = pinsActions && !isLarge;
    final Widget? foot = actions.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: actions,
          );
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: backKey,
                    onPressed: onBack,
                    tooltip: backLabel,
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    icon: Icon(
                      Icons.arrow_back_ios_new,
                      size: 22,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: aside,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (!pins && banner != null) ...<Widget>[
                      ?banner,
                      const SizedBox(height: 16),
                    ],
                    ...children,
                    if (!pins && foot != null) ...<Widget>[
                      const SizedBox(height: 24),
                      foot,
                    ],
                  ],
                ),
              ),
            ),
            if (pins && (foot != null || banner != null))
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.bg,
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ?banner,
                      if (banner != null && foot != null)
                        const SizedBox(height: 12),
                      ?foot,
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Die Überschrift eines Schritts.
class EditorialHeadline extends StatelessWidget {
  /// Erzeugt sie.
  const EditorialHeadline(this.text, {this.size = 26, this.locale, super.key});

  /// Der Text.
  final String text;

  /// Schriftgröße.
  final double size;

  /// Die Sprache einer Geschichte, für den Vorleser.
  final Locale? locale;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: KeepWordsWhole(
      child: Text(
        text,
        locale: locale,
        // Schon groß: dreifach füllte sie allein ein kleines Telefon.
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6),
        style: FactTypography.emphasis.copyWith(
          fontSize: size,
          height: 1.15,
          letterSpacing: FactTypography.displayTracking(size),
          color: context.factColors.ink,
        ),
      ),
    ),
  );
}

/// Ein Text, den jemand anderes geschrieben hat, in seiner Sprache.
///
/// Bei großer Schrift bleiben die Wörter ganz. Bei normaler darf eine lange
/// Adresse umbrechen, sonst machte sie den ganzen Text winzig.
class StoryWords extends StatelessWidget {
  /// Erzeugt ihn.
  const StoryWords(this.text, {required this.style, this.language, super.key});

  /// Der Text.
  final String text;

  /// Sein Stil.
  final TextStyle style;

  /// Seine Sprache, für den Vorleser.
  final String? language;

  @override
  Widget build(BuildContext context) {
    final Widget words = Text(
      text,
      style: style,
      locale: switch (language) {
        final String code => Locale(code),
        null => null,
      },
    );
    return hasEditorialLargeText(context)
        ? KeepWordsWhole(child: words)
        : words;
  }
}

/// Ein kleines Wort über einem Abschnitt.
class EditorialLabel extends StatelessWidget {
  /// Erzeugt es.
  const EditorialLabel(this.text, {super.key});

  /// Der Text.
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 6),
    child: WholeWordText(
      text,
      style: FactTypography.heading.copyWith(
        fontSize: 14,
        color: context.factColors.ink,
      ),
    ),
  );
}

/// Ein Kasten mit einem Hinweis und höchstens einem Knopf darunter.
class EditorialNotice extends StatelessWidget {
  /// Erzeugt ihn.
  const EditorialNotice(
    this.text, {
    this.icon = Icons.info_outline,
    this.isProblem = false,
    this.isAnnounced = false,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  /// Der Satz.
  final String text;

  /// Das Zeichen davor.
  final IconData icon;

  /// Rot statt Gold.
  final bool isProblem;

  /// Ob eine Vorlesehilfe ihn von selbst sagt.
  final bool isAnnounced;

  /// Was auf dem Knopf steht.
  final String? actionLabel;

  /// Was er tut, `null` ohne Knopf.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget words = Text(
      text,
      style: editorialText(colors).copyWith(color: colors.ink, height: 1.4),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isProblem ? colors.redSoft : colors.goldSoft,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 12, 14, onAction == null ? 12 : 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              container: true,
              liveRegion: isAnnounced,
              child: hasEditorialLargeText(context)
                  ? KeepWordsWhole(child: words)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          icon,
                          size: 20,
                          color: isProblem ? colors.redText : colors.goldText,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: words),
                      ],
                    ),
            ),
            if (onAction case final VoidCallback onAction)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: EditorialQuietButton(
                  label: actionLabel ?? '',
                  onPressed: onAction,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Was auf einem kleinen Knopf in einer Reihe steht. Von Haus aus hat er nur eine
/// Zeile und blendet den Rest bei großer Schrift aus.
class EditorialChipLabel extends StatelessWidget {
  /// Erzeugt es.
  const EditorialChipLabel(this.text, {super.key});

  /// Der Text.
  final String text;

  @override
  Widget build(BuildContext context) => KeepWordsWhole(
    child: Text(text, softWrap: true, maxLines: 5, overflow: TextOverflow.clip),
  );
}

/// Der zweite Weg, nur Schrift.
class EditorialQuietButton extends StatelessWidget {
  /// Erzeugt ihn.
  const EditorialQuietButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Was darauf steht.
  final String label;

  /// Was er tut.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: context.factColors.ink,
      minimumSize: const Size(48, 48),
      textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
    ),
    child: KeepWordsWhole(child: Text(label, textAlign: TextAlign.center)),
  );
}

/// Der zweite Weg mit Rand, neben einem Hauptknopf.
class EditorialOutlinedButton extends StatelessWidget {
  /// Erzeugt ihn.
  const EditorialOutlinedButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Was darauf steht.
  final String label;

  /// Was er tut.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        side: BorderSide(color: colors.border2, width: 1.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        textStyle: FactTypography.emphasis.copyWith(fontSize: 16),
      ),
      child: KeepWordsWhole(child: Text(label, textAlign: TextAlign.center)),
    );
  }
}

/// Eine antippbare Zeile mit Rand.
class EditorialRow extends StatelessWidget {
  /// Erzeugt sie.
  const EditorialRow({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.isSelected,
    super.key,
  });

  /// Die erste Zeile.
  final String title;

  /// Die zweite.
  final String? subtitle;

  /// Davor, reine Zierde.
  final Widget? leading;

  /// Bei einer Auswahl, ob sie die gewählte ist.
  final bool? isSelected;

  /// Was der Tipp tut.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isLarge = hasEditorialLargeText(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        button: true,
        selected: isSelected,
        child: Material(
          color: colors.surface2,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            side: BorderSide(
              color: (isSelected ?? false) ? colors.red : colors.border,
              width: (isSelected ?? false) ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: <Widget>[
                    if (!isLarge && leading != null) ...<Widget>[
                      ExcludeSemantics(child: leading),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          WholeWordText(
                            title,
                            style: FactTypography.heading.copyWith(
                              fontSize: 16,
                              color: colors.ink,
                            ),
                          ),
                          if (subtitle case final String subtitle)
                            WholeWordText(
                              subtitle,
                              style: editorialText(colors, 13.5),
                            ),
                        ],
                      ),
                    ),
                    if (!isLarge && isSelected == null)
                      Icon(Icons.chevron_right, color: colors.ink2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ein Textfeld mit seinem Namen darüber.
///
/// Nicht im Rand wie bei Flutter: dort wird er bei großer Schrift gekürzt.
class EditorialField extends StatelessWidget {
  /// Erzeugt es.
  const EditorialField({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.fieldKey,
    this.minLines = 1,
    this.maxLines,
    this.help,
    this.isProblem = false,
    super.key,
  });

  /// Was hineingehört.
  final String label;

  /// Der Inhalt.
  final TextEditingController controller;

  /// Nach jedem Buchstaben.
  final VoidCallback onChanged;

  /// Der Schlüssel des Felds selbst.
  final Key? fieldKey;

  /// So hoch ist es leer.
  final int minLines;

  /// Höher wird es nicht, `null` ohne Grenze.
  final int? maxLines;

  /// Ein Satz darunter.
  final String? help;

  /// Ob [help] etwas ist, das nicht geht.
  final bool isProblem;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Ein Vorleser nennt Namen und Feld zusammen.
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WholeWordText(
                label,
                style: FactTypography.heading.copyWith(
                  fontSize: 14,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: fieldKey,
                controller: controller,
                onChanged: (_) => onChanged(),
                minLines: minLines,
                maxLines: maxLines,
                textCapitalization: TextCapitalization.sentences,
                scrollPadding: keyboardScrollPadding(context),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 16,
                  height: 1.45,
                  color: colors.ink,
                ),
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        if (help case final String help) ...<Widget>[
          const SizedBox(height: 6),
          WholeWordText(
            help,
            style: editorialText(
              colors,
              13.5,
            ).copyWith(color: isProblem ? colors.redText : colors.ink2),
          ),
        ],
      ],
    );
  }
}
