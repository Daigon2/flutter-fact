import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kein Text steht im Blocksatz (E-132)', () {
    // Flutter kann keine Silben trennen. Im Blocksatz reißen in schmalen
    // Spalten handbreite Lücken auf, gesehen am Emulator in P46.
    final List<String> justified = <String>[
      for (final FileSystemEntity file in Directory(
        'lib',
      ).listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains('TextAlign.justify'))
          file.path,
    ];

    expect(justified, isEmpty);
  });
}
