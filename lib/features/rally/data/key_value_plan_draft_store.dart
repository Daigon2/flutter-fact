import 'dart:convert';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/rally/data/plan_draft_json.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/plan_draft_store.dart';

/// [PlanDraftStore] auf dem Gerätespeicher, ein Schlüssel je Konto.
///
/// Das Abmelden löscht ihn mit (`accountScopedKeys`).
final class KeyValuePlanDraftStore implements PlanDraftStore {
  /// [account] ist die Kennung der Sitzung, `null` ohne eine. [sink] erfährt
  /// von unlesbaren Einträgen, ohne deren Inhalt.
  KeyValuePlanDraftStore(
    this._store, {
    this._account,
    this._sink = const SilentDiagnosticSink(),
  });

  /// Der Schlüssel ohne Konto.
  static const String storageKey = 'fact_rally_drafts';

  /// Der Schlüssel für [account].
  static String storageKeyFor(String? account) =>
      account == null ? storageKey : '$storageKey.$account';

  /// So heißt die Meldung über Einträge, die niemand mehr lesen kann.
  static const String discardedEvent = 'rally.plan_draft_discarded';

  final KeyValueStore _store;
  final DiagnosticSink _sink;
  final String? _account;

  /// Der letzte Auftrag. Jeder neue wartet auf ihn, auch wenn er scheitert.
  Future<void> _last = Future<void>.value();

  String get _key => storageKeyFor(_account);

  @override
  List<PlanDraft> read() {
    final String? raw = _store.readString(_key);
    if (raw == null) {
      return const <PlanDraft>[];
    }
    final Object? entries = _orNull<Object>(() => jsonDecode(raw) as Object);
    if (entries is! List<Object?>) {
      _sink.report(DiagnosticEvent(discardedEvent));
      return const <PlanDraft>[];
    }
    final List<PlanDraft> drafts = <PlanDraft>[
      for (final Object? entry in entries)
        ?_orNull(() => planDraftFromJson(entry! as Map<String, Object?>)),
    ];
    if (drafts.length < entries.length) {
      _sink.report(DiagnosticEvent(discardedEvent));
    }
    return drafts;
  }

  @override
  Future<void> write(List<PlanDraft> drafts) {
    final String? raw = drafts.isEmpty
        ? null
        : jsonEncode(<Object?>[
            for (final PlanDraft d in drafts) planDraftToJson(d),
          ]);
    final Future<void> done = _last.then(
      (_) => raw == null ? _store.remove(_key) : _store.writeString(_key, raw),
    );
    _last = done.then((_) {}, onError: (_) {});
    return done;
  }

  /// Was von einer anderen Fassung der App kommt, kann überall abweichen. Dann
  /// fällt der Eintrag weg und nicht der Planer aus.
  static T? _orNull<T>(T Function() read) {
    try {
      return read();
    } on Object {
      return null;
    }
  }
}
