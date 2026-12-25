import 'package:fact_app/features/facts/data/datasources/remote/fact_remote_data_source.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/services/supabase/stored_picture_address.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Liest die `facts`-Tabelle über Supabase.
///
/// ADR-001: Supabase-spezifischer Code ist in der Datenschicht erlaubt und nur
/// dort. Diese Datei ist die einzige im Feature `facts`, die den Vendor-Client
/// überhaupt sieht.
///
/// ## Hier werden Infrastrukturfehler übersetzt
///
/// `cross-cutting-concerns.md`: „Infrastructure exceptions are translated at
/// the data/service boundary." Das passiert an der engsten Stelle, direkt am
/// Vendor-Aufruf, damit eine `PostgrestException` nirgends sonst auftaucht.
/// Weder das Repository noch die Domäne kennen den Typ.
class SupabaseFactRemoteDataSource implements FactRemoteDataSource {
  /// [client] kommt aus `supabaseClientProvider`.
  SupabaseFactRemoteDataSource(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Name der Tabelle.
  static const String table = 'facts';

  /// Die Funktion für die eigenen archivierten Fakten (P92, P96).
  static const String archivedFunction = 'get_my_archived_facts';

  /// PostgREST-Codes, die eine verweigerte Berechtigung bedeuten.
  ///
  /// `42501` ist der SQLSTATE `insufficient_privilege`, den eine abgelehnte
  /// RLS-Policy auslöst. `PGRST301` ist ein JWT, das sich nicht
  /// prüfen lässt, `PGRST303` ein abgelaufenes (gemessen, E-320). `PGRST302`
  /// ist eine fehlgeschlagene Anmeldung an der API.
  static const Set<String> accessDeniedCodes = <String>{
    '42501',
    'PGRST301',
    'PGRST302',
    'PGRST303',
  };

  final SupabaseClient _client;

  /// Wie lange ein einzelner Fakt höchstens braucht (E-141).
  ///
  /// Nur der einzelne: eine Seite der ganzen Liste darf auf langsamem Netz
  /// länger dauern, sonst käme sie dort nie an.
  final Duration _timeout;

  @override
  Future<Object?> fetchPublishedFactPage({
    required int? after,
    required int pageSize,
  }) {
    return _translateFailures(() async {
      final published = _client.from(table).select().eq('is_approved', true);
      return _withPictureAddresses(
        await (after == null ? published : published.gt('id', after))
            .order('id', ascending: true)
            .limit(pageSize),
      );
    });
  }

  @override
  Future<Object?> fetchFactById(int id) {
    return _translateFailures(
      () async => _withPictureAddresses(
        await _client
            .from(table)
            .select()
            .eq('id', id)
            .limit(1)
            .timeout(_timeout),
      ),
    );
  }

  /// Die View nennt für das Titelbild Pfade im Speicher, der Mapper braucht
  /// Adressen (P128).
  List<Map<String, dynamic>> _withPictureAddresses(
    List<Map<String, dynamic>> rows,
  ) => <Map<String, dynamic>>[
    for (final Map<String, dynamic> row in rows)
      if (row['hint_media'] case final Map<String, dynamic> media)
        <String, dynamic>{
          ...row,
          'hint_media': <String, dynamic>{
            ...media,
            for (final String size in const <String>['url', 'thumb_url'])
              size: storedPictureAddress(_client, media[size])?.toString(),
          },
        }
      else
        row,
  ];

  @override
  Future<Object?> fetchMyArchivedFacts() {
    return _translateFailures(
      () => _client.rpc<Object?>(archivedFunction).timeout(_timeout),
    );
  }

  /// Führt [request] aus und übersetzt jeden Fehlschlag in eine `FactFailure`.
  ///
  /// Die Zuordnung ist absichtlich grob und dafür ehrlich:
  ///
  /// * `PostgrestException` mit einem Code aus [accessDeniedCodes] und jede
  ///   `AuthException` werden `FactAccessDenied`.
  /// * Jede andere `PostgrestException` wird `FactRequestRejected`: falsche
  ///   Spalte, verschobenes Schema, kaputter Filter. Wiederholen hilft nicht.
  /// * Alles übrige wird `FactBackendUnreachable`, mit Stacktrace.
  ///
  /// Warum der letzte Fall so breit ist: „offline" von „Server kaputt" zu
  /// trennen bräuchte ein Konnektivitätssignal, und ein Paket dafür ist eine
  /// Entscheidung der Stufe 3. Zu raten wäre schlechter, weil die Präsentation
  /// aus der Unterscheidung eine Handlungsempfehlung ableitet.
  ///
  /// Was **nicht** mitgenommen wird: die Fehlermeldung des Backends. Sie kann
  /// Spaltennamen und Bruchstücke der Anfrage enthalten, und `security.md`
  /// verlangt, dass Backend-Details den Nutzer nicht erreichen. Der Code
  /// genügt zur Diagnose.
  static Future<Object?> _translateFailures(
    Future<Object?> Function() request,
  ) async {
    try {
      return await request();
    } on PostgrestException catch (error, stackTrace) {
      final code = error.code;
      if (code != null && accessDeniedCodes.contains(code)) {
        throw FactAccessDenied(code: code, stackTrace: stackTrace);
      }
      throw FactRequestRejected(code: code, stackTrace: stackTrace);
    } on AuthException catch (error, stackTrace) {
      throw FactAccessDenied(code: error.statusCode, stackTrace: stackTrace);
    } catch (error, stackTrace) {
      throw FactBackendUnreachable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
  }
}

/// Die Datenquelle für Fakten. **Nur `lib/app/` und der Provider daneben lesen
/// ihn**, siehe unten.
///
/// Regel 7 und ADR-005 gelten: niemand baut sich eine Datenquelle selbst
/// zusammen, sie entsteht genau hier. Der Provider steht neben der
/// Implementierung, die er baut.
///
/// ## Warum Widgets und Notifier ihn nicht lesen
///
/// **Sie können es nicht:** Regel 17 verbietet `presentation` jeden Import aus
/// `data`, auch aus dem eigenen Feature, und Regel 9 verbietet ihn jedem
/// anderen Feature. Siehe E-32.
///
/// Wer ein `FactRepository` **benutzen** will, liest
/// `features/facts/application/fact_providers.dart`. Eine `FactRemoteDataSource`
/// benutzt außerhalb von `data/` niemand.
final factRemoteDataSourceProvider = Provider<FactRemoteDataSource>(
  (ref) => SupabaseFactRemoteDataSource(ref.watch(supabaseClientProvider)),
);
