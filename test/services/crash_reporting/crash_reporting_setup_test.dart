import 'package:fact_app/services/crash_reporting/crash_reporting_setup.dart';
import 'package:flutter_test/flutter_test.dart';

/// P88: wann überhaupt berichtet wird. Alle Adressen hier sind erfunden.
void main() {
  const String key = '0123456789abcdef0123456789abcdef';

  CrashReportingOffReason? offReason(String dsn) =>
      switch (crashReportingSetupFor(dsn)) {
        CrashReportingOn() => null,
        CrashReportingOff(:final CrashReportingOffReason reason) => reason,
      };

  test('eine DSN der EU-Region schaltet ein', () {
    final CrashReportingSetup setup = crashReportingSetupFor(
      ' https://$key@o123.ingest.de.sentry.io/456 ',
    );

    expect(setup, isA<CrashReportingOn>());
    expect(
      (setup as CrashReportingOn).dsn,
      'https://$key@o123.ingest.de.sentry.io/456',
    );
  });

  test('ohne DSN bleibt es aus', () {
    expect(offReason(''), CrashReportingOffReason.notConfigured);
    expect(offReason('   '), CrashReportingOffReason.notConfigured);
  });

  test('ohne --dart-define ist die DSN des Baus leer', () {
    expect(crashReportingDsnFromEnvironment, isEmpty);
  });

  test('jeder andere Host als die EU-Region wird abgelehnt', () {
    for (final String host in <String>[
      'o123.ingest.sentry.io',
      'o123.ingest.us.sentry.io',
      'sentry.io',
      'de.sentry.io',
      'sentry.example.com',
      // Der erlaubte Name nur als Teil eines fremden.
      'o123.ingest.de.sentry.io.example.com',
      'evilingest.de.sentry.io',
    ]) {
      expect(
        offReason('https://$key@$host/456'),
        CrashReportingOffReason.notEuRegion,
        reason: host,
      );
    }
  });

  test('kaputte Angaben werden abgelehnt und werfen nicht', () {
    for (final String dsn in <String>[
      'kein-link',
      '://',
      'https://[kaputt',
      // ohne Schlüssel
      'https://o123.ingest.de.sentry.io/456',
      // ohne Projekt, mit falschem Projekt
      'https://$key@o123.ingest.de.sentry.io',
      'https://$key@o123.ingest.de.sentry.io/',
      'https://$key@o123.ingest.de.sentry.io/projekt',
      'https://$key@o123.ingest.de.sentry.io/a/456',
      // unverschlüsselt
      'http://$key@o123.ingest.de.sentry.io/456',
      // fremder Port, Abfrage
      'https://$key@o123.ingest.de.sentry.io:8443/456',
      'https://$key@o123.ingest.de.sentry.io/456?x=1',
      // alte Form mit geheimem Schlüssel gehört in keine App
      'https://$key:geheim@o123.ingest.de.sentry.io/456',
      // der Platzhalter aus der Dokumentation
      'https://<SCHLUESSEL>@o<ORG>.ingest.de.sentry.io/<PROJEKT>',
    ]) {
      expect(offReason(dsn), CrashReportingOffReason.malformed, reason: dsn);
    }
  });
}
