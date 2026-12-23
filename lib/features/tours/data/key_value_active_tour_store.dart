import 'dart:async';
import 'dart:convert';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/tours/domain/active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';

/// [ActiveTourStore] auf dem Gerätespeicher, ein Schlüssel je Konto.
///
/// Der Eintrag enthält den Startpunkt, also vielleicht die eigene Haustür.
/// Deshalb löscht ihn das Abmelden (E-434, `accountScopedKeys`), und keine
/// Meldung nennt Ort oder Nummern.
final class KeyValueActiveTourStore implements ActiveTourStore {
  /// [account] ist das Konto, `null` der Gast. [sink] erfährt von einer
  /// verworfenen Nutzlast.
  KeyValueActiveTourStore(
    this._store, {
    this._sink = const SilentDiagnosticSink(),
    this._account,
  });

  /// Der Schlüssel des Gastes.
  static const String storageKey = 'fact_active_tour';

  /// Der Schlüssel für [account].
  static String storageKeyFor(String? account) =>
      account == null ? storageKey : '$storageKey.$account';

  /// So heißt die Meldung über eine verworfene Nutzlast.
  static const String discardedEventName = 'tours.tour_payload_discarded';

  final KeyValueStore _store;
  final DiagnosticSink _sink;
  final String? _account;

  /// Der letzte Auftrag. Jeder neue wartet auf ihn, auch wenn er scheitert.
  Future<void> _last = Future<void>.value();

  String get _key => storageKeyFor(_account);

  @override
  SavedTour? read() {
    final String? raw = _store.readString(_key);
    if (raw == null) {
      return null;
    }
    final SavedTour? tour = SavedTour.tryFromPayload(_tryDecode(raw));
    if (tour == null) {
      _sink.report(DiagnosticEvent(discardedEventName));
      unawaited(clear());
    }
    return tour;
  }

  @override
  Future<void> write(SavedTour tour) {
    final String raw = jsonEncode(tour.toPayload());
    return _enqueue(() => _store.writeString(_key, raw));
  }

  @override
  Future<void> clear() => _enqueue(() => _store.remove(_key));

  Future<void> _enqueue(Future<void> Function() task) {
    final Future<void> done = _last.then((_) => task());
    _last = done.then((_) {}, onError: (_) {});
    return done;
  }

  static Object? _tryDecode(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
}
