import 'dart:io';
import 'dart:typed_data';

/// Die Zeichen, die jede mitgelieferte Schriftdatei selbst malen kann, nach
/// Dateiname (E-841). `flutter test` und die App nehmen dieselben Dateien.
Map<String, Set<int>> appFontCharacters() => <String, Set<int>>{
  for (final FileSystemEntity file in Directory('assets/fonts').listSync())
    if (file is File && file.path.endsWith('.ttf'))
      file.uri.pathSegments.last: fontCharacters(file.readAsBytesSync()),
};

/// Liest die Zeichentabelle (`cmap`) einer TrueType-Datei.
///
/// Kennt die Formate 4 und 12, andere benutzen die Schriften der App nicht.
Set<int> fontCharacters(Uint8List bytes) {
  final ByteData data = ByteData.sublistView(bytes);
  final int cmap = _tableAt(data, 'cmap');
  final Set<int> characters = <int>{};
  for (int i = 0; i < data.getUint16(cmap + 2); i++) {
    final int table = cmap + data.getUint32(cmap + 4 + i * 8 + 4);
    switch (data.getUint16(table)) {
      case 4:
        _readFormat4(data, table, characters);
      case 12:
        _readFormat12(data, table, characters);
    }
  }
  if (characters.isEmpty) {
    throw const FormatException('Keine lesbare Zeichentabelle');
  }
  return characters;
}

int _tableAt(ByteData data, String name) {
  for (int i = 0; i < data.getUint16(4); i++) {
    final int record = 12 + i * 16;
    final String tag = String.fromCharCodes(<int>[
      for (int c = 0; c < 4; c++) data.getUint8(record + c),
    ]);
    if (tag == name) {
      return data.getUint32(record + 8);
    }
  }
  throw FormatException('Tabelle "$name" fehlt');
}

void _readFormat4(ByteData data, int table, Set<int> into) {
  final int doubled = data.getUint16(table + 6);
  final int ends = table + 14;
  final int starts = ends + doubled + 2;
  final int deltas = starts + doubled;
  final int offsets = deltas + doubled;
  for (int s = 0; s < doubled; s += 2) {
    final int start = data.getUint16(starts + s);
    final int offset = data.getUint16(offsets + s);
    for (int c = start; c <= data.getUint16(ends + s) && c != 0xFFFF; c++) {
      int glyph = c;
      if (offset != 0) {
        glyph = data.getUint16(offsets + s + offset + (c - start) * 2);
        if (glyph == 0) {
          continue;
        }
      }
      if ((glyph + data.getUint16(deltas + s)) & 0xFFFF != 0) {
        into.add(c);
      }
    }
  }
}

void _readFormat12(ByteData data, int table, Set<int> into) {
  for (int g = 0; g < data.getUint32(table + 12); g++) {
    final int group = table + 16 + g * 12;
    for (int c = data.getUint32(group); c <= data.getUint32(group + 4); c++) {
      into.add(c);
    }
  }
}
