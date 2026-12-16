import 'dart:io';

import 'package:fact_app/features/facts/data/repositories/supabase_fact_repository.dart';
import 'package:fact_app/services/supabase/key_pages.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Blättern selbst prüfen die Tests der beiden Adapter, die es benutzen.
void main() {
  test('keine Seite ist größer, als der Server je Antwort liefert', () {
    final String config = File('supabase/config.toml').readAsStringSync();
    final int maxRows = int.parse(
      RegExp(
        r'^max_rows = (\d+)',
        multiLine: true,
      ).firstMatch(config)!.group(1)!,
    );

    expect(keyPageSize, lessThanOrEqualTo(maxRows));
    expect(SupabaseFactRepository.pageSize, lessThanOrEqualTo(maxRows));
  });

  test('eine volle Seite ohne Fortschritt bricht ab, statt zu kreisen', () {
    final List<Map<String, dynamic>> same = <Map<String, dynamic>>[
      for (int id = 1; id <= keyPageSize; id++) <String, dynamic>{'id': id},
    ];

    expect(
      readAllByKey(key: 'id', fetchPage: (_) async => same),
      throwsFormatException,
    );
  });
}
