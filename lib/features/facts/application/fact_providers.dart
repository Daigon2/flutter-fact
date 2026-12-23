/// Der Zugang zu Fakten für alle höheren Schichten, als Riverpod-Komposition
/// (ADR-005).
///
/// ## Warum es diesen Provider zusätzlich gibt
///
/// `features/facts/data/repositories/supabase_fact_repository.dart` hat schon
/// einen, `supabaseFactRepositoryProvider`. Der ist für alles außer der
/// App-Komposition **unerreichbar**: Regel 17 verbietet `presentation` jeden
/// Import aus `data`, auch aus dem eigenen Feature, und Regel 9 verbietet ihn
/// jedem anderen Feature ohnehin. `dependency-rules.md` benennt das seit E-32
/// ausdrücklich als offenen Punkt und schreibt dazu: „the fix belongs to the
/// step that connects `facts` to the map". Das ist dieser Schritt.
///
/// Die Aufteilung folgt damit genau der Regel aus `dependency-rules.md`,
/// Abschnitt „Providers that construct dependencies": der Provider **neben der
/// Implementierung** baut sie und wird nur von `lib/app/` gelesen, der
/// Provider **auf dem Vertrag** steht hier und ist der einzige Weg für höhere
/// Schichten.
///
/// ## Warum in `application/` und nicht in `presentation/`
///
/// E-32 nennt als zu kopierendes Muster `authRepositoryProvider`, und der liegt
/// in `identity/presentation/notifiers/`. Das geht hier nicht: der Verbraucher
/// ist `features/discovery`, und Regel 8 verbietet jedem Feature den Import aus
/// dem `presentation` eines anderen. Der Vertrag selbst kann den Provider auch
/// nicht tragen, `features/facts/domain/` darf Riverpod nicht kennen (Regel 2).
/// Bleibt `application/`, und Regel 10 nennt genau das als erlaubten Weg über
/// die Feature-Grenze: „a public domain/application contract".
///
/// Das ist derselbe Zwang, aus dem `map/application/` entstanden ist, siehe
/// dort.
library;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/archived_facts.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Woher die App ihre Fakten bekommt.
///
/// Der Standard ist [unavailableFactRepository], also **kein Fakt und ein
/// sichtbarer Fehlschlag**. Die echte Fassung setzt `lib/app/bootstrap.dart`
/// per Override ein; ein Test dort ist das Netz darunter, denn ein fehlender
/// Override wäre sonst eine App mit leerer Karte und ohne jede Meldung.
final Provider<FactRepository> factRepositoryProvider =
    Provider<FactRepository>((ref) => unavailableFactRepository);

/// Vermerkt an einer eigenen Geschichte, für welches Konto sie es ist (P104).
///
/// [account] ist das Konto, für das gefragt wurde, also vor dem `await`
/// gelesen. Siehe [Fact.mineFor].
Fact _markOwn(Fact fact, String? account) =>
    fact.isMine && account != null ? fact.copyWith(mineFor: account) : fact;

/// Alle veröffentlichten Fakten, einmal geladen und von allen Features geteilt.
///
/// ## Warum es diesen Provider gibt
///
/// Die vollständige Liste hat Verbraucher in mehreren Features, darunter
/// `factOverlayProvider` in `discovery` und der Startpunkt-Picker: er zählt
/// die Fakten im Umkreis von 600
/// Metern (`screen-challenge.jsx:2995-3001`) und übergibt dem Routengenerator
/// seinen Kandidatenpool. Regel 8 lässt ihn nicht an den Provider von
/// `discovery`, und ein zweiter eigener Ladevorgang wären zwei vollständige
/// Abrufe derselben Tabelle beim ersten Öffnen des Reiters.
///
/// Deshalb steht das Laden hier, in der Application-Schicht des Features, dem
/// die Daten gehören, und beide Verbraucher hängen daran. Das ist derselbe
/// Zwang, aus dem [factRepositoryProvider] entstanden ist, siehe Kopf dieser
/// Datei.
///
/// ## Ohne Stadtfilter, und das ist kein Versäumnis
///
/// [FactQuery.all], wie `api.jsx:119` in der Quelle. Die aktuelle Stadt gehört
/// `features/city`, und wer sie braucht, filtert selbst über [FactCity.isIn],
/// wie die Schnitzeljagd.
///
/// **Eine leere Liste ist hier nicht dasselbe wie ein Fehlschlag.**
/// `FactRepository` wirft bei Infrastrukturproblemen, und der `AsyncError`
/// bleibt sichtbar; eine Stadt ohne Fakten sähe sonst aus wie ein Netzfehler.
///
/// ## Neu bei jedem Kontowechsel (E-277, P104)
///
/// `public.facts` lässt die Geschichten blockierter Personen weg und sagt mit
/// `is_mine`, welche die eigenen sind. Beides hängt am Konto, also lädt ein
/// An- oder Abmelden neu. Bis die Antwort da ist, bleiben die bisherigen
/// Fakten stehen. Beim Start kostet das keine zweite Abfrage: die gespeicherte
/// Sitzung ist vor dem ersten Lesen da, und ein erneuertes Token ändert die
/// Kennung nicht.
///
/// ## Ohne Netz gestartet (E-553)
///
/// Ein Fehlschlag steht sofort als Fehler da, und [loadWithRecovery] holt die
/// Fakten nach, sobald der Server wieder zu erreichen ist.
final FutureProvider<List<Fact>> allFactsProvider = FutureProvider<List<Fact>>((
  ref,
) async {
  // Vor dem `await` gelesen, aus demselben Grund wie unten.
  final String? account = ref.watch(collectedFactsAccountProvider);
  final FactRepository repository = ref.watch(factRepositoryProvider);
  final FactBatch batch = await loadWithRecovery(
    ref,
    () => repository.fetchFacts(query: FactQuery.all),
  );
  return <Fact>[for (final Fact fact in batch.facts) _markOwn(fact, account)];
}, retry: leaveToLoadRecovery);

/// Die archivierten Fakten, die das angemeldete Konto gesammelt hat (P96, J79).
///
/// ## Nur für Reisebuch und Akte
///
/// Karte, Jagd und Daily lesen [allFactsProvider], und dort kommt ein
/// archivierter Fakt nie vor. Wer ihn sehen darf, liest
/// [travelBookFactsProvider] oder [factByIdProvider].
///
/// ## Ein Gast fragt nicht
///
/// Ohne Konto antwortet der Server `42501`. Der Provider hängt am Konto: ein
/// Wechsel fragt für das neue Konto neu, und nach dem Abmelden bleibt keine
/// Liste der Vorgängerin stehen.
///
/// ## Scheitern ist still, und das ist Absicht
///
/// War die Liste für dieses Konto schon einmal da, bleibt sie stehen: neu
/// geladen wird auch nach einem Block und nach einer Änderung am eigenen Namen
/// (P111), und ein Funkloch dabei soll das Reisebuch nicht leeren.
///
/// Kein Netz, keine Berechtigung, ein Server ohne die Funktion: das Reisebuch
/// sieht dann aus wie vor P96, statt wegen einer Zusatzliste einen Fehler zu
/// zeigen. Was das Repository meldet, landet in der Diagnose. Neu gefragt
/// wird, sobald der Server wieder zu erreichen ist (E-553).
final FutureProvider<List<Fact>> myArchivedFactsProvider =
    FutureProvider<List<Fact>>((ref) async {
      final String? account = ref.watch(collectedFactsAccountProvider);
      final _LastArchived last = ref.watch(_lastArchivedProvider)
        ..keepOnly(account);
      if (account == null) {
        return const <Fact>[];
      }
      final FactRepository repository = ref.watch(factRepositoryProvider);
      try {
        final FactBatch batch = await loadWithRecovery(
          ref,
          repository.fetchMyArchivedFacts,
        );
        final List<Fact> facts = <Fact>[
          for (final Fact fact in batch.facts) _markOwn(fact, account),
        ];
        if (ref.mounted) {
          last.facts = facts;
        }
        return facts;
      } on FactFailure {
        return ref.mounted ? last.facts : const <Fact>[];
      }
    }, retry: leaveToLoadRecovery);

final Provider<_LastArchived> _lastArchivedProvider = Provider<_LastArchived>(
  (ref) => _LastArchived(),
);

/// Was [myArchivedFactsProvider] zuletzt geladen hat, nur für ein Konto.
class _LastArchived {
  String? _account;
  List<Fact> facts = const <Fact>[];

  /// Ein anderes Konto sieht davon nichts, und nach der Rückkehr ist es weg.
  void keepOnly(String? account) {
    if (account != _account) {
      _account = account;
      facts = const <Fact>[];
    }
  }
}

/// Die Fakten des Reisebuchs: alle veröffentlichten und dazu die eigenen
/// archivierten (P96, J79, E-216).
///
/// Das Regal zählt damit einen archivierten, gesammelten Fakt in Zähler und
/// Nenner seiner Stadt weiter, wie der Server im Stadtfortschritt (E-215).
/// Die Regel steht in [withArchivedFacts].
///
/// Scheitert die Liste der veröffentlichten Fakten, bleibt das ein Fehler
/// dieses Providers; die archivierten scheitern nie, siehe
/// [myArchivedFactsProvider].
final FutureProvider<List<Fact>> travelBookFactsProvider =
    FutureProvider<List<Fact>>((ref) async {
      // Beide vor dem ersten `await` gelesen, aus demselben Grund wie oben.
      final Future<List<Fact>> published = ref.watch(allFactsProvider.future);
      final Future<List<Fact>> archived = ref.watch(
        myArchivedFactsProvider.future,
      );
      return withArchivedFacts(
        published: await published,
        archived: await archived,
      );
    }, retry: leaveToLoadRecovery);

/// Ein einzelner Fakt frisch vom Server, bei jedem Öffnen einmal.
///
/// Die Akte liest [factByIdProvider]. Wer noch einmal laden will, wirft
/// **diesen** Provider weg.
///
/// Riverpod wiederholt nicht selbst: es versuchte es sonst zehnmal und meldete
/// dabei die ganze Zeit „lädt“ (E-141). Die Akte zeigt den Fehler und einen
/// Knopf, und [loadWithRecovery] holt den Fakt nach.
// Der Typ `FutureProviderFamily` liegt in `flutter_riverpod/misc.dart`, ein
// zweiter Import nur für die Annotation lohnt nicht.
// ignore: strict_top_level_inference
final fetchedFactProvider = FutureProvider.autoDispose.family<Fact?, FactId>((
  Ref ref,
  FactId id,
) async {
  // Vor dem `await` gelesen: danach ist `ref.watch` nicht mehr dasselbe. Am
  // Konto hängt er aus demselben Grund wie [allFactsProvider].
  final String? account = ref.watch(collectedFactsAccountProvider);
  final FactRepository repository = ref.watch(factRepositoryProvider);
  final FactBatch batch = await loadWithRecovery(
    ref,
    () => repository.fetchFactById(id),
  );
  final Fact? fact = batch.singleOrNull;
  return fact == null ? null : _markOwn(fact, account);
}, retry: leaveToLoadRecovery);

/// Ein einzelner Fakt, für die Akte-Ansicht.
///
/// Was in [allFactsProvider] schon da ist, steht sofort da, auch ohne Netz.
/// Daneben fragt [fetchedFactProvider] den Server, und seine Fassung löst die
/// alte ab. Scheitert das oder kennt er den Fakt nicht mehr, bleibt stehen,
/// was die App hat: niemandem wird beim Lesen die Seite weggenommen.
///
/// `null` heißt **nicht gefunden oder nicht sichtbar** und ist kein Fehlschlag:
/// die RLS-Policy „read facts" verbirgt unveröffentlichte Fakten
/// erwartungsgemäß, siehe [FactRepository.fetchFactById]. Ein
/// Infrastrukturfehlschlag kommt als `AsyncError` heraus, aber nur, wenn die
/// App den Fakt nicht hat.
///
/// Der Schlüssel ist [FactId] und kein `int`: vertauschte Zahlen sähen im
/// Aufruf sonst gleich aus.
// ignore: strict_top_level_inference
final factByIdProvider = FutureProvider.autoDispose.family<Fact?, FactId>((
  Ref ref,
  FactId id,
) {
  final Fact? fetched = ref.watch(
    fetchedFactProvider(id).select((AsyncValue<Fact?> state) => state.value),
  );
  final Fact? held = ref.watch(
    allFactsProvider.select(
      (AsyncValue<List<Fact>> facts) =>
          facts.value?.where((Fact fact) => fact.id == id).firstOrNull,
    ),
  );
  // P96: ein eigener archivierter Fakt. `public.facts` verbirgt ihn, der
  // Einzelabruf liefert also `null`, und die Akte bliebe sonst leer.
  final Fact? archived = ref.watch(
    myArchivedFactsProvider.select(
      (AsyncValue<List<Fact>> facts) =>
          facts.value?.where((Fact fact) => fact.id == id).firstOrNull,
    ),
  );
  // Synchron, damit die Akte ohne ein Bild Ladekreis aufgeht.
  return fetched ??
      held ??
      archived ??
      ref.watch(fetchedFactProvider(id).future);
}, retry: leaveToLoadRecovery);
