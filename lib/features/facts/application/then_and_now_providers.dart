import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/repositories/then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Woher die Damals-Bilder kommen. Bis D47 aus keiner Quelle, eine Umsetzung
/// setzt später `lib/app/bootstrap.dart` ein.
final Provider<ThenAndNowRepository> thenAndNowRepositoryProvider =
    Provider<ThenAndNowRepository>((Ref ref) => noThenAndNow);

/// Das Damals-Bild zu einem Fakt, gefragt beim Öffnen der Fakt-Seite.
///
/// Scheitert die Frage, fehlt der Knopf, bis sie nachgeholt ist.
final thenAndNowProvider = FutureProvider.autoDispose
    .family<ThenAndNow?, FactId>(
      (Ref ref, FactId id) => loadWithRecovery(
        ref,
        () => ref.watch(thenAndNowRepositoryProvider).of(id),
      ),
      retry: leaveToLoadRecovery,
    );
