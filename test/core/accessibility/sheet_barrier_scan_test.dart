import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ohne eigenen Namen heißt die Fläche hinter einem Blatt auf Deutsch
/// „Gitter“, so übersetzt es Flutter (P121, E-621).
void main() {
  test('jedes Blatt nennt seine Fläche dahinter', () {
    final List<String> unnamed = <String>[
      for (final FileSystemEntity file in Directory(
        'lib',
      ).listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final String call
              in file.readAsStringSync().split('showModalBottomSheet<').skip(1))
            if (!call
                .substring(0, call.length < 600 ? call.length : 600)
                .contains('barrierLabel:'))
              file.path,
    ];
    expect(unnamed, isEmpty);
  });
}
