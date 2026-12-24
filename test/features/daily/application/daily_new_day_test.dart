// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket nur für einen Test.
// ignore_for_file: depend_on_referenced_packages

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_session.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_daily_repository.dart';

/// Ein neuer Tag bringt die neue Geschichte, ohne Neustart (E-679).
void main() {
  const DailyKey guest = (account: null, languageCode: 'de');
  // Drei Uhr in Berlin, eine Stunde vor dem neuen Tag.
  final DateTime night = DateTime.utc(2026, 12, 18, 2);

  late DateTime now;
  late FakeDailyRepository server;
  late ProviderContainer container;

  DailyFeed feedOf(int day, String story) => DailyFeed(
    serverDay: DateTime.utc(2026, 12, day),
    today: DailyEntry(question: dailyQuestion(story)),
    next: <DailyQuestion>[dailyQuestion('b')],
  );

  setUp(() {
    now = night;
    server = FakeDailyRepository(feedOf(17, 'gestern'));
    container = ProviderContainer(
      overrides: [
        loadRecoveryClockProvider.overrideWithValue(() => now),
        dailyClockProvider.overrideWithValue(() => now),
        dailyRepositoryProvider.overrideWithValue(server),
        dailyGuestStoreProvider.overrideWithValue(InMemoryDailyGuestStore()),
      ],
    )..listen(loadRecoveryProvider, (_, _) {});
  });

  tearDown(() => container.dispose());

  void lifecycle(AppLifecycleState state) =>
      container.read(appForegroundProvider.notifier).apply(state);

  void pass(FakeAsync time, Duration duration) {
    const Duration step = Duration(seconds: 10);
    for (Duration gone = Duration.zero; gone < duration; gone += step) {
      now = now.add(step);
      time.elapse(step);
    }
  }

  String? today() =>
      container.read(dailyFeedProvider(guest)).value?.today?.question.storyId;

  test('während die App offen ist', () {
    fakeAsync((FakeAsync time) {
      container.listen(dailyFeedProvider(guest), (_, _) {});
      time.elapse(Duration.zero);
      server.feedResult = feedOf(18, 'heute');
      pass(time, const Duration(minutes: 59));
      expect(today(), 'gestern');
      expect(server.excludes, hasLength(1));

      pass(time, const Duration(minutes: 3));
      expect(today(), 'heute');
      pass(time, const Duration(hours: 20));
      expect(server.excludes, hasLength(2));
      container.dispose();
    });
  });

  test('beim Zurückkommen am nächsten Morgen', () {
    fakeAsync((FakeAsync time) {
      container.listen(dailyFeedProvider(guest), (_, _) {});
      time.elapse(Duration.zero);
      lifecycle(AppLifecycleState.paused);
      now = night.add(const Duration(hours: 6));
      server.feedResult = feedOf(18, 'heute');
      lifecycle(AppLifecycleState.resumed);
      time.elapse(Duration.zero);

      expect(today(), 'heute');
      container.dispose();
    });
  });

  test('am selben Tag fragt auch eine lange Pause nichts', () {
    fakeAsync((FakeAsync time) {
      container.listen(dailyFeedProvider(guest), (_, _) {});
      time.elapse(Duration.zero);
      lifecycle(AppLifecycleState.paused);
      now = night.add(const Duration(minutes: 40));
      lifecycle(AppLifecycleState.resumed);
      time.elapse(Duration.zero);

      expect(server.excludes, hasLength(1));
      container.dispose();
    });
  });

  test('geht die Uhr des Handys vor, fragt es selten statt im Kreis', () {
    fakeAsync((FakeAsync time) {
      now = night.add(const Duration(days: 1));
      container.listen(dailyFeedProvider(guest), (_, _) {});
      time.elapse(Duration.zero);
      pass(time, const Duration(hours: 1));

      expect(server.excludes.length, inInclusiveRange(4, 5));
      container.dispose();
    });
  });

  test('in der Zone des Handys, wenn der Server danach rechnet', () {
    fakeAsync((FakeAsync time) {
      now = DateTime(2026, 12, 18, 3, 30);
      server.feedResult = DailyFeed(
        serverDay: DateTime.utc(2026, 12, 17),
        today: DailyEntry(question: dailyQuestion('gestern')),
        timezone: 'Pacific/Auckland',
      );
      final ProviderContainer there = ProviderContainer(
        overrides: [
          loadRecoveryClockProvider.overrideWithValue(() => now),
          dailyClockProvider.overrideWithValue(() => now),
          dailyRepositoryProvider.overrideWithValue(server),
          dailyDeviceZoneProvider.overrideWithValue(
            () async => 'Pacific/Auckland',
          ),
        ],
      )..listen(loadRecoveryProvider, (_, _) {});
      there.listen(dailyFeedProvider(guest), (_, _) {});
      time.elapse(Duration.zero);
      pass(time, const Duration(minutes: 29));
      expect(server.excludes, hasLength(1));
      pass(time, const Duration(minutes: 3));
      expect(server.excludes, hasLength(2));
      there.dispose();
      container.dispose();
    });
  });

  test('wer gerade liest, behält seine Seite', () {
    fakeAsync((FakeAsync time) {
      container
        ..listen(dailyFeedProvider(guest), (_, _) {})
        ..listen(dailySessionProvider(guest), (_, _) {});
      time.elapse(Duration.zero);
      String? open() => container
          .read(dailySessionProvider(guest))
          .walk
          ?.card
          ?.question
          .storyId;
      expect(open(), 'gestern');
      server.feedResult = feedOf(18, 'heute');
      pass(time, const Duration(hours: 2));

      expect(today(), 'heute');
      expect(open(), 'gestern');
      container.dispose();
    });
  });
}
