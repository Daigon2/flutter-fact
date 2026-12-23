import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/repositories/then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Woher die Damals-Bilder kommen. Ohne den Schalter `then-and-now` aus keiner
/// Quelle, sonst setzt `lib/app/bootstrap.dart` den Server ein (P128).
final Provider<ThenAndNowRepository> thenAndNowRepositoryProvider =
    Provider<ThenAndNowRepository>((Ref ref) => noThenAndNow);

/// Das Damals-Bild zu einem Fakt, gefragt beim Öffnen der Fakt-Seite.
///
/// Ohne Wiederholung: scheitert die Frage, fehlt der Knopf, und beim nächsten
/// Öffnen wird neu gefragt.
final thenAndNowProvider = FutureProvider.autoDispose
    .family<ThenAndNow?, FactId>(
      (Ref ref, FactId id) => ref.watch(thenAndNowRepositoryProvider).of(id),
      retry: (_, _) => null,
    );
