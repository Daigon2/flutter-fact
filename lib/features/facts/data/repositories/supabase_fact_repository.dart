import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/facts/data/datasources/remote/fact_remote_data_source.dart';
import 'package:fact_app/features/facts/data/datasources/remote/supabase_fact_remote_data_source.dart';
import 'package:fact_app/features/facts/data/mappers/fact_mapper.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_defect.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Liest Fakten über Supabase und macht Domänenobjekte daraus.
///
/// Der Name trägt die Technik und nicht `Impl`, wie
/// `docs/engineering/naming-and-files.md` es verlangt.
///
/// Drei Aufgaben, und nur diese drei:
///
/// 1. seitenweise lesen, bis alles da ist;
/// 2. den Mapper anwenden und die Teilergebnisse zusammenlegen;
/// 3. den Stadtfilter anwenden und den Bericht melden.
class SupabaseFactRepository implements FactRepository {
  /// [dataSource] liest, [mapper] übersetzt, [diagnostics] nimmt den Bericht.
  ///
  /// Die Seitengröße ist nur für Tests verstellbar; die App nimmt [pageSize].
  SupabaseFactRepository({
    required this._dataSource,
    this._mapper = const FactMapper(),
    this._diagnostics = const SilentDiagnosticSink(),
    this._pageSize = pageSize,
  });

  /// Zeilen pro Anfrage.
  ///
  /// PostgREST liefert höchstens 1000 Zeilen und schneidet den Rest ohne
  /// Meldung ab. Die Hälfte, weil Gäste je Anfrage nur drei Sekunden haben:
  /// 1000 Zeilen brauchten bei 10.000 Fakten schon auf dem Entwicklungsrechner
  /// bis zu 1,5 Sekunden (P114).
  static const int pageSize = 500;

  /// Name des Ereignisses, unter dem Datenmängel gemeldet werden.
  static const String defectEventName = 'facts.mapping_defects';

  /// Name des Ereignisses, wenn der Server `get_my_archived_facts` nicht kennt.
  static const String archivedUnavailableEventName =
      'facts.archived_unavailable';

  /// Der PostgREST-Code für eine Funktion, die es auf dem Server nicht gibt.
  static const String functionMissingCode = 'PGRST202';

  final FactRemoteDataSource _dataSource;
  final FactMapper _mapper;
  final DiagnosticSink _diagnostics;
  final int _pageSize;

  /// Geblättert wird nach der letzten Kennung und nicht mit `OFFSET` (E-322).
  /// Der Server rechnete sonst jede übersprungene Zeile mit, und ein Fakt, der
  /// zwischen zwei Seiten archiviert wird, ließe einen anderen durchfallen.
  ///
  /// Scheitert eine Seite, scheitert der ganze Lauf: eine unvollständige Karte
  /// sähe aus wie eine richtige.
  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async {
    final facts = <Fact>[];
    final defects = <FactDefect>[];
    int? after;

    while (true) {
      final raw = await _dataSource.fetchPublishedFactPage(
        after: after,
        pageSize: _pageSize,
      );
      final result = _mapper.mapRecords(raw);
      defects.addAll(result.defects);

      // Erst eine leere Seite ist das Ende. Eine kurze kann auch der Server
      // gekürzt haben. "Gar keine Liste" liefert -1 und endet hier ebenfalls.
      if (result.recordCount <= 0) {
        break;
      }
      final int? last = result.lastId;
      if (last == null || (after != null && last <= after)) {
        // Ohne Fortschritt liefe das endlos.
        defects.add(
          const FactDefect(
            kind: FactDefectKind.unexpectedMappingError,
            field: FactDefect.wholeRecord,
            factReference: FactDefect.unknownReference,
            encounteredType: 'Seite ohne Fortschritt',
          ),
        );
        break;
      }
      facts.addAll(result.facts);
      after = last;
    }
    return _finish(facts: facts, defects: defects, query: query);
  }

  @override
  Future<FactBatch> fetchFactById(FactId id) async {
    final raw = await _dataSource.fetchFactById(id.value);
    final result = _mapper.mapRecords(raw);
    return _finish(
      facts: result.facts,
      defects: result.defects,
      query: FactQuery.all,
    );
  }

  /// Die archivierten Fakten des Kontos (P96).
  ///
  /// ## Warum eine fehlende Funktion kein Fehlschlag ist
  ///
  /// Die Live-Datenbank hat `get_my_archived_facts` erst nach dem Deploy der
  /// Migration `20261222100000_archive_fact.sql` (P91). Bis dahin antwortet
  /// PostgREST mit `PGRST202`. Ohne die Funktion kann auch noch kein Fakt
  /// archiviert sein, das Reisebuch ist also mit einer leeren Liste genau
  /// richtig. Gemeldet wird es trotzdem, nur der Name, damit jemand sieht,
  /// dass die Migration fehlt.
  @override
  Future<FactBatch> fetchMyArchivedFacts() async {
    final Object? raw;
    try {
      raw = await _dataSource.fetchMyArchivedFacts();
    } on FactRequestRejected catch (failure) {
      if (failure.code != functionMissingCode) {
        rethrow;
      }
      _diagnostics.report(DiagnosticEvent(archivedUnavailableEventName));
      return FactBatch.empty;
    }
    final result = _mapper.mapRecords(raw, archived: true);
    return _finish(
      facts: result.facts,
      defects: result.defects,
      query: FactQuery.all,
    );
  }

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) {
    throw UnsupportedError(
      'Live-Aktualisierung ist noch nicht umgesetzt. Ob Supabase-Realtime '
      'überhaupt kommt, ist die offene Entscheidung E-09 aus '
      'REBUILD_STATUS.md, Stufe 3, fällig in Phase 5. Bis dahin fetchFacts '
      'verwenden. Ein stiller Einmal-Strom stünde hier nicht: er sähe live '
      'aus und wäre es nicht.',
    );
  }

  /// Filtert, baut den Bericht und meldet ihn.
  FactBatch _finish({
    required List<Fact> facts,
    required List<FactDefect> defects,
    required FactQuery query,
  }) {
    final report = FactImportReport(defects);
    _reportDefects(report);
    return FactBatch(facts: _applyQuery(facts, query), report: report);
  }

  /// Wendet den Stadtfilter an.
  ///
  /// Im Client und nicht in der Abfrage, siehe [FactQuery]. Ein Fakt ohne
  /// Stadt fällt bei gesetztem Filter heraus, weil sich nicht entscheiden
  /// lässt, wohin er gehört.
  static List<Fact> _applyQuery(List<Fact> facts, FactQuery query) {
    final citySlug = query.citySlug;
    if (citySlug == null) {
      return facts;
    }
    return facts
        .where((fact) => fact.city?.matchesSlug(citySlug) ?? false)
        .toList();
  }

  /// Schiebt eine Zusammenfassung in die Diagnose-Senke.
  ///
  /// Nur Zähler, Arten und Feldnamen. Kein Titel, kein Text, keine Koordinate,
  /// keine Rohantwort: `cross-cutting-concerns.md` verbietet ganze
  /// Backend-Antworten im Log, und `security.md` §6 genaue Koordinaten. Die
  /// Fakt-Bezüge (`nr`) bleiben draußen, weil bei einem systematischen
  /// Datenfehler sonst 600 Nummern in einer Zeile stehen; wer sie braucht,
  /// liest `FactBatch.report`, der vollständig ist.
  void _reportDefects(FactImportReport report) {
    if (report.isClean) {
      return;
    }
    final attributes = <String, String>{
      'discarded': report.discardedFactCount.toString(),
      'degraded': report.degradedFieldCount.toString(),
    };
    for (final entry in report.countsByKind.entries) {
      attributes[entry.key.name] = entry.value.toString();
    }
    final fields = report.defects.map((defect) => defect.field).toSet().toList()
      ..sort();
    attributes['fields'] = fields.join(',');
    _diagnostics.report(DiagnosticEvent(defectEventName, attributes));
  }
}

/// Baut die Supabase-Fassung. **Nur `lib/app/` liest diesen Provider.**
///
/// ## Warum der Name die Implementierung nennt
///
/// Widgets und Notifier können diesen Provider nicht lesen: Regel 17
/// verbietet `presentation` jeden Import aus `data`, auch aus dem eigenen
/// Feature, und Regel 9 verbietet ihn jedem anderen Feature (E-32).
///
/// Der Name sagt deshalb, was der Provider ist: die Baustelle der Supabase-
/// Fassung. Wer ein `FactRepository` **benutzen** will, liest
/// `features/facts/application/fact_providers.dart`, der auf dem Vertrag
/// typisiert ist und die Implementierung nicht kennt.
///
/// Regel 7 und ADR-005 gelten: niemand instanziiert ein Repository selbst, es
/// entsteht genau hier.
final supabaseFactRepositoryProvider = Provider<FactRepository>(
  (ref) => SupabaseFactRepository(
    dataSource: ref.watch(factRemoteDataSourceProvider),
    diagnostics: ref.watch(diagnosticSinkProvider),
  ),
);
