import 'dart:math';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/facts/data/datasources/remote/fact_remote_data_source.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_fact_repository.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_defect.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/recording_diagnostic_sink.dart';
import '../fact_row_fixtures.dart';

/// Verhalten des Repositories, mit einer Attrappe statt Supabase.
///
/// Es gibt in dieser Umgebung keinen Zugang zu einer echten Supabase-Instanz,
/// und das ist für diese Tests auch richtig: geprüft wird die Koordination
/// (Seitenbildung, Filter, Bericht, Fehlerdurchgriff), nicht das Netz.
/// `docs/engineering/testing.md` verlangt für Attrappen ausdrücklich echtes
/// Verhalten und keine Konservenantwort, deshalb bildet [FakeFactDataSource]
/// die Seitenbildung wirklich nach.
void main() {
  group('Seitenbildung', () {
    test('erst eine leere Seite beendet den Lauf', () async {
      final source = FakeFactDataSource(rowsFor(<int>[1, 2, 3]));
      final repository = SupabaseFactRepository(dataSource: source);

      final batch = await repository.fetchFacts();

      expect(batch.facts, hasLength(3));
      // Eine kurze Seite reicht nicht: der Server könnte sie gekürzt haben.
      expect(source.requestedAfter, <int?>[null, 3]);
      expect(batch.report.isClean, isTrue);
    });

    test('eine leere Antwort ergibt eine leere Liste ohne Mangel', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(<Map<String, dynamic>>[]),
      );

      final batch = await repository.fetchFacts();

      expect(batch.facts, isEmpty);
      expect(batch.isEmpty, isTrue);
      expect(batch.report.isClean, isTrue);
    });

    test('volle Seiten werden nachgeladen, bis nichts mehr kommt', () async {
      final source = FakeFactDataSource(
        rowsFor(List<int>.generate(2500, (index) => index + 1)),
      );
      final repository = SupabaseFactRepository(
        dataSource: source,
        pageSize: 1000,
      );

      final batch = await repository.fetchFacts();

      expect(batch.facts, hasLength(2500));
      expect(source.requestedAfter, <int?>[null, 1000, 2000, 2500]);
      // Die Reihenfolge bleibt aufsteigend nach id, über Seitengrenzen hinweg.
      expect(batch.facts.first.id.value, 1);
      expect(batch.facts.last.id.value, 2500);
    });

    test(
      'ein Server, der jede Antwort kürzt, verschluckt keinen Fakt',
      () async {
        final repository = SupabaseFactRepository(
          dataSource: FakeFactDataSource(
            rowsFor(<int>[1, 2, 3, 4, 5, 6, 7]),
            maxRows: 3,
          ),
          pageSize: 5,
        );

        final batch = await repository.fetchFacts();

        expect(idsOf(batch), <int>[1, 2, 3, 4, 5, 6, 7]);
      },
    );

    test('was zwischen zwei Seiten geschieht, kostet keinen anderen Fakt '
        'und verdoppelt keinen', () async {
      final source = FakeFactDataSource(rowsFor(<int>[10, 20, 30, 40, 50]));
      source.beforePage = (int page) {
        if (page == 2) {
          // 10 wird archiviert: mit OFFSET rückte 30 auf und fiele durch.
          // 5 wird veröffentlicht: mit OFFSET käme 20 ein zweites Mal.
          // 45 wird veröffentlicht und ist gleich dabei.
          source.rows
            ..removeWhere((row) => row['id'] == 10)
            ..insertAll(0, rowsFor(<int>[5]))
            ..insertAll(4, rowsFor(<int>[45]));
        }
      };
      final repository = SupabaseFactRepository(
        dataSource: source,
        pageSize: 2,
      );

      final batch = await repository.fetchFacts();

      expect(idsOf(batch), <int>[10, 20, 30, 40, 45, 50]);
      expect(batch.report.isClean, isTrue);
    });

    test('Kennungen als Text blättern genauso', () async {
      final rows = rowsFor(<int>[9, 10, 11, 100]);
      for (final row in rows) {
        row['id'] = '${row['id']}';
      }
      final source = FakeFactDataSource(rows);

      final batch = await SupabaseFactRepository(
        dataSource: source,
        pageSize: 2,
      ).fetchFacts();

      expect(idsOf(batch), <int>[9, 10, 11, 100]);
      expect(source.requestedAfter, <int?>[null, 10, 100]);
    });

    test('ein unbrauchbarer Fakt am Ende der Seite hält nichts auf', () async {
      final rows = rowsFor(<int>[1, 2, 3, 4]);
      rows[1].remove('titel');

      final batch = await SupabaseFactRepository(
        dataSource: FakeFactDataSource(rows),
        pageSize: 2,
      ).fetchFacts();

      expect(idsOf(batch), <int>[1, 3, 4]);
      expect(batch.report.defects.single.field, 'titel');
    });

    test('ein Server ohne Fortschritt beendet den Lauf mit Befund', () async {
      final batch = await SupabaseFactRepository(
        dataSource: BrokenShapeDataSource(rowsFor(<int>[1, 2])),
        pageSize: 2,
      ).fetchFacts();

      expect(idsOf(batch), <int>[1, 2]);
      expect(
        batch.report.defects.single.kind,
        FactDefectKind.unexpectedMappingError,
      );
    });

    test('Mängel aus mehreren Seiten landen in einem Bericht', () async {
      final rows = rowsFor(List<int>.generate(1500, (index) => index + 1));
      rows[0]['hero'] = 'kaputt';
      rows[1200]['puzzle_fit'] = 'mittel';
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(rows),
      );

      final batch = await repository.fetchFacts();

      expect(batch.facts, hasLength(1500));
      expect(batch.report.defects, hasLength(2));
      expect(
        batch.report.countsByKind[FactDefectKind.optionalFieldUnusable],
        1,
      );
      expect(batch.report.countsByKind[FactDefectKind.obsoleteFieldShape], 1);
    });

    test('eine Antwort, die keine Liste ist, beendet den Lauf', () async {
      final repository = SupabaseFactRepository(
        dataSource: BrokenShapeDataSource(<String, dynamic>{'message': 'nope'}),
      );

      final batch = await repository.fetchFacts();

      expect(batch.facts, isEmpty);
      expect(batch.report.defects.single.kind, FactDefectKind.responseNotAList);
    });
  });

  group('Stadtfilter', () {
    test('ohne Filter kommen alle Städte', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(citiesFixture()),
      );

      final batch = await repository.fetchFacts();

      expect(batch.facts, hasLength(4));
    });

    test(
      'der Filter vergleicht über den Slug, nicht über den Anzeigenamen',
      () async {
        final repository = SupabaseFactRepository(
          dataSource: FakeFactDataSource(citiesFixture()),
        );

        final batch = await repository.fetchFacts(
          query: const FactQuery(citySlug: 'muenchen'),
        );

        expect(batch.facts, hasLength(1));
        expect(batch.facts.single.city?.displayName, 'München');
      },
    );

    test('auch der Anzeigename als Filterwert trifft', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(citiesFixture()),
      );

      final batch = await repository.fetchFacts(
        query: const FactQuery(citySlug: 'München'),
      );

      expect(batch.facts, hasLength(1));
    });

    test('ein Fakt ohne Stadt fällt bei gesetztem Filter heraus', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(citiesFixture()),
      );

      final batch = await repository.fetchFacts(
        query: const FactQuery(citySlug: 'muenchen'),
      );

      expect(batch.facts.where((fact) => fact.city == null), isEmpty);
    });

    test('der Filter unterdrückt den Bericht nicht', () async {
      // Wichtig: ein Fakt aus einer anderen Stadt darf herausgefiltert werden,
      // sein Datenmangel darf aber nicht mitverschwinden. Sonst wäre der
      // Bericht vom Filter abhängig und damit als Diagnose wertlos.
      final rows = citiesFixture();
      rows[1]['hero'] = 'kaputt';
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(rows),
      );

      final batch = await repository.fetchFacts(
        query: const FactQuery(citySlug: 'muenchen'),
      );

      expect(batch.facts, hasLength(1));
      expect(batch.report.defects, hasLength(1));
    });
  });

  group('Einzelabruf', () {
    test('liefert genau einen Fakt', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(rowsFor(<int>[1004])),
      );

      final batch = await repository.fetchFactById(const FactId(1004));

      expect(batch.singleOrNull?.id.value, 1004);
    });

    test('nicht gefunden ist kein Fehlschlag', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(<Map<String, dynamic>>[]),
      );

      final batch = await repository.fetchFactById(const FactId(9999));

      expect(batch.singleOrNull, isNull);
      expect(batch.report.isClean, isTrue);
    });

    test('ein defekter Datensatz ergibt kein Fakt und einen Befund', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(<Map<String, dynamic>>[
          <String, dynamic>{'id': 1004},
        ]),
      );

      final batch = await repository.fetchFactById(const FactId(1004));

      expect(batch.singleOrNull, isNull);
      expect(batch.report.defects.single.field, 'titel');
    });
  });

  group('Fehlschläge', () {
    test('eine FactFailure der Datenquelle geht unverändert durch', () async {
      final repository = SupabaseFactRepository(
        dataSource: FailingDataSource(const FactAccessDenied(code: 'PGRST301')),
      );

      await expectLater(
        repository.fetchFacts(),
        throwsA(
          isA<FactAccessDenied>().having((f) => f.code, 'code', 'PGRST301'),
        ),
      );
    });

    test(
      'ein Fehlschlag wird nicht zu einer leeren Liste geschluckt',
      () async {
        // Genau das war der alte Ausfall: kein Fehler sichtbar, nur eine leere
        // Karte. Ein Fehlschlag muss sichtbar bleiben.
        final repository = SupabaseFactRepository(
          dataSource: FailingDataSource(const FactBackendUnreachable()),
        );

        await expectLater(
          repository.fetchFacts(),
          throwsA(isA<FactBackendUnreachable>()),
        );
      },
    );

    test('ein Fehlschlag auf der zweiten Seite bricht den Lauf ab', () async {
      final repository = SupabaseFactRepository(
        dataSource: FailOnSecondPageDataSource(
          rowsFor(
            List<int>.generate(
              SupabaseFactRepository.pageSize,
              (index) => index + 1,
            ),
          ),
        ),
      );

      await expectLater(
        repository.fetchFacts(),
        throwsA(isA<FactRequestRejected>()),
      );
    });

    test('die Fehlschlag-Arten tragen ihren Kurznamen', () {
      expect(const FactAccessDenied().kind, 'accessDenied');
      expect(const FactRequestRejected().kind, 'requestRejected');
      expect(const FactBackendUnreachable().kind, 'backendUnreachable');
      expect(
        const FactAccessDenied(code: '42501').toString(),
        contains('42501'),
      );
    });
  });

  group('Diagnose', () {
    test('ein sauberer Lauf meldet nichts', () async {
      final sink = RecordingDiagnosticSink();
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(rowsFor(<int>[1, 2])),
        diagnostics: sink,
      );

      await repository.fetchFacts();

      expect(sink.events, isEmpty);
    });

    test('Mängel werden als zählbares Ereignis gemeldet', () async {
      final rows = rowsFor(<int>[1, 2, 3]);
      rows[1]['hero'] = 'kaputt';
      rows[2].remove('id');
      final sink = RecordingDiagnosticSink();
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(rows),
        diagnostics: sink,
      );

      final batch = await repository.fetchFacts();

      expect(batch.facts, hasLength(2));
      final event = sink.events.single;
      expect(event.name, SupabaseFactRepository.defectEventName);
      expect(event.attributes['discarded'], '1');
      expect(event.attributes['degraded'], '1');
      expect(event.attributes['optionalFieldUnusable'], '1');
      expect(event.attributes['requiredFieldUnusable'], '1');
      expect(event.attributes['fields'], 'hero,id');
    });

    test('das Ereignis trägt keinen Inhalt und keine Koordinate', () async {
      final rows = rowsFor(<int>[1]);
      rows[0]['hero'] = 'kaputt';
      final sink = RecordingDiagnosticSink();
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(rows),
        diagnostics: sink,
      );

      await repository.fetchFacts();

      final serialized = sink.events.single.attributes.values.join(' ');
      expect(serialized, isNot(contains('Glyptothek')));
      expect(serialized, isNot(contains('48.1')));
      expect(serialized, isNot(contains('11.5')));
      expect(serialized, isNot(contains('MUC_')));
    });

    test('die Standardsenke schluckt still', () {
      const sink = SilentDiagnosticSink();

      expect(() => sink.report(DiagnosticEvent('x')), returnsNormally);
    });

    test('die Attribute eines Ereignisses sind unveränderlich', () {
      final event = DiagnosticEvent('x', <String, String>{'a': 'b'});

      expect(() => event.attributes['c'] = 'd', throwsUnsupportedError);
    });
  });

  group('fetchMyArchivedFacts (P96, J79)', () {
    test('liest die Liste und markiert jeden Fakt als archiviert', () async {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(
          <Map<String, dynamic>>[],
          archivedRows: rowsFor(<int>[7, 9]),
        ),
      );

      final batch = await repository.fetchMyArchivedFacts();

      expect(batch.facts.map((fact) => fact.id.value), <int>[7, 9]);
      expect(batch.facts.every((fact) => fact.isArchived), isTrue);
      expect(batch.facts.any((fact) => fact.isApproved), isFalse);
      expect(batch.report.isClean, isTrue);
    });

    test('fehlt die Funktion auf dem Server, ist die Liste leer', () async {
      // Die Live-Datenbank, solange `20261222100000_archive_fact.sql` dort
      // wartet: PostgREST antwortet 404 mit PGRST202.
      final sink = RecordingDiagnosticSink();
      final repository = SupabaseFactRepository(
        dataSource: FailingDataSource(
          const FactRequestRejected(code: 'PGRST202'),
        ),
        diagnostics: sink,
      );

      final batch = await repository.fetchMyArchivedFacts();

      expect(batch.facts, isEmpty);
      expect(batch.report.isClean, isTrue);
      // Einmal gemeldet, damit jemand sieht, dass die Migration fehlt.
      expect(sink.names, <String>[
        SupabaseFactRepository.archivedUnavailableEventName,
      ]);
    });

    test('jeder andere Fehlschlag geht durch', () async {
      for (final FactFailure failure in <FactFailure>[
        const FactRequestRejected(code: '42883'),
        const FactAccessDenied(code: '42501'),
        const FactBackendUnreachable(code: 'SocketException'),
      ]) {
        final repository = SupabaseFactRepository(
          dataSource: FailingDataSource(failure),
        );

        await expectLater(
          repository.fetchMyArchivedFacts(),
          throwsA(same(failure)),
          reason: '${failure.code}',
        );
      }
    });

    test('Mängel landen im Bericht wie bei der Liste', () async {
      final rows = rowsFor(<int>[7, 8]);
      rows[1].remove('titel');
      final sink = RecordingDiagnosticSink();
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(
          <Map<String, dynamic>>[],
          archivedRows: rows,
        ),
        diagnostics: sink,
      );

      final batch = await repository.fetchMyArchivedFacts();

      expect(batch.facts.map((fact) => fact.id.value), <int>[7]);
      expect(batch.report.discardedFactCount, 1);
      expect(sink.names, <String>[SupabaseFactRepository.defectEventName]);
    });
  });

  group('watchFacts', () {
    test('sagt deutlich, dass Realtime noch nicht entschieden ist', () {
      final repository = SupabaseFactRepository(
        dataSource: FakeFactDataSource(<Map<String, dynamic>>[]),
      );

      expect(
        () => repository.watchFacts(),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('E-09'),
          ),
        ),
      );
    });
  });
}

/// Zeilen mit den angegebenen Kennungen.
List<Map<String, dynamic>> rowsFor(List<int> ids) {
  return ids
      .map(
        (id) => factRow(
          overrides: <String, Object?>{
            'id': id,
            'nr': 'MUC_${id.toString().padLeft(3, '0')}',
          },
        ),
      )
      .toList();
}

/// Die Kennungen in der Reihenfolge, in der sie ankamen.
List<int> idsOf(FactBatch batch) =>
    batch.facts.map((fact) => fact.id.value).toList();

/// Vier Zeilen aus drei Städten, eine davon ohne Stadt.
List<Map<String, dynamic>> citiesFixture() {
  return <Map<String, dynamic>>[
    factRow(overrides: <String, Object?>{'id': 1, 'city': 'München'}),
    factRow(overrides: <String, Object?>{'id': 2, 'city': 'Nürnberg'}),
    factRow(overrides: <String, Object?>{'id': 3, 'city': 'Passau'}),
    factRow(overrides: <String, Object?>{'id': 4, 'city': null}),
  ];
}

/// Attrappe, die echte Seitenbildung nachbildet.
class FakeFactDataSource implements FactRemoteDataSource {
  FakeFactDataSource(
    this.rows, {
    this.archivedRows = const <Object?>[],
    this.maxRows,
  });

  /// Was `get_my_archived_facts()` liefert.
  final Object? archivedRows;

  /// Der gesamte Bestand, aus dem Seiten geschnitten werden.
  final List<Map<String, dynamic>> rows;

  /// Nach welchen Kennungen gefragt wurde, in Reihenfolge.
  final List<int?> requestedAfter = <int?>[];

  /// `max_rows` des Servers: mehr kommt nie, auch wenn mehr verlangt ist.
  final int? maxRows;

  /// Was am Server passiert, bevor er die so-und-sovielte Seite beantwortet.
  void Function(int page)? beforePage;

  @override
  Future<Object?> fetchPublishedFactPage({
    required int? after,
    required int pageSize,
  }) async {
    requestedAfter.add(after);
    beforePage?.call(requestedAfter.length);
    int? idOf(Map<String, dynamic> row) => int.tryParse('${row['id']}');
    return rows
        .where((row) => after == null || (idOf(row) ?? 0) > after)
        .take(maxRows == null ? pageSize : min(pageSize, maxRows!))
        .toList();
  }

  @override
  Future<Object?> fetchFactById(int id) async => rows;

  @override
  Future<Object?> fetchMyArchivedFacts() async => archivedRows;
}

/// Attrappe, die etwas liefert, das gar keine Liste ist.
class BrokenShapeDataSource implements FactRemoteDataSource {
  BrokenShapeDataSource(this.response);

  /// Was zurückkommt.
  final Object? response;

  @override
  Future<Object?> fetchPublishedFactPage({
    required int? after,
    required int pageSize,
  }) async => response;

  @override
  Future<Object?> fetchFactById(int id) async => response;

  @override
  Future<Object?> fetchMyArchivedFacts() async => response;
}

/// Attrappe, die sofort scheitert.
class FailingDataSource implements FactRemoteDataSource {
  FailingDataSource(this.failure);

  /// Der Fehlschlag, den die Datenquelle wirft.
  final FactFailure failure;

  @override
  Future<Object?> fetchPublishedFactPage({
    required int? after,
    required int pageSize,
  }) async => throw failure;

  @override
  Future<Object?> fetchFactById(int id) async => throw failure;

  @override
  Future<Object?> fetchMyArchivedFacts() async => throw failure;
}

/// Attrappe, die erst auf der zweiten Seite scheitert.
class FailOnSecondPageDataSource implements FactRemoteDataSource {
  FailOnSecondPageDataSource(this.firstPage);

  /// Die erste, vollständige Seite.
  final List<Map<String, dynamic>> firstPage;

  @override
  Future<Object?> fetchPublishedFactPage({
    required int? after,
    required int pageSize,
  }) async {
    if (after == null) {
      return firstPage;
    }
    throw const FactRequestRejected(code: '42703');
  }

  @override
  Future<Object?> fetchFactById(int id) async => firstPage;

  @override
  Future<Object?> fetchMyArchivedFacts() async => const <Object?>[];
}
