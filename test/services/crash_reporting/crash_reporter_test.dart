import 'dart:async';

import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/startup_failure_app.dart';
import 'package:fact_app/services/crash_reporting/crash_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/recording_diagnostic_sink.dart';

/// P88: der Start der Absturzberichte. Er darf die App nie aufhalten.
void main() {
  const String dsn =
      'https://0123456789abcdef0123456789abcdef@o1.ingest.de.sentry.io/2';

  test('mit gültiger DSN startet der Dienst genau einmal', () {
    final _FakeReporter reporter = _FakeReporter();
    final RecordingDiagnosticSink sink = RecordingDiagnosticSink();

    startCrashReporting(dsn: dsn, reporter: reporter, sink: sink);

    expect(reporter.started, <String>[dsn]);
    expect(sink.events, isEmpty);
  });

  test('ohne DSN geschieht nichts, auch keine Meldung', () {
    final _FakeReporter reporter = _FakeReporter();
    final RecordingDiagnosticSink sink = RecordingDiagnosticSink();

    startCrashReporting(dsn: '', reporter: reporter, sink: sink);

    expect(reporter.started, isEmpty);
    expect(sink.events, isEmpty);
  });

  test('eine abgelehnte DSN startet nichts und meldet nur den Grund', () {
    final _FakeReporter reporter = _FakeReporter();
    final RecordingDiagnosticSink sink = RecordingDiagnosticSink();

    startCrashReporting(
      dsn: dsn.replaceFirst('.de.', '.us.'),
      reporter: reporter,
      sink: sink,
    );

    expect(reporter.started, isEmpty);
    expect(sink.names, <String>['crash_reporting.refused']);
    expect(sink.events.single.attributes, <String, String>{
      'reason': 'notEuRegion',
    });
  });

  test('ein Fehler beim Start bleibt im Dienst und wird gemeldet', () async {
    for (final _FakeReporter reporter in <_FakeReporter>[
      _FakeReporter(onStart: () => throw StateError('sofort')),
      _FakeReporter(onStart: () async => throw StateError('später')),
    ]) {
      final RecordingDiagnosticSink sink = RecordingDiagnosticSink();

      startCrashReporting(dsn: dsn, reporter: reporter, sink: sink);
      await pumpEventQueue();

      expect(sink.names, <String>['crash_reporting.start_failed']);
      expect(sink.events.single.attributes, <String, String>{
        'error': 'StateError',
      });
    }
  });

  testWidgets('bootstrap wartet nicht auf einen hängenden Dienst', (
    WidgetTester tester,
  ) async {
    // Ohne --dart-define endet `bootstrap` auf der Startfehler-Seite. Das
    // genügt hier: sie erscheint, obwohl der Dienst nie fertig wird, und der
    // Dienst lief schon vorher an.
    final _FakeReporter reporter = _FakeReporter(
      onStart: () => Completer<void>().future,
    );

    await bootstrap(crashReporter: reporter, crashReportingDsn: dsn);
    await tester.pump();

    expect(reporter.started, <String>[dsn]);
    expect(find.byType(StartupFailureApp), findsOneWidget);
  });

  testWidgets('bootstrap übersteht einen werfenden Dienst', (
    WidgetTester tester,
  ) async {
    final _FakeReporter reporter = _FakeReporter(
      onStart: () => throw StateError('kaputt'),
    );

    await bootstrap(crashReporter: reporter, crashReportingDsn: dsn);
    await tester.pump();

    expect(find.byType(StartupFailureApp), findsOneWidget);
  });
}

class _FakeReporter implements CrashReporter {
  _FakeReporter({this.onStart});

  final Future<void> Function()? onStart;
  final List<String> started = <String>[];

  @override
  Future<void> start(String dsn) {
    started.add(dsn);
    return onStart?.call() ?? Future<void>.value();
  }
}
