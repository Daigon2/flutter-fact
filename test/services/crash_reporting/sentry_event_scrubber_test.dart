import 'dart:convert';

import 'package:fact_app/services/crash_reporting/sentry_event_scrubber.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// P88: der Bericht wird neu aufgebaut, und nur Bekanntes kommt hinein. Alle
/// persönlichen Angaben hier sind erfunden.
void main() {
  /// Das JSON, wie es im Versand stünde.
  Map<String, dynamic> json(SentryEvent event) =>
      jsonDecode(jsonEncode(scrubSentryEvent(event, Hint())!.toJson()))
          as Map<String, dynamic>;

  test('Nutzer, Anfrage und Rechnername fallen weg', () {
    final Map<String, dynamic> out = json(
      SentryEvent(
        user: SentryUser(id: 'konto-1', ipAddress: '10.0.0.1'),
        request: SentryRequest(url: 'https://x.example/a?name=erika'),
        serverName: 'erikas-telefon',
        transaction: '/fact/123',
        culprit: 'erika',
        logger: 'erika',
        modules: <String, String>{'a': '1'},
      ),
    );

    for (final String key in <String>[
      'user',
      'request',
      'server_name',
      'transaction',
      'culprit',
      'logger',
      'modules',
    ]) {
      expect(out, isNot(contains(key)));
    }
  });

  test('was der Bericht zum Einordnen braucht, bleibt', () {
    final SentryEvent event = SentryEvent(
      release: 'com.factguide.app@1.0.0+1',
      dist: '1',
      environment: 'production',
      level: SentryLevel.fatal,
      platform: 'other',
    );
    final Map<String, dynamic> out = json(event);

    expect(out['event_id'], event.eventId.toString());
    expect(out['timestamp'], isNotNull);
    expect(out['release'], 'com.factguide.app@1.0.0+1');
    expect(out['dist'], '1');
    expect(out['environment'], 'production');
    expect(out['level'], 'fatal');
    expect(out['platform'], 'other');
  });

  test('Meldung, Ausnahme, Spuren, Tags und Extras werden bereinigt', () {
    final Map<String, dynamic> out = json(
      SentryEvent(
        // Die Sekunden sehen aus wie der Breitengrad unten.
        timestamp: DateTime.utc(2026, 12, 23, 4, 42, 48, 130),
        message: SentryMessage(
          'erika@beispiel.de',
          template: '%s',
          params: <String>['erika@beispiel.de'],
        ),
        exceptions: <SentryException>[
          SentryException(
            type: 'StateError',
            value: 'Bad state: erika@beispiel.de',
            module: 'erika',
            mechanism: Mechanism(
              type: 'FlutterError',
              handled: false,
              description: 'erika',
              data: <String, dynamic>{'x': 'erika'},
            ),
          ),
        ],
        breadcrumbs: <Breadcrumb>[
          Breadcrumb(
            message: 'Suche erika@beispiel.de',
            category: 'app',
            data: <String, dynamic>{'url': 'https://x.example/?q=erika'},
          ),
        ],
        tags: <String, String>{'wer': 'erika@beispiel.de', 'bau': 'store'},
        // ignore: deprecated_member_use
        extra: <String, dynamic>{
          'text': 'erika@beispiel.de',
          'zahl': 48.137154,
          'lat': 48.1,
          'anzahl': 3,
          'tief': <String, dynamic>{
            'liste': <Object>['erika@beispiel.de', true],
          },
        },
        fingerprint: <String>['erika@beispiel.de'],
      ),
    );
    final String text = jsonEncode(
      out,
    ).replaceAll(RegExp(r'\d{4}-\d\d-\d\dT[\d:.]+Z'), '');

    expect(text, isNot(contains('erika')));
    expect(text, isNot(contains('48.1')));
    final Map<String, dynamic> exception =
        ((out['exception'] as Map<String, dynamic>)['values'] as List<dynamic>)
                .single
            as Map<String, dynamic>;
    expect(exception['type'], 'StateError');
    expect(exception['value'], 'Bad state: [mail]');
    expect(exception['mechanism'], <String, dynamic>{
      'type': 'FlutterError',
      'handled': false,
    });
    expect((out['tags'] as Map<String, dynamic>)['bau'], 'store');
    expect((out['extra'] as Map<String, dynamic>)['anzahl'], 3);
  });

  test('Stapelspur: Datei und Zeile bleiben, Pfade und Inhalte nicht', () {
    final Map<String, dynamic> out = json(
      SentryEvent(
        exceptions: <SentryException>[
          SentryException(
            type: 'StateError',
            value: 'x',
            stackTrace: SentryStackTrace(
              frames: <SentryStackFrame>[
                SentryStackFrame(
                  absPath: 'file:///C:/Users/Erika/app/lib/main.dart',
                  fileName: 'main.dart',
                  function: 'main',
                  lineNo: 7,
                  colNo: 3,
                  inApp: true,
                  instructionAddr: '0x10',
                  contextLine: 'final name = Erika;',
                  vars: <String, dynamic>{'name': 'Erika'},
                ),
              ],
              registers: <String, String>{'x0': 'Erika'},
            ),
          ),
        ],
      ),
    );

    expect(jsonEncode(out), isNot(contains('Erika')));
    final String text = jsonEncode(out);
    expect(text, contains('main.dart'));
    expect(text, contains('"lineno":7'));
    expect(text, contains('0x10'));
  });

  test('Bibliotheken nennen nur ihren Dateinamen', () {
    // Der Ordner einer App trägt unter Android und iOS eine Zufallsfolge je
    // Installation, also ein Merkmal des Geräts.
    final Map<String, dynamic> out = json(
      SentryEvent(
        debugMeta: DebugMeta(
          images: <DebugImage>[
            DebugImage(
              type: 'elf',
              debugId: 'abc',
              codeId: 'def',
              imageAddr: '0x1',
              imageSize: 5,
              codeFile: '/data/app/~~Zufall1==/com.factguide.app/libapp.so',
              debugFile: '/data/app/~~Zufall1==/libapp.so',
              name: '/data/app/~~Zufall1==/libapp.so',
            ),
          ],
        ),
      ),
    );

    final String text = jsonEncode(out);
    expect(text, isNot(contains('Zufall1')));
    expect(text, contains('"code_file":"libapp.so"'));
    expect(text, contains('"debug_id":"abc"'));
  });

  test('vom Gerät bleiben nur Modell, System und Fassung', () {
    final Contexts contexts = Contexts(
      device: SentryDevice(
        name: 'Erikas Telefon',
        manufacturer: 'Beispiel',
        model: 'B1',
        family: 'B',
        arch: 'arm64',
        simulator: false,
        batteryLevel: 17,
        bootTime: DateTime.utc(2026),
        freeStorage: 12345,
        deviceUniqueIdentifier: 'installation-1',
        unknown: <String, dynamic>{'id': 'installation-1', 'locale': 'de_DE'},
      ),
      operatingSystem: SentryOperatingSystem(
        name: 'Android',
        version: '15',
        build: 'BP1A',
        kernelVersion: 'kern-1',
        rooted: true,
      ),
      runtimes: <SentryRuntime>[
        SentryRuntime(name: 'Dart', version: '3.12.1', rawDescription: 'roh'),
      ],
      app: SentryApp(
        name: 'FACT',
        version: '1.0.0',
        build: '1',
        identifier: 'com.factguide.app',
        startTime: DateTime.utc(2026),
        deviceAppHash: 'installation-1',
        viewNames: <String>['ErikaView'],
        textScale: 2,
      ),
      culture: SentryCulture(locale: 'de_DE', timezone: 'Europe/Berlin'),
    );
    contexts['flutter_error_details'] = <String, String>{
      'information': 'Text("Erika")',
    };
    contexts['accessibility'] = <String, bool>{'bold_text': true};

    final Map<String, dynamic> out =
        json(SentryEvent(contexts: contexts))['contexts']
            as Map<String, dynamic>;

    expect(out.keys.toSet(), <String>{'device', 'os', 'runtime', 'app'});
    expect(out['device'], <String, dynamic>{
      'manufacturer': 'Beispiel',
      'model': 'B1',
      'family': 'B',
      'arch': 'arm64',
      'simulator': false,
    });
    expect(out['os'], <String, dynamic>{'name': 'Android', 'version': '15'});
    expect(out['app'], <String, dynamic>{
      'app_name': 'FACT',
      'app_version': '1.0.0',
      'app_identifier': 'com.factguide.app',
      'app_build': '1',
    });
  });

  test('Anhänge fallen weg', () {
    final Hint hint = Hint();
    hint.attachments.add(SentryAttachment.fromIntList(<int>[1], 'a.txt'));
    hint.screenshot = SentryAttachment.fromIntList(<int>[1], 'b.png');
    hint.viewHierarchy = SentryAttachment.fromIntList(<int>[1], 'c.json');

    scrubSentryEvent(SentryEvent(), hint);

    expect(hint.attachments, isEmpty);
    expect(hint.screenshot, isNull);
    expect(hint.viewHierarchy, isNull);
  });

  test('etwas anderes als ein Fehlerbericht geht gar nicht hinaus', () {
    expect(scrubSentryEvent(SentryEvent(type: 'feedback'), Hint()), isNull);
  });
}
