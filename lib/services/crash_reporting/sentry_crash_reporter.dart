/// [CrashReporter] auf `sentry_flutter`, P88.
///
/// Jede Einstellung ist im Quelltext von `sentry_flutter 10.9.0`,
/// `sentry 10.9.0` und `sentry-android-core 8.69.0` nachgelesen; die Tabelle
/// steht in `docs/rebuild/p88-absturzberichte.md`. Wer das Paket hebt, prüft
/// sie erneut.
///
/// ## Warum native Abstürze nicht dabei sind
///
/// Das Java- und das Swift-SDK senden ihre Berichte selbst, an `beforeSend`
/// und damit am Filter vorbei, und hängen an jeden eine Kennung der
/// Installation als Nutzer (`Installation.id`). Deshalb ist alles aus, was
/// nativ einen Bericht erzeugt, und das native SDK verschickt nur, was der
/// Filter durchgelassen hat. Abstürze im nativen Code zeigen die Play Console
/// und App Store Connect ohne eigenes SDK. Unter Android braucht es dafür
/// zusätzlich `io.sentry.ndk.enable=false` in `AndroidManifest.xml`, weil
/// `enableNativeCrashHandling` den NDK-Teil nicht abschaltet.
library;

import 'package:fact_app/services/crash_reporting/crash_reporter.dart';
import 'package:fact_app/services/crash_reporting/sentry_event_scrubber.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Der Start des SDK, wie `SentryFlutter.init` ihn anbietet.
typedef SentryInit =
    Future<void> Function(FlutterOptionsConfiguration configure);

/// [CrashReporter] über `SentryFlutter`.
final class SentryCrashReporter implements CrashReporter {
  /// Erzeugt den Adapter.
  ///
  /// `init` ist überschreibbar, damit ein Test ohne Plattformkanal auskommt.
  const SentryCrashReporter({this._init = _sentryFlutter});

  final SentryInit _init;

  static Future<void> _sentryFlutter(FlutterOptionsConfiguration configure) =>
      SentryFlutter.init(configure);

  @override
  Future<void> start(String dsn) =>
      _init((SentryFlutterOptions options) => configureSentry(options, dsn));
}

/// Stellt [options] so ein, dass nur bereinigte Fehlerberichte hinausgehen.
///
/// Auch Werte, die heute dem Standard entsprechen, stehen ausdrücklich da:
/// ändert eine neue Fassung den Standard, ändert sich hier nichts.
void configureSentry(SentryFlutterOptions options, String dsn) {
  options
    ..dsn = dsn
    // Sonst schreibt das SDK im Debug-Bau jede Ausnahme ins Systemlog.
    ..debug = false
    // Personenbezug.
    ..sendDefaultPii = false
    ..maxRequestBodySize = MaxRequestBodySize.never
    // Nur Fehlerberichte, und nur durch den Filter.
    ..beforeSend = scrubSentryEvent
    ..beforeSendTransaction = ((_, _) => null)
    ..beforeSendFeedback = ((_, _) => null)
    ..beforeSendLog = ((_, _) => null)
    ..beforeSendMetric = ((_, _) => null)
    ..beforeBreadcrumb = ((_, _) => null)
    // Spuren aus Netz, Konsole, System und Bedienung.
    ..recordHttpBreadcrumbs = false
    ..captureFailedRequests = false
    ..captureNativeFailedRequests = false
    ..enablePrintBreadcrumbs = false
    ..enableUserInteractionBreadcrumbs = false
    ..enableAutoNativeBreadcrumbs = false
    ..enableAppLifecycleBreadcrumbs = false
    ..enableWindowMetricBreadcrumbs = false
    ..enableBrightnessChangeBreadcrumbs = false
    ..enableTextScaleChangeBreadcrumbs = false
    ..enableMemoryPressureBreadcrumbs = false
    // Bilder und Bildschirmaufbau.
    ..attachScreenshot = false
    ..attachViewHierarchy = false
    ..reportViewHierarchyIdentifiers = false
    // Leistungsmessung.
    ..tracesSampleRate = null
    ..tracesSampler = null
    ..enableAutoPerformanceTracing = false
    ..enableFramesTracking = false
    ..enableTimeToFullDisplayTracing = false
    ..enableUserInteractionTracing = false
    ..enableNativeTraceSync = false
    // Sitzungen und Statistik.
    ..enableAutoSessionTracking = false
    ..sendClientReports = false
    // Native Berichte, siehe oben.
    ..enableNativeCrashHandling = false
    ..anrEnabled = false
    ..enableTombstone = false
    ..enableWatchdogTerminationTracking = false
    ..enableAppHangTracking = false
    ..enableNdkScopeSync = false
    ..attachThreads = false;
  options.replay
    ..sessionSampleRate = null
    ..onErrorSampleRate = null;
  // ignore: experimental_member_use
  options.profiling.sessionSampleRate = 0;
  options.tracePropagationTargets.clear();
}
