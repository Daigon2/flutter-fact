/// Baut einen Sentry-Bericht neu auf, bevor er das Gerät verlässt (P88).
///
/// ## Warum neu bauen und nicht löschen
///
/// Eine Liste dessen, was wegmuss, ist nach der nächsten Fassung des SDK
/// unvollständig. Hier steht deshalb eine Liste dessen, was **hinein** darf:
/// ein neues Feld kommt erst mit, wenn es jemand hier einträgt. Nutzer,
/// Anfrage, Rechnername, Route und Anhänge fehlen, weil niemand sie einträgt.
///
/// Alle freien Texte gehen durch `scrubCrashText`.
library;

import 'package:fact_app/services/crash_reporting/crash_text_scrubber.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Der bereinigte Bericht, oder `null`, wenn [event] kein Fehlerbericht ist.
///
/// Leert auch die Anhänge in [hint], die sonst neben dem Bericht hinausgingen.
/// Wirft das hier je, verwirft das SDK den Bericht (`_runBeforeSend` in
/// `sentry 10.9.0`), es geht also nie ein ungefilterter hinaus.
SentryEvent? scrubSentryEvent(SentryEvent event, Hint hint) {
  hint.attachments.clear();
  hint.screenshot = null;
  hint.viewHierarchy = null;
  if (event.type != null) {
    return null;
  }
  return SentryEvent(
    eventId: event.eventId,
    timestamp: event.timestamp,
    platform: event.platform,
    release: event.release,
    dist: event.dist,
    environment: event.environment,
    level: event.level,
    sdk: event.sdk,
    message: switch (event.message) {
      final SentryMessage message => SentryMessage(
        scrubCrashText(message.formatted),
      ),
      null => null,
    },
    exceptions: event.exceptions?.map(_exception).toList(),
    threads: event.threads?.map(_thread).toList(),
    breadcrumbs: event.breadcrumbs?.map(_breadcrumb).toList(),
    tags: event.tags?.map(
      (String key, String value) =>
          MapEntry<String, String>(key, scrubCrashText(value)),
    ),
    // ignore: deprecated_member_use
    extra: switch (event.extra) {
      final Map<String, dynamic> extra => _map(extra),
      null => null,
    },
    fingerprint: event.fingerprint?.map(scrubCrashText).toList(),
    debugMeta: _debugMeta(event.debugMeta),
    contexts: _contexts(event.contexts),
  );
}

SentryException _exception(SentryException e) => SentryException(
  type: e.type,
  value: switch (e.value) {
    final String value => scrubCrashText(value),
    null => null,
  },
  stackTrace: _stackTrace(e.stackTrace),
  threadId: e.threadId,
  mechanism: switch (e.mechanism) {
    // Ohne `description`, `data` und `meta`: dort legen Plugins freie Angaben
    // ab.
    final Mechanism m => Mechanism(
      type: m.type,
      handled: m.handled,
      synthetic: m.synthetic,
      isExceptionGroup: m.isExceptionGroup,
      source: m.source,
      exceptionId: m.exceptionId,
      parentId: m.parentId,
    ),
    null => null,
  },
);

SentryThread _thread(SentryThread t) => SentryThread(
  id: t.id,
  crashed: t.crashed,
  current: t.current,
  stacktrace: _stackTrace(t.stacktrace),
);

Breadcrumb _breadcrumb(Breadcrumb b) => Breadcrumb(
  message: switch (b.message) {
    final String message => scrubCrashText(message),
    null => null,
  },
  category: b.category,
  type: b.type,
  level: b.level,
  timestamp: b.timestamp,
);

/// Ohne Register, Variablen und Quellzeilen. Adressen bleiben, sie braucht
/// Sentry, um einen verschlankten Bau aufzulösen.
SentryStackTrace? _stackTrace(SentryStackTrace? trace) {
  if (trace == null) {
    return null;
  }
  String? path(String? value) => value == null ? null : scrubCrashText(value);
  return SentryStackTrace(
    lang: trace.lang,
    snapshot: trace.snapshot,
    frames: <SentryStackFrame>[
      for (final SentryStackFrame f in trace.frames)
        SentryStackFrame(
          absPath: path(f.absPath),
          fileName: path(f.fileName),
          function: f.function,
          module: f.module,
          package: _baseName(f.package),
          lineNo: f.lineNo,
          colNo: f.colNo,
          inApp: f.inApp,
          native: f.native,
          platform: f.platform,
          imageAddr: f.imageAddr,
          symbolAddr: f.symbolAddr,
          instructionAddr: f.instructionAddr,
          stackStart: f.stackStart,
        ),
    ],
  );
}

/// Nur Dateinamen: der Installationsordner trägt unter Android und iOS eine
/// Zufallsfolge je Installation und wäre damit ein Merkmal des Geräts.
DebugMeta? _debugMeta(DebugMeta? meta) {
  if (meta == null) {
    return null;
  }
  return DebugMeta(
    images: <DebugImage>[
      for (final DebugImage i in meta.images)
        DebugImage(
          type: i.type,
          name: _baseName(i.name),
          uuid: i.uuid,
          debugId: i.debugId,
          codeId: i.codeId,
          imageAddr: i.imageAddr,
          imageVmAddr: i.imageVmAddr,
          imageSize: i.imageSize,
          codeFile: _baseName(i.codeFile),
          debugFile: _baseName(i.debugFile),
          arch: i.arch,
          cpuType: i.cpuType,
          cpuSubtype: i.cpuSubtype,
        ),
    ],
  );
}

String? _baseName(String? path) => path?.split(RegExp(r'[\\/]')).last;

/// Gerätemodell, System, Laufzeit und App-Fassung. Alles andere, was das SDK
/// sammelt, bleibt weg: Installationskennung, Gerätename, Sprache, Zeitzone,
/// Akku, Speicher, Startzeit, Bedienungshilfen, Widget-Texte.
Contexts _contexts(Contexts c) => Contexts(
  device: switch (c.device) {
    final SentryDevice d => SentryDevice(
      manufacturer: d.manufacturer,
      brand: d.brand,
      model: d.model,
      family: d.family,
      arch: d.arch,
      simulator: d.simulator,
    ),
    null => null,
  },
  operatingSystem: switch (c.operatingSystem) {
    final SentryOperatingSystem os => SentryOperatingSystem(
      name: os.name,
      version: os.version,
    ),
    null => null,
  },
  runtimes: <SentryRuntime>[
    for (final SentryRuntime r in c.runtimes)
      SentryRuntime(name: r.name, version: r.version),
  ],
  app: switch (c.app) {
    final SentryApp a => SentryApp(
      name: a.name,
      version: a.version,
      identifier: a.identifier,
      build: a.build,
    ),
    null => null,
  },
);

Map<String, dynamic> _map(Map<dynamic, dynamic> map) => <String, dynamic>{
  for (final MapEntry<dynamic, dynamic> e in map.entries)
    '${e.key}': _value('${e.key}', e.value),
};

/// Zahlen mit Nachkommastellen fallen ganz weg: eine Koordinate liegt hier als
/// Zahl vor und nicht als Text, und `48.1` allein erkennt kein Muster.
Object? _value(String key, Object? value) => switch (value) {
  null || bool() || int() => value,
  num() => '[number]',
  Map<dynamic, dynamic>() => _map(value),
  Iterable<dynamic>() => <Object?>[
    for (final Object? v in value) _value(key, v),
  ],
  _ => scrubCrashText('$value'),
};
