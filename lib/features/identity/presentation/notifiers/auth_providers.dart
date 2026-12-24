import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/last_username_store.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod-Komposition der Sitzung (ADR-005: Riverpod ist der einzige
/// DI-Mechanismus). Handgeschriebene Provider, weil `riverpod_generator` mit
/// diesem Abhängigkeitsstand nicht neben `go_router_builder` auflösbar ist
/// (ADR-003).
///
/// ## Warum das hier liegt und nicht neben der Implementierung
///
/// `tool/check_architecture.dart` verbietet `presentation` jeden Import aus
/// `data`, auch aus dem eigenen Feature. Der Zugang muss also über einen
/// Provider laufen, der auf dem **Domänenvertrag** typisiert ist und die
/// Supabase-Implementierung nicht kennt. Genau das steht hier;
/// `docs/architecture/project-structure.md` deckt es ab: "Feature UI providers
/// live in `presentation`".
///
/// Die Supabase-Implementierung wird nie importiert, sondern in
/// `lib/app/bootstrap.dart` per Override eingesetzt.

/// Der Zugang zur Anmeldung.
///
/// Der Standard ist [unavailableAuthRepository]: **niemand angemeldet, jeder
/// Anmeldeversuch scheitert.** Dass er untätig statt werfend ist, ist dort
/// begründet.
///
/// Kleingeschrieben referenziert, und das ist keine Kosmetik: Regel 7 wird
/// textuell geprüft und meldet in `presentation` jeden Konstruktoraufruf einer
/// Klasse, deren Name auf `Repository`, `DataSource` oder `Client` endet. Ein
/// `const UnavailableAuthRepository()` an dieser Stelle wäre ein Verstoß, mit
/// einer Probe nachgewiesen.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => unavailableAuthRepository,
);

/// Der Benutzername eines Kontos, für den Pass im Profil (P60).
///
/// Das Konto ist der Schlüssel, wie bei `progressProvider`: mit `ref.watch`
/// auf die Sitzung behielte Riverpod beim Neuladen den vorigen Wert, und B
/// sähe den Namen von A (E-100). `autoDispose`, damit ein nachgetragener Name
/// beim nächsten Öffnen erscheint.
final ownUsernameProvider = FutureProvider.autoDispose.family<String?, String>((
  ref,
  String userId,
) async {
  final String? name = await loadWithRecovery(
    ref,
    () => ref.watch(authRepositoryProvider).ownUsername(userId),
  );
  // P117, E-330. Nicht mehr nach dem Abmelden: das Löschen am Gerät lief dann
  // schon.
  if (ref.mounted && ref.read(authSessionProvider).userId == userId) {
    reportDetached(
      ref.read(lastUsernameStoreProvider).write(userId, name),
      origin: 'identity.last_username',
    );
  }
  return name;
}, retry: leaveToLoadRecovery);

/// Der zuletzt bekannte Name je Konto. Die Komposition setzt den
/// Gerätespeicher ein.
final lastUsernameStoreProvider = Provider<LastUsernameStore>(
  (ref) => InMemoryLastUsernameStore(),
);

/// Wer gerade angemeldet ist.
///
/// Liest die Weiche in `lib/app/routing/route_guards.dart` über
/// `lib/app/routing/app_router.dart`. Der Zustand ist ein einzelner
/// unveränderlicher Wert, kein `ChangeNotifier` (ADR-003).
final authSessionProvider = NotifierProvider<AuthSessionNotifier, AuthSession>(
  AuthSessionNotifier.new,
);

/// Besitzer des Anmeldezustands.
///
/// ## [build] ist synchron, und das muss so sein
///
/// Dieselbe Begründung wie bei `FirstLaunchNotifier`: die Weiche im Router muss
/// beim **ersten** Redirect antworten. Ein `AsyncNotifier` hier würde jede
/// Route in einen Ladezustand zwingen, und zwar dauerhaft, weil die Weiche
/// keinen Ladezustand kennt: sie müsste raten, und jede Wahl wäre für den
/// halben Zustandsraum falsch.
///
/// Deshalb zwei Wege in einem: der Startwert kommt synchron aus
/// [AuthRepository.currentSession], die Änderungen aus
/// [AuthRepository.sessionChanges].
///
/// ## Kontobezogene Daten hängen nicht hier, sondern am Kontoschlüssel
///
/// `.claude/rules/supabase.md`: "Prevent account-scoped cache leakage after
/// logout or account changes." [_apply] verwirft deshalb nichts, mit Absicht.
/// Die Features kennen `identity` nicht (Regel 10); jedes hat einen eigenen
/// Kontoschlüssel (`collectedFactsAccountProvider`,
/// `progressionAccountProvider`, `huntAccountProvider`,
/// `dailyAccountProvider`), den `lib/app/bootstrap.dart` aus diesem Provider
/// füllt. Ein kontobezogener Zustand trägt das Konto im Familienschlüssel,
/// liest einen Speicher je Konto oder beobachtet den Schlüssel; nach einem
/// Wechsel liest er also von selbst die Daten des neuen Kontos. Die Daten am
/// Gerät räumt `accountDataWipeGuardProvider` in `lib/app/account/` ab.
///
/// Eine zentrale `ref.invalidate`-Liste hier müsste jeden dieser Provider
/// kennen und würde den ersten vergessenen still durchlassen. Die Inventur
/// aller kontobezogenen Zustände und ihr Test für Abmelden und direkten
/// Wechsel stehen in `docs/rebuild/p59-kontowechsel.md`; wer einen neuen baut,
/// ergänzt dort eine Zeile und in `test/app/account/account_switch_test.dart`
/// einen Test.
class AuthSessionNotifier extends Notifier<AuthSession> {
  /// Name des Diagnose-Ereignisses für einen Fehler auf dem Sitzungsstrom.
  static const String streamErrorEvent = 'identity.auth_session.stream_error';

  @override
  AuthSession build() {
    final repository = ref.watch(authRepositoryProvider);
    // `listen` vor dem Lesen des Startwerts: Streams in Dart liefern nie
    // synchron, es kann also zwischen beidem keine Ausgabe verlorengehen.
    final subscription = repository.sessionChanges().listen(
      _apply,
      onError: _reportStreamError,
    );
    ref.onDispose(subscription.cancel);
    return repository.currentSession();
  }

  void _apply(AuthSession session) {
    // ## Was diese Prüfung wirklich abfängt, gemessen
    //
    // Sie allein überlebt eine Mutation: solange `ref.onDispose` das Abonnement
    // abräumt, wird nach dem Entsorgen kein Ereignis mehr zugestellt, und dieser
    // Zweig läuft nie. Der Schutz greift **in Kombination**: nimmt man das
    // `cancel` weg, erreicht eine bereits eingereihte Ausgabe diesen Rumpf, und
    // ohne die Prüfung wirft das folgende `state =` mit "Cannot use the Ref of
    // NotifierProvider<AuthSessionNotifier, AuthSession> after it has been
    // disposed". Beides ist mit Mutationen belegt.
    //
    // Sie bleibt deshalb stehen: der Strom kommt von außen, seine
    // Zustellgarantien sind nicht unsere, und der Preis ist eine Zeile.
    if (!ref.mounted) {
      return;
    }
    state = session;
  }

  /// Ein Fehler auf dem Strom nimmt die Sitzung **nicht** zurück.
  ///
  /// Der Strom von Supabase meldet unter anderem eine fehlgeschlagene
  /// Token-Erneuerung ohne Netz. Daraus "abgemeldet" zu machen würde einen
  /// Nutzer bei jedem Funkloch aus der App werfen. Der letzte bekannte Stand
  /// bleibt gültig, bis das Backend etwas anderes sagt; wirklich abgemeldet
  /// wird über ein `signedOut`-Ereignis, also über [_apply].
  ///
  /// Gemeldet wird nur der **Typname**. Die Meldung des Vendors kann Interna
  /// tragen, und `cross-cutting-concerns.md` verbietet ganze Backend-Antworten
  /// im Log.
  void _reportStreamError(Object error, StackTrace stackTrace) {
    if (!ref.mounted) {
      return;
    }
    ref
        .read(diagnosticSinkProvider)
        .report(
          DiagnosticEvent(streamErrorEvent, <String, String>{
            'type': error.runtimeType.toString(),
          }, stackTrace),
        );
  }
}

/// Ob gerade ein Passwort-Reset läuft, P40.
///
/// `true` ab dem Ereignis `PASSWORD_RECOVERY` (`app.jsx:569-573`), bis der
/// Nutzer auf dem Bildschirm „Neues Passwort“ speichert oder „Später“ wählt.
/// Die Weiche in `lib/app/routing/route_guards.dart` liest den Wert und
/// schickt so lange auf `/new-password`; die PWA legt den Bildschirm dafür
/// über alles (`app.jsx:1899-1905`).
final passwordRecoveryProvider =
    NotifierProvider<PasswordRecoveryNotifier, bool>(
      PasswordRecoveryNotifier.new,
    );

/// Besitzer des Merkers aus [passwordRecoveryProvider].
class PasswordRecoveryNotifier extends Notifier<bool> {
  @override
  bool build() {
    final subscription = ref
        .watch(authRepositoryProvider)
        .passwordRecoveries()
        .listen((_) {
          if (ref.mounted) {
            state = true;
          }
        });
    ref.onDispose(subscription.cancel);
    // Endet die Sitzung vorher (Abmelden, abgelaufener Link), ist auch der
    // Reset vorbei. Sonst landete die nächste Anmeldung, auch die eines
    // anderen Kontos, auf „Neues Passwort“.
    ref.listen(authSessionProvider, (_, AuthSession next) {
      if (!next.isSignedIn) {
        state = false;
      }
    });
    return false;
  }

  /// Der Nutzer hat gespeichert oder „Später“ gewählt.
  void finish() => state = false;
}
