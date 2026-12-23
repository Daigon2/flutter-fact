import 'dart:convert';
import 'dart:typed_data';

import 'package:fact_app/services/crash_reporting/sentry_crash_reporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// P88: der Adapter auf `sentry_flutter 10.9.0`. Kein Test öffnet ein Netz:
/// der Versand ist durch einen mitschreibenden ersetzt.
void main() {
  const String dsn =
      'https://0123456789abcdef0123456789abcdef@o1.ingest.de.sentry.io/2';

  SentryFlutterOptions configured() {
    final SentryFlutterOptions options = SentryFlutterOptions();
    configureSentry(options, dsn);
    return options;
  }

  group('Einstellungen', () {
    test('keine personenbezogenen Daten', () {
      final SentryFlutterOptions o = configured();
      expect(o.dsn, dsn);
      expect(o.sendDefaultPii, isFalse);
      expect(o.maxRequestBodySize, MaxRequestBodySize.never);
      expect(o.debug, isFalse, reason: 'das SDK schreibt sonst ins Systemlog');
    });

    test('keine Bilder, kein Bildschirmaufbau, keine Aufzeichnung', () {
      final SentryFlutterOptions o = configured();
      expect(o.attachScreenshot, isFalse);
      expect(o.attachViewHierarchy, isFalse);
      expect(o.reportViewHierarchyIdentifiers, isFalse);
      expect(o.replay.sessionSampleRate, isNull);
      expect(o.replay.onErrorSampleRate, isNull);
    });

    test('keine Leistungsmessung, keine Sitzungen, keine Statistik', () {
      final SentryFlutterOptions o = configured();
      expect(o.isTracingEnabled(), isFalse);
      expect(o.enableAutoPerformanceTracing, isFalse);
      expect(o.enableFramesTracking, isFalse);
      expect(o.enableTimeToFullDisplayTracing, isFalse);
      expect(o.enableUserInteractionTracing, isFalse);
      // ignore: experimental_member_use
      expect(o.profiling.sessionSampleRate, 0);
      expect(o.enableAutoSessionTracking, isFalse);
      expect(o.sendClientReports, isFalse);
      expect(o.tracePropagationTargets, isEmpty);
    });

    test('keine Spuren aus Netz, Konsole und Bedienung', () {
      final SentryFlutterOptions o = configured();
      expect(o.recordHttpBreadcrumbs, isFalse);
      expect(o.captureFailedRequests, isFalse);
      expect(o.captureNativeFailedRequests, isFalse);
      expect(o.enablePrintBreadcrumbs, isFalse);
      expect(o.enableUserInteractionBreadcrumbs, isFalse);
      expect(o.enableAutoNativeBreadcrumbs, isFalse);
      expect(o.enableAppLifecycleBreadcrumbs, isFalse);
      expect(o.enableWindowMetricBreadcrumbs, isFalse);
      expect(o.enableBrightnessChangeBreadcrumbs, isFalse);
      expect(o.enableTextScaleChangeBreadcrumbs, isFalse);
      expect(o.enableMemoryPressureBreadcrumbs, isFalse);
      expect(
        o.beforeBreadcrumb!(Breadcrumb(message: 'x'), Hint()),
        isNull,
        reason: 'auch was trotzdem entsteht, wird verworfen',
      );
    });

    test('native Berichte sind aus, sie gingen am Filter vorbei', () {
      final SentryFlutterOptions o = configured();
      expect(o.enableNativeCrashHandling, isFalse);
      expect(o.anrEnabled, isFalse);
      expect(o.enableTombstone, isFalse);
      expect(o.enableWatchdogTerminationTracking, isFalse);
      expect(o.enableAppHangTracking, isFalse);
      expect(o.enableNdkScopeSync, isFalse);
      expect(o.attachThreads, isFalse);
    });
  });

  group('Der ganze Weg bis zum Versand', () {
    test('ein Fehler mit persönlichen Angaben kommt bereinigt an', () async {
      final SentryFlutterOptions options = configured();
      final _RecordingTransport transport = _RecordingTransport(options);
      options.transport = transport;
      final Hub hub = Hub(options);
      // Was ein späterer Aufrufer versehentlich am Dienst vorbei setzte.
      await hub.configureScope((Scope scope) async {
        await scope.setUser(
          SentryUser(id: 'konto-1', email: 'erika@beispiel.de'),
        );
        await scope.setTag('ort', '48.137154, 11.576124');
      });
      await hub.addBreadcrumb(Breadcrumb(message: 'Suche Marienplatz'));

      await hub.captureException(
        StateError('erika@beispiel.de an 48.137154, 11.576124'),
        stackTrace: StackTrace.current,
      );

      // Ohne die Zeitpunkte, deren Sekunden wie ein Breitengrad aussehen können.
      final String sent = transport.sent.single.replaceAll(
        RegExp(r'\d{4}-\d\d-\d\dT[\d:.]+Z'),
        '',
      );
      expect(sent, contains('StateError'));
      expect(sent, contains('[mail]'));
      for (final String secret in <String>[
        'erika',
        'konto-1',
        '48.13',
        '11.57',
        'Marienplatz',
        '"user"',
      ]) {
        expect(sent, isNot(contains(secret)), reason: sent);
      }
    });

    test('Leistungsdaten und Nachrichten an Sentry gehen nie hinaus', () async {
      final SentryFlutterOptions options = configured();
      final Hint hint = Hint();
      expect(await options.beforeSendFeedback!(SentryEvent(), hint), isNull);
      expect(options.beforeSendTransaction, isNotNull);
      expect(options.beforeSendLog, isNotNull);
      expect(options.beforeSendMetric, isNotNull);
    });
  });

  test('der Adapter reicht die Einstellungen an SentryFlutter.init', () async {
    final SentryFlutterOptions options = SentryFlutterOptions();
    final SentryCrashReporter reporter = SentryCrashReporter(
      init: (FlutterOptionsConfiguration configure) async => configure(options),
    );

    await reporter.start(dsn);

    expect(options.dsn, dsn);
    expect(options.enableAutoSessionTracking, isFalse);
  });
}

class _RecordingTransport implements Transport {
  _RecordingTransport(this._options);

  final SentryOptions _options;
  final List<String> sent = <String>[];

  @override
  Future<SentryId?> send(SentryEnvelope envelope) async {
    final BytesBuilder bytes = BytesBuilder();
    await envelope.envelopeStream(_options).forEach(bytes.add);
    sent.add(utf8.decode(bytes.takeBytes()));
    return envelope.header.eventId;
  }
}
