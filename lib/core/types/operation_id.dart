import 'dart:math';

/// Eine neue Operationskennung für einen schreibenden Serveraufruf.
///
/// Jede Befehlsfunktion in Dairens Schema verlangt ein `p_operation uuid`
/// (`private.command_begin`, Migration `20261021225158`). Dieselbe Kennung mit
/// derselben Nutzlast liefert die gespeicherte Antwort ein zweites Mal, statt
/// den Befehl zu wiederholen; mit anderer Nutzlast lehnt der Server mit
/// `22023` ab. Wer also nach einem Netzfehler erneut sendet, muss **dieselbe**
/// Kennung wiederverwenden, sonst zählt der Server zweimal.
///
/// UUID Version 4 nach RFC 9562, Abschnitt 5.4, in Kleinbuchstaben. Ein
/// eigenes Paket wäre eine Abhängigkeit für sechzehn Zufallsbytes.
///
/// [random] nur für Tests; der Standard ist [Random.secure].
String newOperationId([Random? random]) {
  final Random source = random ?? Random.secure();
  final List<int> bytes = List<int>.generate(16, (_) => source.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final String hex = bytes
      .map((int b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
