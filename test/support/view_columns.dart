import 'dart:io';

/// Liest die Spaltennamen der letzten `create [or replace] view public.<view>`
/// aus den Migrationen, für Spaltenverträge zwischen Adapter und View.
Set<String> viewColumns(Directory migrations, {required String view}) {
  final List<File> files =
      migrations
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  final RegExp start = RegExp(
    r'create\s+(or\s+replace\s+)?view\s+public\.'
    '${RegExp.escape(view)}'
    r'\b[^\n]*\n\s*select\s',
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
    throw StateError('Keine Definition von public.$view in den Migrationen.');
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
