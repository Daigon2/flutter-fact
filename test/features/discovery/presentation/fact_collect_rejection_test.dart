import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_booking.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';

/// P69, E-120: lehnt der Server ein Sammeln ab, sagt die App es in einem
/// Satz, statt es nur ins Protokoll zu schreiben.
void main() {
  test('jeder Hinweis nennt die Coins (P121, E-737)', () {
    for (final Map<String, String> texts in AppLanguage.values.map(
      supplementTextsFor,
    )) {
      final Iterable<String> notices = texts.keys.where(
        (String key) => key.startsWith('collect.notice.'),
      );
      expect(notices, hasLength(8));
      for (final String key in notices) {
        expect(texts[key]!.toLowerCase(), contains('coins'), reason: key);
      }
    }
  });

  group('collectNoticeKey', () {
    final Map<CollectFailure, String> expected = <CollectFailure, String>{
      // Vom Server und aus der Vorprüfung: derselbe Satz, weil sich eine alte
      // Messung und eine falsch gehende Uhr nicht unterscheiden lassen.
      const CollectMeasurementStale(code: '22023'): 'collect.notice.clock',
      const CollectMeasurementStale(code: 'precheck'): 'collect.notice.clock',
      const CollectOutOfRange(code: '22023'): 'collect.notice.distance',
      const CollectGpsTooInaccurate(code: '22023'): 'collect.notice.location',
      const CollectInvalidPosition(code: 'precheck'): 'collect.notice.location',
      const CollectFactUnavailable(code: '22023'): 'collect.notice.fact',
      const CollectAccountRequired(code: '42501'): 'collect.notice.account',
      const CollectUnavailable(code: 'SocketException'):
          'collect.notice.network',
      const CollectUnavailable(code: '0A000', reachedServer: true):
          'collect.notice.unconfirmed',
      const CollectUnavailable(
        code: 'collect_fact_unreadable',
        reachedServer: true,
      ): 'collect.notice.unconfirmed',
      const CollectOperationConflict(code: '22023'):
          'collect.notice.unconfirmed',
    };
    for (final MapEntry(key: failure, value: key) in expected.entries) {
      test('$failure wird $key', () {
        expect(collectNoticeKey(failure), key);
      });
    }

    test(
      'jeder Satz steht auf Deutsch und Englisch, jeder ist ein anderer',
      () {
        final Set<String> keys = <String>{
          ...expected.values,
          collectAlreadyClaimedKey,
        };
        for (final AppLanguage language in <AppLanguage>[
          AppLanguage.de,
          AppLanguage.en,
        ]) {
          final Map<String, String> texts = supplementTextsFor(language);
          for (final String key in keys) {
            expect(texts[key], isNotNull, reason: '$key fehlt in $language');
            expect(texts[key], isNot(contains('\u2014')), reason: key);
            expect(texts[key], isNot(contains(' \u2013 ')), reason: key);
          }
          expect(
            keys.map((k) => texts[k]).toSet(),
            hasLength(keys.length),
            reason: 'zwei Fälle mit demselben Satz in $language',
          );
        }
      },
    );

    test(
      'der Satz zur Uhr schickt in die Einstellungen für Datum und Uhrzeit',
      () {
        expect(
          supplementTextsFor(AppLanguage.de)['collect.notice.clock'],
          allOf(contains('Datum und Uhrzeit'), contains('Einstellungen')),
        );
        expect(
          supplementTextsFor(AppLanguage.en)['collect.notice.clock'],
          allOf(contains('date and time'), contains('Settings')),
        );
      },
    );
  });

  group('der Hinweis am Bildschirm', () {
    for (final Brightness brightness in Brightness.values) {
      for (final AppLanguage language in <AppLanguage>[
        AppLanguage.de,
        AppLanguage.en,
      ]) {
        testWidgets(
          'Uhr falsch: der Satz erscheint, lesbar ($brightness, $language)',
          (tester) async {
            await _pumpAndBook(
              tester,
              _Answering(failure: const CollectMeasurementStale(code: '22023')),
              brightness: brightness,
              language: language,
            );

            expect(
              find.text(supplementTextsFor(language)['collect.notice.clock']!),
              findsOneWidget,
            );
            await expectMeetsGuidelines(tester);
          },
        );
      }
    }

    testWidgets('zu weit weg: der Satz zum Abstand', (tester) async {
      await _pumpAndBook(
        tester,
        _Answering(failure: const CollectOutOfRange(code: '22023')),
      );

      expect(
        find.text(
          supplementTextsFor(AppLanguage.de)['collect.notice.distance']!,
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'schon gesammelt: der Server bucht nichts und die App sagt es',
      (tester) async {
        await _pumpAndBook(tester, _Answering(alreadyClaimed: true));

        expect(
          find.text(
            supplementTextsFor(AppLanguage.de)[collectAlreadyClaimedKey]!,
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('den Fakt kennt man aus der Geschichte des Tages (P131e)', (
      tester,
    ) async {
      final String known = AppStrings.of(AppLanguage.de).text('daily.known');
      await _pumpAndBook(tester, _Answering(), dailyFactId: 7);
      // Erst die Freude über den Fund, `setTimeout(…, 1800)`.
      expect(find.byType(SnackBar), findsNothing);
      await tester.pump(factKnownFromDailyDelay);
      await tester.pump();
      expect(find.text(known), findsOneWidget);
    });

    testWidgets('ein anderer Fakt: kein Hinweis', (tester) async {
      await _pumpAndBook(tester, _Answering(), dailyFactId: 8);
      await tester.pump(factKnownFromDailyDelay * 2);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('eine Ablehnung verdrängt der Hinweis nicht', (tester) async {
      await _pumpAndBook(
        tester,
        _Answering(failure: const CollectOutOfRange(code: '22023')),
        dailyFactId: 7,
      );
      await tester.pump(factKnownFromDailyDelay * 2);
      expect(
        find.text(
          supplementTextsFor(AppLanguage.de)['collect.notice.distance']!,
        ),
        findsOneWidget,
      );
    });

    testWidgets('belohnt: kein Hinweis', (tester) async {
      await _pumpAndBook(tester, _Answering());

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('als Gast: kein Hinweis, der Server wird nicht gefragt', (
      tester,
    ) async {
      final _Answering repository = _Answering(
        failure: const CollectAccountRequired(code: '42501'),
      );
      await _pumpAndBook(tester, repository, signedIn: false);

      expect(repository.attempts, 0);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('der Hinweis kommt auch, wenn die Akte schon zu ist', (
      tester,
    ) async {
      await _pumpAndBook(
        tester,
        _Answering(failure: const CollectMeasurementStale(code: '22023')),
        mounted: false,
      );

      expect(
        find.text(supplementTextsFor(AppLanguage.de)['collect.notice.clock']!),
        findsOneWidget,
      );
    });
  });
}

Future<void> _pumpAndBook(
  WidgetTester tester,
  _Answering repository, {
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.de,
  bool signedIn = true,
  bool mounted = true,
  int? dailyFactId,
}) async {
  late WidgetRef widgetRef;
  late BuildContext pageContext;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        progressRepositoryProvider.overrideWithValue(const _Progress()),
        progressionAccountProvider.overrideWith((ref) => 'a'),
        collectionRepositoryProvider.overrideWithValue(repository),
        collectionSignedInProvider.overrideWithValue(signedIn),
        collectClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 19, 12),
        ),
        collectWaitProvider.overrideWithValue((_) async {}),
        dailyGuestStoreProvider.overrideWithValue(
          InMemoryDailyGuestStore(<DailyRecord>[
            if (dailyFactId != null)
              DailyRecord(
                storyId: 's',
                versionId: 'v',
                action: DailyAction.answer,
                day: DateTime.utc(2026, 12, 18),
                correct: false,
                factId: dailyFactId,
              ),
          ]),
        ),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.light
            ? FactTheme.light()
            : FactTheme.dark(),
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) {
              widgetRef = ref;
              pageContext = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  bookFactCollect(
    widgetRef,
    factId: 7,
    fix: DevicePosition(
      latitude: 48.1351,
      longitude: 11.582,
      accuracyInMeters: 8,
      measuredAtUtc: DateTime.utc(2026, 12, 19, 12),
    ),
    messenger: ScaffoldMessenger.maybeOf(pageContext),
  );
  await tester.pump();
  // Die Einblendung des Hinweises.
  await tester.pump(const Duration(seconds: 1));
}

/// Antwortet sofort: mit [failure], sonst mit einer Buchung.
class _Answering implements CollectionRepository {
  _Answering({this.failure, this.alreadyClaimed = false});

  final CollectFailure? failure;
  final bool alreadyClaimed;
  int attempts = 0;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    attempts++;
    final CollectFailure? rejected = failure;
    if (rejected != null) {
      throw rejected;
    }
    return CollectOutcome(
      factId: attempt.factId,
      confirmedAtUtc: DateTime.utc(2026, 12, 19, 12),
      rewarded: !alreadyClaimed,
      alreadyClaimed: alreadyClaimed,
      creditedCoins: alreadyClaimed ? 0 : 50,
      creditedXp: alreadyClaimed ? 0 : 10,
      creditedScore: alreadyClaimed ? 0 : 10,
      coinBalance: 200,
      xp: 70,
      score: 40,
    );
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async => <int>[];

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {}
}

class _Progress implements ProgressRepository {
  const _Progress();

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 150, xp: 0, score: 0);
}
