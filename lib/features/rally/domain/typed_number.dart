/// Wie die App eine getippte Zahl liest.
///
/// App und gespielter Server lesen gleich: Eine Schätzung, die ohne Netz
/// wartet, soll der Server später nicht als unlesbar zurückgeben.
library;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';

final RegExp _plain = RegExp(r'^[+-]?[0-9]+([.,][0-9]+)?$');
final RegExp _germanThousands = RegExp(
  r'^[+-]?[0-9]{1,3}(\.[0-9]{3})+(,[0-9]+)?$',
);
final RegExp _englishThousands = RegExp(
  r'^[+-]?[0-9]{1,3}(,[0-9]{3})+(\.[0-9]+)?$',
);

final RegExp _half = RegExp(r'^[+-]?([0-9]([0-9.,]*[0-9])?[.,])?$');

/// Könnte aus [text] mit der nächsten Ziffer noch eine Zahl werden? Nach dem
/// Komma von „12,5“ ist noch nichts falsch.
bool isHalfNumber(String text) => _half.hasMatch(text.trim());

/// [text] als Zahl, `null`, wenn es keine ist. „1.200“ sind auf Deutsch
/// tausendzweihundert und auf Englisch 1,2.
num? readDigits(String text, String languageCode) {
  final String raw = text.trim();
  final bool isEnglish = languageCode == 'en';
  if ((isEnglish ? _englishThousands : _germanThousands).hasMatch(raw)) {
    return num.parse(
      isEnglish
          ? raw.replaceAll(',', '')
          : raw.replaceAll('.', '').replaceAll(',', '.'),
    );
  }
  return _plain.hasMatch(raw) ? num.parse(raw.replaceAll(',', '.')) : null;
}

/// [text] als Schätzung: höchstens drei Nachkommastellen, höchstens eine
/// Milliarde.
PlanNumber? readGuess(String text, String languageCode) {
  final num? given = readDigits(text, languageCode);
  if (given == null || given.abs() * 1000 > PlanRules.maxThousandths) {
    return null;
  }
  final int thousandths = (given * 1000).round();
  return (given * 1000 - thousandths).abs() < 1e-3
      ? PlanNumber.thousandths(thousandths)
      : null;
}
