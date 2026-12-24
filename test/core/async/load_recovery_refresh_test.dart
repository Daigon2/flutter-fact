// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket nur für einen Test.
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was veraltet, lädt sich von selbst neu: nach einer längeren Pause (E-680)
/// und zu einer Uhrzeit (E-679).
void main() {
  final DateTime start = DateTime.utc(2026, 12, 24, 20);
  const Duration briefly = Duration(minutes: 4);
  const Duration long = Duration(minutes: 6);

  late bool online;
  late int probes;
  late int requests;
  late DateTime now;
  late DateTime? due;
  late List<AsyncValue<int>> seen;
  late ProviderContainer container;

  Future<int> ask() async {
    requests++;
    if (!online) {
      throw const _NoAnswer();
    }
    return requests;
  }

  final coins = FutureProvider.autoDispose<int>((ref) {
    refreshAfterAbsence(ref);
    return loadWithRecovery(ref, ask);
  }, retry: leaveToLoadRecovery);
  final today = FutureProvider.autoDispose<int>((ref) async {
    final int story = await loadWithRecovery(ref, ask);
    if (due case final DateTime due) {
      refreshAt(ref, due);
    }
    return story;
  }, retry: leaveToLoadRecovery);

  setUp(() {
    online = true;
    probes = 0;
    requests = 0;
    now = start;
    due = null;
    seen = <AsyncValue<int>>[];
    container = ProviderContainer(
      overrides: [
        loadRecoveryClockProvider.overrideWithValue(() => now),
        loadRecoveryProbeProvider.overrideWithValue(() async {
          probes++;
          return online;
        }),
      ],
    )..listen(loadRecoveryProvider, (_, _) {});
  });

  tearDown(() => container.dispose());

  void lifecycle(AppLifecycleState state) =>
      container.read(appForegroundProvider.notifier).apply(state);

  void pass(FakeAsync time, Duration duration) {
    // In kleinen Schritten, damit die Uhr mit den Zeitgebern läuft.
    const Duration step = Duration(seconds: 1);
    for (Duration gone = Duration.zero; gone < duration; gone += step) {
      now = now.add(step);
      time.elapse(step);
    }
  }

  void leaveFor(FakeAsync time, Duration duration) {
    lifecycle(AppLifecycleState.paused);
    pass(time, duration);
    lifecycle(AppLifecycleState.resumed);
    time.elapse(Duration.zero);
  }

  ProviderSubscription<AsyncValue<int>> show(
    FutureProvider<int> provider,
    FakeAsync time,
  ) {
    final ProviderSubscription<AsyncValue<int>> shown = container.listen(
      provider,
      (_, AsyncValue<int> next) => seen.add(next),
    );
    time.elapse(Duration.zero);
    seen.clear();
    return shown;
  }

  group('nach einer längeren Pause', () {
    test('lädt es genau einmal neu, und das Alte steht bis dahin da', () {
      fakeAsync((FakeAsync time) {
        final shown = show(coins, time);
        leaveFor(time, long);

        expect(requests, 2);
        expect(shown.read().value, 2);
        expect(
          seen.map((AsyncValue<int> value) => value.value),
          isNot(contains(null)),
        );
        pass(time, const Duration(hours: 1));
        expect(requests, 2);
        container.dispose();
      });
    });

    test('auch beim zweiten Mal', () {
      fakeAsync((FakeAsync time) {
        show(coins, time);
        leaveFor(time, long);
        leaveFor(time, long);
        expect(requests, 3);
        container.dispose();
      });
    });

    test('nach einem kurzen Blick woandershin nicht', () {
      fakeAsync((FakeAsync time) {
        show(coins, time);
        leaveFor(time, briefly);
        leaveFor(time, briefly);
        expect(requests, 1);
        expect(probes, 0);
        container.dispose();
      });
    });

    test('auch, wenn inzwischen jemand die Uhr zurückgestellt hat', () {
      fakeAsync((FakeAsync time) {
        show(coins, time);
        lifecycle(AppLifecycleState.paused);
        now = now.subtract(const Duration(days: 1));
        lifecycle(AppLifecycleState.resumed);
        time.elapse(Duration.zero);
        expect(requests, 2);
        container.dispose();
      });
    });

    test(
      'ohne Netz bleibt der alte Stand ohne Fehler, dann kommt der neue',
      () {
        fakeAsync((FakeAsync time) {
          final shown = show(coins, time);
          online = false;
          leaveFor(time, long);
          pass(time, const Duration(minutes: 2));
          expect(requests, 1);
          expect(shown.read().hasError, isFalse);
          expect(shown.read().value, 1);

          online = true;
          pass(time, LoadRecovery.longestPauseOffline);
          expect(shown.read().value, 2);
          container.dispose();
        });
      },
    );

    test('fragt niemand nach dem, was keiner mehr ansieht', () {
      fakeAsync((FakeAsync time) {
        show(coins, time).close();
        time.elapse(Duration.zero);
        leaveFor(time, long);
        expect(requests, 1);
        expect(probes, 0);
        container.dispose();
      });
    });
  });

  group('solange eine Buchung unterwegs ist', () {
    test('wartet das Neuladen und kommt gleich danach', () {
      fakeAsync((FakeAsync time) {
        final shown = show(coins, time);
        final Completer<void> booking = Completer<void>();
        lifecycle(AppLifecycleState.paused);
        pass(time, long);
        container.read(loadRecoveryProvider).holdDuring(booking.future);
        lifecycle(AppLifecycleState.resumed);
        pass(time, const Duration(seconds: 14));
        expect(requests, 1);
        expect(probes, 0);

        booking.complete();
        pass(time, LoadRecovery.firstPause);
        expect(requests, 2);
        expect(shown.read().value, 2);
        container.dispose();
      });
    });

    test('auch wenn die Buchung scheitert', () {
      fakeAsync((FakeAsync time) {
        show(coins, time);
        final Completer<void> booking = Completer<void>();
        container.read(loadRecoveryProvider).holdDuring(booking.future);
        // Den Fehler behandelt, wer gebucht hat.
        booking.future.ignore();
        leaveFor(time, long);
        booking.completeError(const _NoAnswer());
        pass(time, LoadRecovery.firstPause);
        expect(requests, 2);
        container.dispose();
      });
    });

    test('lädt Gescheitertes trotzdem nach', () {
      fakeAsync((FakeAsync time) {
        online = false;
        final shown = show(coins, time);
        container
            .read(loadRecoveryProvider)
            .holdDuring(Completer<void>().future);
        online = true;
        pass(time, LoadRecovery.longestPauseOffline);
        expect(shown.read().value, 2);
        container.dispose();
      });
    });
  });

  group('zu einer Uhrzeit', () {
    test('lädt es neu, während die App offen ist', () {
      fakeAsync((FakeAsync time) {
        due = start.add(const Duration(hours: 1));
        final shown = show(today, time);
        due = null;
        pass(time, const Duration(minutes: 59));
        expect(requests, 1);
        pass(time, const Duration(minutes: 2));
        expect(shown.read().value, 2);
        pass(time, const Duration(hours: 1));
        expect(requests, 2);
        container.dispose();
      });
    });

    test('im Hintergrund erst beim Zurückkommen, auch nach kurzer Pause', () {
      fakeAsync((FakeAsync time) {
        due = start.add(const Duration(minutes: 2));
        show(today, time);
        due = null;
        lifecycle(AppLifecycleState.paused);
        pass(time, briefly);
        expect(requests, 1);
        lifecycle(AppLifecycleState.resumed);
        time.elapse(Duration.zero);
        expect(requests, 2);
        container.dispose();
      });
    });

    test('davor bringt auch eine lange Pause keine Anfrage', () {
      fakeAsync((FakeAsync time) {
        due = start.add(const Duration(hours: 8));
        show(today, time);
        leaveFor(time, long);
        expect(requests, 1);
        expect(probes, 0);
        container.dispose();
      });
    });
  });
}

final class _NoAnswer implements Exception {
  const _NoAnswer();
}
