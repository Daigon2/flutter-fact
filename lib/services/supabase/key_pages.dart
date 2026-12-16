/// Zeilen je Anfrage, höchstens `max_rows` aus `supabase/config.toml`.
///
/// Der Server schneidet jede Antwort dort ab, ohne es zu sagen. Läge diese Zahl
/// darüber, sähe eine abgeschnittene Seite aus wie die letzte.
const int keyPageSize = 1000;

/// Liest eine Liste vollständig, Seite für Seite (E-139).
///
/// [fetchPage] holt höchstens [keyPageSize] Zeilen, aufsteigend nach [key] und
/// nur solche mit einem Schlüssel über [after]. Beim ersten Mal ist [after]
/// `null`.
///
/// Geblättert wird über den Schlüssel und nicht über die Stelle in der Liste.
/// Nimmt ein zweites Gerät währenddessen einen Eintrag heraus, rückten sonst
/// alle dahinter eine Stelle vor, und einer fiele zwischen zwei Seiten durch.
Future<List<Map<String, dynamic>>> readAllByKey({
  required String key,
  required Future<List<Map<String, dynamic>>> Function(int? after) fetchPage,
}) async {
  final List<Map<String, dynamic>> all = <Map<String, dynamic>>[];
  int? after;
  while (true) {
    final List<Map<String, dynamic>> page = await fetchPage(after);
    all.addAll(page);
    if (page.length < keyPageSize) {
      return all;
    }
    final Object? last = page.last[key];
    // Ohne Fortschritt liefe das endlos.
    if (last is! int || (after != null && last <= after)) {
      throw const FormatException('key page');
    }
    after = last;
  }
}

/// Die Fakt-Kennungen aus [rows], das Älteste zuerst nach [timeColumn], bei
/// gleicher Zeit nach der Kennung.
///
/// Wirft bei einer unlesbaren Zeile. Eine übergangene sähe aus wie ein Fakt,
/// den das Konto nicht hat.
List<int> factIdsByTime(
  List<Map<String, dynamic>> rows, {
  required String timeColumn,
}) {
  final List<({int id, DateTime at})> entries =
      <({int id, DateTime at})>[
        for (final Map<String, dynamic> row in rows)
          (
            id: row['fact_id'] as int,
            at: DateTime.parse(row[timeColumn] as String),
          ),
      ]..sort((({int id, DateTime at}) a, ({int id, DateTime at}) b) {
        final int byTime = a.at.compareTo(b.at);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
  return <int>[for (final ({int id, DateTime at}) entry in entries) entry.id];
}
