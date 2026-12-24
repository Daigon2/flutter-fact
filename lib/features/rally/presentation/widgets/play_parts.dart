/// Die Bausteine der Spielseiten, `rally-ui.jsx` im Prototyp.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Die Schlüssel der Knöpfe unterwegs, für Tests.
abstract final class RoundPageKeys {
  /// „Wir kommen nicht hin“.
  static const Key cannotReach = Key('rally-cannot-reach');

  /// „Wir sind da“ in der Auswahl dahinter.
  static const Key arrived = Key('rally-arrived');

  /// „Station auslassen“.
  static const Key skip = Key('rally-skip');

  /// „Weg in Karten-App zeigen“.
  static const Key maps = Key('rally-maps');

  /// „Hinweis zeigen“.
  static const Key hint = Key('rally-hint');

  /// „Antwort abschicken“.
  static const Key send = Key('rally-send');

  /// Verzichtet auf den zweiten Versuch.
  static const Key giveUp = Key('rally-give-up');

  /// Weiter nach Ergebnis oder wartender Antwort.
  static const Key next = Key('rally-next');

  /// Öffnet die Punkte.
  static const Key score = Key('rally-score');

  /// „Verlassen“.
  static const Key leave = Key('rally-leave');

  /// „Runde beenden“.
  static const Key end = Key('rally-end');

  /// „Rallye leiten“, wenn die Leitung selbst mitspielt.
  static const Key lead = Key('rally-lead');

  /// „Rallye löschen“ unter dem Ergebnis.
  static const Key erase = Key('rally-erase');

  /// „Fertig“ unter dem Ergebnis.
  static const Key done = Key('rally-done');

  /// „Kostenloses Konto anlegen“.
  static const Key createAccount = Key('rally-create-account');

  /// Der Knopf einer Rückfrage, der es wirklich tut.
  static const Key confirm = Key('rally-play-confirm');
}

/// Das Zeichen und der Name von Team [no] (J164).
({String emoji, String name}) teamLabel(AppStrings strings, int no) => (
  emoji: const <String>['🦁', '🦊', '🦉', '🐻', '🦔', '🦦', '🦅', '🦡'][no - 1],
  name: strings.text('rally.team.$no'),
);

/// Der Name von [id], „Mitspieler“ ohne einen.
String memberName(AppStrings strings, RoundSnapshot round, MemberId? id) =>
    round.memberOf(id)?.name ?? strings.text('common.coPlayer');

/// Kam die Antwort [by] von jemand anderem im Team? Bei einem Handy je Team
/// nie: Ist ein neues eingesprungen, spielte trotzdem dasselbe Team (E-876).
bool isFromMate(RoundSnapshot round, MemberId? by) =>
    by != round.me.id && !(round.planned?.isTeamPhones ?? false);

/// Die wievielte Station des eigenen Teams das ist, ab 1. Teams laufen
/// dieselben Stationen in verschiedener Reihenfolge.
int placeInRoute(RoundSnapshot round, RoundStation station) =>
    1 +
    round.countingStations.indexWhere((RoundStation s) => s.no == station.no);

/// [point] für die Rechnungen der Karte.
MapPosition positionOf(RoundPoint point) =>
    MapPosition(latitude: point.latitude, longitude: point.longitude);

/// Die acht Richtungen, wie der Server sie versteht, ab Norden im
/// Uhrzeigersinn.
const List<String> compassCodes = <String>[
  'N',
  'NE',
  'E',
  'SE',
  'S',
  'SW',
  'W',
  'NW',
];

/// Eine Antwort, wie man sie liest: bei Auswahl und Kompass der Text zur
/// Kennung, sonst die Eingabe.
String answerText(AppStrings strings, RoundQuestion? question, String value) {
  for (final RoundChoice choice in question?.choices ?? const <RoundChoice>[]) {
    if (choice.id == value) {
      return choice.label;
    }
  }
  return compassCodes.contains(value) && question?.type == 'kompass'
      ? strings.text('puzzle.compass.$value')
      : value;
}

/// Was die Seite zu [failure] sagt, wenn eine Handlung nicht durchging.
String failureText(AppStrings strings, RallyFailure failure) =>
    strings.text(switch (failure) {
      RallySwitchedOff() => 'rally.sync.off',
      RallyOffline() || RallyUnavailable() => 'rally.failure.offline',
      RallyUpdateRequired() => 'rally.sync.update',
      _ => 'rally.play.err.generic',
    });

/// Der Name eines Orts oder eine Überschrift. Nie abgeschnitten, nie mitten im
/// Wort umgebrochen.
class PlayTitle extends StatelessWidget {
  /// Erzeugt die Überschrift.
  const PlayTitle(this.text, {this.size = 24, this.textAlign, super.key});

  /// Der Text.
  final String text;

  /// Die Schriftgröße.
  final double size;

  /// Die Ausrichtung.
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: WholeWordText(
      text,
      textAlign: textAlign,
      style: FactTypography.emphasis.copyWith(
        fontSize: size,
        height: 1.2,
        color: context.factColors.ink,
      ),
    ),
  );
}

/// Fließtext auf einer Karte.
class PlayText extends StatelessWidget {
  /// Erzeugt den Text.
  const PlayText(
    this.text, {
    this.isStrong = false,
    this.textAlign,
    this.symbol,
    super.key,
  });

  /// Der Text.
  final String text;

  /// Hervorgehoben.
  final bool isStrong;

  /// Die Ausrichtung.
  final TextAlign? textAlign;

  /// Ein Zeichen davor.
  final AppSymbol? symbol;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final TextStyle style =
        (isStrong ? FactTypography.heading : FactTypography.bodyText).copyWith(
          fontSize: 15,
          height: 1.45,
          color: isStrong ? colors.ink : colors.ink2,
        );
    return switch (symbol) {
      null => WholeWordText(text, textAlign: textAlign, style: style),
      final AppSymbol symbol => SymbolText(
        text,
        symbol: symbol,
        textAlign: textAlign,
        style: style,
      ),
    };
  }
}

/// Die kleine rote Zeile über einer Überschrift.
class PlayKicker extends StatelessWidget {
  /// Erzeugt die Zeile.
  const PlayKicker(this.text, {super.key});

  /// Der Text.
  final String text;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Text(
      text.toUpperCase(),
      semanticsLabel: text,
      style: FactTypography.emphasis.copyWith(
        fontSize: 11,
        letterSpacing: 1.5,
        color: readableInkOn(colors.redText, grounds: <Color>[colors.surface]),
      ),
    );
  }
}

/// Eine Karte. Mit [accent] trägt sie links einen farbigen Streifen.
class PlayCard extends StatelessWidget {
  /// Erzeugt die Karte.
  const PlayCard({required this.children, this.accent, super.key});

  /// Der Inhalt untereinander.
  final List<Widget> children;

  /// Die Farbe des Streifens.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color? accent = this.accent;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(color: colors.border2),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: accent == null
              ? null
              : Border(left: BorderSide(color: accent, width: 3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Ein Hinweis mit Rahmen, vorgelesen, sobald er erscheint. Mit [action] steht
/// ein Knopf darunter.
class PlayNotice extends StatelessWidget {
  /// Erzeugt den Hinweis.
  const PlayNotice(this.text, {this.action, this.onAction, super.key});

  /// Der Text.
  final String text;

  /// Die Beschriftung des Knopfs.
  final String? action;

  /// Was er tut.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String? action = this.action;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: colors.border2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: WholeWordText(
              text,
              style: FactTypography.bodyEmphasis.copyWith(
                fontSize: 14,
                height: 1.4,
                color: colors.ink,
              ),
            ),
          ),
          if (action != null) PlayLink(action, onPressed: onAction),
        ],
      ),
    );
  }
}

/// Der zweite Knopf einer Karte: umrandet, über die ganze Breite.
class PlayOutlineButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const PlayOutlineButton(this.label, {required this.onPressed, super.key});

  /// Die Beschriftung.
  final String label;

  /// Was er tut, `null` sperrt ihn.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: colors.ink,
        disabledForegroundColor: colors.ink3Text,
        side: BorderSide(color: colors.border2, width: 1.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(PrimaryButton.cornerRadius),
          ),
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: FactTypography.heading.copyWith(fontSize: 15),
      ),
    );
  }
}

/// Ein Knopf ohne Rahmen.
class PlayLink extends StatelessWidget {
  /// Erzeugt den Knopf.
  const PlayLink(this.label, {required this.onPressed, super.key});

  /// Die Beschriftung.
  final String label;

  /// Was er tut, `null` sperrt ihn.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: readableInkOn(
          colors.redText,
          grounds: <Color>[colors.bg, colors.surface, colors.surface2],
        ),
        disabledForegroundColor: colors.ink3Text,
      ),
      child: WholeWordText(
        label,
        textAlign: TextAlign.center,
        style: FactTypography.heading.copyWith(fontSize: 14),
      ),
    );
  }
}

/// Der Hauptknopf, gesperrt solange [onPressed] fehlt.
class PlayMainButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const PlayMainButton(this.label, {required this.onPressed, super.key});

  /// Die Beschriftung.
  final String label;

  /// Was er tut.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (onPressed != null) {
      return Padding(
        // Platz für den Schatten des Knopfs.
        padding: const EdgeInsets.only(bottom: 6),
        child: PrimaryButton(
          label: label,
          // Mit weniger wäre er nur 44 hoch.
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          onPressed: onPressed,
        ),
      );
    }
    final FactColors colors = context.factColors;
    return Semantics(
      button: true,
      enabled: false,
      container: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.all(14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface3,
          borderRadius: const BorderRadius.all(
            Radius.circular(PrimaryButton.cornerRadius),
          ),
        ),
        child: WholeWordText(
          label,
          textAlign: TextAlign.center,
          style: FactTypography.emphasis.copyWith(
            fontSize: 16,
            color: readableInkOn(
              colors.ink3Text,
              grounds: <Color>[colors.surface3],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fragt nach und liefert `true` nur auf [confirm].
Future<bool> askToConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  required String cancel,
}) async {
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      scrollable: true,
      title: KeepWordsWhole(child: Text(title)),
      content: KeepWordsWhole(child: Text(body)),
      actions: <Widget>[
        TextButton(
          onPressed: () => context.pop(false),
          child: KeepWordsWhole(child: Text(cancel)),
        ),
        TextButton(
          key: RoundPageKeys.confirm,
          onPressed: () => context.pop(true),
          child: KeepWordsWhole(child: Text(confirm)),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
