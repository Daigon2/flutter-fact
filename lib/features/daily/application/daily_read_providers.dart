/// „Schon gelesen“ je Stadt (P63), `daily-story.jsx:419-458`
/// (`DailyReadList`) und der Einbau am Buchdeckel `screen-wallet.jsx:583-590`.
///
/// ## Woher die Liste kommt
///
/// Die PWA liest beides am Gerät: die Antworten aus `fact_daily_answers` und
/// die Geschichten aus dem Bündel `window.DAILY_STORIES`. Hier gibt es kein
/// Bündel, und am Gerät liegt für ein Konto kein Daily-Eintrag (P22). Darum:
///
/// * **Konto:** `get_daily_history`, der Verlauf des Servers mit Auflösung,
///   das Neueste zuerst. Ein Abruf je Konto und Sprache, die Städte filtern
///   daraus.
/// * **Gast:** die Einträge am Gerät (`fact_daily_answers`) tragen Stadt und
///   Tipp, aber keinen Titel. Den liefert `reveal_daily_guess` für genau
///   diesen Tipp noch einmal; die Funktion speichert nichts. Gefragt wird nur
///   für die Stadt, deren Band offen ist.
///
/// Neuer Zustand am Gerät entsteht dabei nicht, also auch nichts, was beim
/// Abmelden gelöscht werden müsste. Die Liste hängt am Kontoschlüssel
/// ([DailyKey]), ein Kontowechsel sieht nie die Liste des vorigen.
library;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

/// Eine gelesene Geschichte mit ihrer Auflösung.
final class DailyReadStory {
  /// Erzeugt den Eintrag.
  const DailyReadStory({required this.storyId, required this.reveal});

  /// Die Geschichte.
  final String storyId;

  /// Titel, Text und Quelle in der Sprache der App.
  final DailyReveal reveal;
}

/// Konto, Sprache und Stadt (Kennung aus `app.cities`).
typedef DailyReadKey = ({String? account, String languageCode, String cityId});

/// Der Leseverlauf eines Kontos über alle Städte. Für einen Gast leer.
final dailyReadHistoryProvider = FutureProvider.autoDispose
    .family<List<DailyReadStory>, DailyKey>((ref, DailyKey key) async {
      if (key.account == null) {
        return const <DailyReadStory>[];
      }
      // Erst die Gastzeit ins Konto, sonst fehlt, was gerade übergeben wird.
      await ref.watch(dailyHandoverProvider.future);
      if (!ref.mounted) {
        return const <DailyReadStory>[];
      }
      final List<DailyEntry> entries = await loadWithRecovery(
        ref,
        () => ref
            .watch(dailyRepositoryProvider)
            .history(languageCode: key.languageCode),
      );
      return <DailyReadStory>[
        for (final DailyEntry entry in entries)
          if (entry.reveal case final DailyReveal reveal)
            DailyReadStory(storyId: entry.question.storyId, reveal: reveal),
      ];
    }, retry: leaveToLoadRecovery);

/// Ob jemand zu [factId] schon in der Geschichte des Tages geraten hat
/// (P131e), `dailyKnownFactBonus` in `daily-story.jsx:182-195`. Übersprungen
/// und nur gelesen zählt nicht. Ohne Netz `false`: der Hinweis ist nett, mehr
/// nicht.
///
/// [read] ist `ref.read` und wird nur vor dem ersten Warten benutzt, damit die
/// Seite, die fragt, danach schließen darf.
Future<bool> dailyKnowsFact(
  T Function<T>(ProviderListenable<T> provider) read,
  int factId,
) async {
  if (read(dailyAccountProvider) == null) {
    return read(dailyGuestRecordsProvider).any(
      (DailyRecord record) => record.factId == factId && record.correct != null,
    );
  }
  try {
    final List<DailyEntry> entries = await read(
      dailyRepositoryProvider,
    ).history(languageCode: read(appLanguageProvider).code);
    return entries.any(
      (DailyEntry entry) =>
          entry.reveal?.factId == factId && entry.record?.correct != null,
    );
  } on DailyFailure {
    return false;
  }
}

/// „Schon gelesen“ für eine Stadt, das Neueste zuerst.
///
/// Scheitert ein Abruf am Netz, scheitert die ganze Liste: eine halbe Liste
/// sähe aus wie die ganze. Eine Geschichte, die es nicht mehr gibt, fällt
/// dagegen still heraus.
final dailyReadListProvider = FutureProvider.autoDispose
    .family<List<DailyReadStory>, DailyReadKey>((ref, DailyReadKey key) async {
      final String? account = key.account;
      if (account != null) {
        final List<DailyReadStory> all = await ref.watch(
          dailyReadHistoryProvider((
            account: account,
            languageCode: key.languageCode,
          )).future,
        );
        return <DailyReadStory>[
          for (final DailyReadStory story in all)
            if (story.reveal.cityId == key.cityId) story,
        ];
      }

      final List<DailyRecord> records =
          <DailyRecord>[
            for (final DailyRecord record in ref.watch(
              dailyGuestRecordsProvider,
            ))
              if (record.cityId == key.cityId) record,
          ]..sort(
            (DailyRecord a, DailyRecord b) =>
                (b.recordedAt ?? b.day).compareTo(a.recordedAt ?? a.day),
          );
      final DailyRepository repository = ref.watch(dailyRepositoryProvider);
      return loadWithRecovery(
        ref,
        () => _guestStories(repository, records, key.languageCode),
      );
    }, retry: leaveToLoadRecovery);

Future<List<DailyReadStory>> _guestStories(
  DailyRepository repository,
  List<DailyRecord> records,
  String languageCode,
) async {
  final List<DailyReadStory> stories = <DailyReadStory>[];
  for (final DailyRecord record in records) {
    final DailyOutcome outcome;
    try {
      outcome = await repository.guess(
        versionId: record.versionId,
        action: record.action,
        choiceId: record.choiceId,
        number: record.number,
      );
    } on DailyStoryGone {
      continue;
    } on DailyInputRejected {
      continue;
    }
    final DailyReveal? reveal =
        outcome.reveals[languageCode] ?? outcome.reveals.values.firstOrNull;
    if (reveal != null) {
      stories.add(DailyReadStory(storyId: record.storyId, reveal: reveal));
    }
  }
  return stories;
}
