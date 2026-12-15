import 'dart:math';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final RegExp v4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('liefert eine UUID der Version 4 in Kleinbuchstaben', () {
    for (var i = 0; i < 200; i++) {
      expect(newOperationId(), matches(v4));
    }
  });

  test('derselbe Zufall ergibt dieselbe Kennung, ein anderer eine andere', () {
    expect(newOperationId(Random(7)), newOperationId(Random(7)));
    expect(newOperationId(Random(7)), isNot(newOperationId(Random(8))));
  });

  test('Version und Variante stehen auch bei lauter Einsen richtig', () {
    // Ein Zufall, der nur 255 liefert, prüft die Maskierung: ohne sie stünde
    // an Stelle 15 ein f und an Stelle 20 ebenfalls.
    expect(newOperationId(_AllOnes()), 'ffffffff-ffff-4fff-bfff-ffffffffffff');
  });

  test('1000 Aufrufe ohne Wiederholung', () {
    final ids = <String>{for (var i = 0; i < 1000; i++) newOperationId()};
    expect(ids, hasLength(1000));
  });
}

class _AllOnes implements Random {
  @override
  int nextInt(int max) => max - 1;

  @override
  bool nextBool() => true;

  @override
  double nextDouble() => 0.999;
}
