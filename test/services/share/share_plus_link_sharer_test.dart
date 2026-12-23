import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_links.dart';
import 'package:fact_app/services/share/share_plus_link_sharer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

/// Der Adapter auf `share_plus` (P94), ohne Plattformkanal: Teilen und
/// Zwischenablage sind eingesetzt.
void main() {
  final ShareMessage message = ShareMessage(
    text: 'FACT · Die Glyptothek',
    link: factShareUri(1),
    origin: const Rect.fromLTWH(300, 50, 44, 44),
  );

  test('öffnet das Teilen-Menü mit Text und Link als Text', () async {
    final List<ShareParams> calls = <ShareParams>[];
    final List<String> copied = <String>[];
    final sharer = SharePlusLinkSharer(
      share: (ShareParams params) async => calls.add(params),
      copy: (String text) async => copied.add(text),
    );

    expect(await sharer.share(message), ShareOutcome.opened);
    expect(calls, hasLength(1));
    final ShareParams params = calls.single;
    // Als Text und nicht als `uri`: `share_plus` lässt nicht beides zu, und
    // nur der Text kommt in jeder Ziel-App mit dem Satz davor an.
    expect(params.text, message.body);
    expect(params.uri, isNull);
    expect(params.subject, message.text);
    expect(params.sharePositionOrigin, message.origin);
    expect(params.files, isNull);
    expect(copied, isEmpty);
  });

  test(
    'scheitert die Plattform, kommt der Text in die Zwischenablage',
    () async {
      final List<String> copied = <String>[];
      final sharer = SharePlusLinkSharer(
        share: (_) async => throw PlatformException(code: 'NO_ACTIVITY'),
        copy: (String text) async => copied.add(text),
      );

      expect(await sharer.share(message), ShareOutcome.copied);
      expect(copied, <String>[message.body]);
    },
  );

  test('ohne Link geht der Satz allein hinaus, ohne leere Zeile', () async {
    final List<ShareParams> calls = <ShareParams>[];
    final sharer = SharePlusLinkSharer(
      share: (ShareParams params) async => calls.add(params),
    );
    await sharer.share(const ShareMessage(text: 'Code K7MQ2', link: null));
    expect(calls.single.text, 'Code K7MQ2');
  });

  final ShareMessage withImage = ShareMessage(
    text: message.text,
    link: message.link,
    image: ShareImage(
      png: Uint8List.fromList(<int>[1, 2, 3]),
      name: 'fact-daily.png',
    ),
  );

  test('ein Bild geht als Datei mit, der Text bleibt (P131f)', () async {
    final List<ShareParams> calls = <ShareParams>[];
    final sharer = SharePlusLinkSharer(
      share: (ShareParams params) async => calls.add(params),
      copy: (String text) async => fail('nichts zu kopieren'),
    );

    expect(await sharer.share(withImage), ShareOutcome.opened);
    final ShareParams params = calls.single;
    expect(params.text, message.body);
    expect(params.fileNameOverrides, <String>['fact-daily.png']);
    expect(params.files!.single.mimeType, 'image/png');
    expect(await params.files!.single.readAsBytes(), <int>[1, 2, 3]);
  });

  test('geht es mit Bild nicht, dann ohne (P131f)', () async {
    final List<ShareParams> calls = <ShareParams>[];
    final sharer = SharePlusLinkSharer(
      share: (ShareParams params) async {
        calls.add(params);
        if (params.files != null) {
          throw PlatformException(code: 'kein Platz');
        }
      },
      copy: (String text) async => fail('nichts zu kopieren'),
    );

    expect(await sharer.share(withImage), ShareOutcome.opened);
    expect(calls, hasLength(2));
    expect(calls.last.files, isNull);
    expect(calls.last.text, message.body);
  });

  test('ohne Plattformkanal ebenso', () async {
    final List<String> copied = <String>[];
    final sharer = SharePlusLinkSharer(
      share: (_) async => throw MissingPluginException(),
      copy: (String text) async => copied.add(text),
    );

    expect(await sharer.share(message), ShareOutcome.copied);
    expect(copied, <String>[message.body]);
  });

  test('geht auch die Zwischenablage nicht, meldet er failed', () async {
    final sharer = SharePlusLinkSharer(
      share: (_) async => throw MissingPluginException(),
      copy: (_) async => throw MissingPluginException(),
    );

    expect(await sharer.share(message), ShareOutcome.failed);
  });
}
