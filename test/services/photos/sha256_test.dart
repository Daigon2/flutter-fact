import 'dart:convert';
import 'dart:typed_data';

import 'package:fact_app/services/photos/sha256.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Beispiele aus FIPS 180-4 und NIST CAVP.
void main() {
  for (final (String text, String sum) in const <(String, String)>[
    ('', 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'),
    ('abc', 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'),
    (
      'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
      '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    ),
  ]) {
    test('"$text"', () => expect(sha256Hex(ascii.encode(text)), sum));
  }

  test('eine Million a', () {
    final Uint8List bytes = Uint8List(1000000)..fillRange(0, 1000000, 0x61);
    expect(
      sha256Hex(bytes),
      'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
    );
  });
}
