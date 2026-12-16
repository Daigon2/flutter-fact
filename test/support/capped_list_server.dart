import 'dart:convert';

import 'package:http/http.dart' as http;

/// Antwortet wie PostgREST auf eine Liste: Filter, Reihenfolge, `limit`, und
/// nie mehr als [maxRows] Zeilen, ohne Hinweis darauf.
///
/// Am 16.12.2026 an PostgREST 16.1 mit `db-max-rows=1000` nachgemessen.
class CappedListServer {
  CappedListServer(this.rows, {this.maxRows = 1000});

  final List<Map<String, Object?>> rows;
  final int maxRows;

  /// Läuft nach jeder Antwort, etwa um von einem zweiten Gerät aus zu löschen.
  void Function()? afterReply;

  http.Response call(http.Request request) {
    final Map<String, String> query = request.url.queryParameters;
    final String orderedBy = query['order']!.split('.').first;
    final String? above = query['fact_id'];
    if (above != null && !above.startsWith('gt.')) {
      throw UnsupportedError(above);
    }
    final int? limit = int.tryParse(query['limit'] ?? '');
    final List<Map<String, Object?>> found =
        rows
            .where(
              (Map<String, Object?> row) =>
                  above == null ||
                  (row['fact_id']! as int) > int.parse(above.substring(3)),
            )
            .toList()
          ..sort(
            (Map<String, Object?> a, Map<String, Object?> b) =>
                (a[orderedBy]! as Comparable<Object?>).compareTo(b[orderedBy]),
          );
    final int count = limit == null || limit > maxRows ? maxRows : limit;
    final http.Response response = http.Response.bytes(
      utf8.encode(jsonEncode(found.take(count).toList())),
      200,
      headers: <String, String>{'content-type': 'application/json'},
      request: request,
    );
    afterReply?.call();
    return response;
  }
}

/// [count] Einträge, deren Zeiten **gegen** die Kennungen laufen: der höchste
/// Fakt ist der älteste. Sonst fiele nicht auf, wenn niemand nach der Zeit
/// ordnet.
List<Map<String, Object?>> listRows(int count, {required String timeColumn}) =>
    <Map<String, Object?>>[
      for (int id = 1; id <= count; id++)
        <String, Object?>{
          'fact_id': id,
          timeColumn: DateTime.utc(
            2026,
          ).add(Duration(minutes: count - id)).toIso8601String(),
        },
    ];
