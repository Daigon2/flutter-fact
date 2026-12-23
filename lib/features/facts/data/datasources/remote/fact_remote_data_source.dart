/// Der Lesezugang zur `facts`-Tabelle, so schmal wie möglich.
///
/// `docs/engineering/api-and-domain-design.md`: „remote data source speaks
/// Supabase/API language". Diese Schnittstelle spricht also von Seiten und
/// Zeilen und nicht von Fakten.
///
/// ## Warum der Rückgabetyp `Object?` ist
///
/// Nicht aus Faulheit, sondern weil es die Wahrheit ist. Was am Ende einer
/// HTTP-Verbindung ankommt, ist nicht typisiert, und jede Zusage in dieser
/// Signatur wäre eine, die nur der Mapper prüfen kann. Ein `List<Map<String,
/// dynamic>>` hier würde die Prüfung „ist das überhaupt eine Liste" an eine
/// Stelle verschieben, an der sie mit einem Cast-Fehler endet, statt mit einem
/// Befund. Genau das war die Falle im alten Port.
///
/// Der Aufrufer ist deshalb gezwungen, den Mapper zu benutzen. Er kann mit
/// einem `Object?` nichts anderes anfangen.
abstract interface class FactRemoteDataSource {
  /// Höchstens [pageSize] veröffentlichte Fakten, aufsteigend nach `id`, und nur
  /// solche mit einer Kennung über [after]. Beim ersten Mal ist [after] `null`.
  ///
  /// Der Server darf weniger liefern, als da ist (`max_rows`). Fertig ist eine
  /// Liste erst, wenn nichts mehr kommt.
  ///
  /// Wirft eine `FactFailure`, wenn das Backend nicht geantwortet hat. Eine
  /// leere oder unerwartet geformte Antwort ist **kein** Fehlschlag und kommt
  /// unverändert zurück.
  Future<Object?> fetchPublishedFactPage({
    required int? after,
    required int pageSize,
  });

  /// Ein einzelner Fakt, ohne Filter auf den Veröffentlichungszustand.
  ///
  /// Ohne Filter, weil die RLS-Policy „read facts" das schon entscheidet: sie
  /// gibt freigegebene Fakten allen und unfreigegebene nur dem Ersteller. Ein
  /// zusätzlicher Client-Filter würde einem Autor seinen eigenen, noch nicht
  /// freigegebenen Fakt verbergen. Autorisierung bleibt beim Server
  /// (`security.md` §1).
  Future<Object?> fetchFactById(int id);

  /// `public.get_my_archived_facts()`: die archivierten Fakten, die das eigene
  /// Konto gesammelt hat, als Liste in der Form einer Zeile aus `public.facts`
  /// (P92, P96).
  ///
  /// Fehlt die Funktion auf dem Server, wirft das eine `FactRequestRejected`
  /// mit `PGRST202`; was daraus wird, entscheidet das Repository.
  Future<Object?> fetchMyArchivedFacts();
}
