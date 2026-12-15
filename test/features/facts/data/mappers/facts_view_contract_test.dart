// Spaltenvertrag zwischen `FactMapper` und der View `public.facts`.
//
// Die Fixtures in `fact_row_fixtures.dart` stammen aus der PWA. Fehlt der View
// eine Spalte, die der Mapper liest, liefert der Mapper still null, und alle
// Mapper-Tests bleiben grün. Dieser Test liest deshalb die View-Definition
// direkt aus der letzten Migration, die sie anlegt, und vergleicht sie mit den
// Schlüsseln, die der Mapper im Quelltext abfragt.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Schlüssel, die der Mapper liest, die Dairens View aber nicht liefert.
/// Jeder Eintrag ist eine bekannte Lücke, kein Versehen. Liefert die View
/// eine davon, schlägt der zweite Test an, und der Eintrag muss hier raus.
const Map<String, String> knownAbsent = <String, String>{
  'nr': 'Altnummer der PWA; das Schema nutzt die numerische id',
  'rating': 'Bewertungen sind nach v1 geparkt (E3)',
  'bewertungen': 'Bewertungen sind nach v1 geparkt (E3)',
  'created_by': 'Autor ist per Spaltenrecht verborgen',
  'created_at': 'die View liefert published_at',
  'hint_media': 'Medien-Finalisierung fehlt im Schema',
  'next_hints': 'Stationshinweise ohne öffentlichen Lesezugriff (P15)',
  'next_station_hint': 'Stationshinweise ohne öffentlichen Lesezugriff (P15)',
};

/// Liest die Spaltennamen der letzten `create [or replace] view public.facts`.
Set<String> viewColumns(Directory migrations) {
  final List<File> files =
      migrations
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  final RegExp start = RegExp(
    r'create\s+(or\s+replace\s+)?view\s+public\.facts\b[^\n]*\n\s*select\s',
    caseSensitive: false,
  );
  String? body;
  for (final File file in files) {
    final String sql = file.readAsStringSync();
    for (final RegExpMatch m in start.allMatches(sql)) {
      body = sql.substring(m.end);
    }
  }
  if (body == null) {
    throw StateError('Keine Definition von public.facts in den Migrationen.');
  }
  // Die Auswahlliste endet am ersten `from` auf Klammertiefe 0.
  final List<String> items = <String>[];
  int depth = 0;
  int itemStart = 0;
  final String lower = body.toLowerCase();
  for (int i = 0; i < body.length; i++) {
    final String c = body[i];
    if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
    } else if (depth == 0 && c == ',') {
      items.add(body.substring(itemStart, i));
      itemStart = i + 1;
    } else if (depth == 0 &&
        RegExp(r'\sfrom\s').matchAsPrefix(lower, i) != null) {
      items.add(body.substring(itemStart, i));
      break;
    }
  }
  return <String>{
    for (final String item in items)
      RegExp(
        r'([A-Za-z_][A-Za-z0-9_]*)\s*$',
      ).firstMatch(item.trim())!.group(1)!,
  };
}

/// Liest die Schlüssel, die `FactMapper` über seinen Reader abfragt.
Set<String> mapperKeys(File mapper) => <String>{
  for (final RegExpMatch m in RegExp(
    r"reader\.\w+\('([a-z_0-9]+)'",
  ).allMatches(mapper.readAsStringSync()))
    m.group(1)!,
};

void main() {
  final Set<String> columns = viewColumns(Directory('supabase/migrations'));
  final Set<String> keys = mapperKeys(
    File('lib/features/facts/data/mappers/fact_mapper.dart'),
  );

  test('die View-Definition wird gefunden und hat die Kernspalten', () {
    expect(
      columns,
      containsAll(<String>[
        'id',
        'titel',
        'text',
        'lat',
        'lng',
        'city',
        'kategorie',
        '_i18n',
        'puzzle_fit',
      ]),
    );
  });

  test('jede Spalte, die der Mapper liest, liefert die View oder ist '
      'eine bekannte Lücke', () {
    expect(
      keys.difference(columns).difference(knownAbsent.keys.toSet()),
      isEmpty,
      reason:
          'Der Mapper liest Spalten, die public.facts nicht hat. '
          'Entweder die View ergänzen (Migration) oder bewusst in '
          'knownAbsent aufnehmen.',
    );
  });

  test('keine bekannte Lücke ist inzwischen geschlossen', () {
    expect(
      knownAbsent.keys.toSet().intersection(columns),
      isEmpty,
      reason:
          'Die View liefert jetzt eine Spalte aus knownAbsent. '
          'Eintrag entfernen und die Mapper-Tests mit echten Werten prüfen.',
    );
  });

  test('knownAbsent enthält nur Schlüssel, die der Mapper wirklich liest', () {
    expect(knownAbsent.keys.toSet().difference(keys), isEmpty);
  });
}
