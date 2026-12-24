// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket nur für einen Test.
// ignore_for_file: depend_on_referenced_packages

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was beim Laden scheiterte, kommt von selbst nach (E-553).
void main() {
  late bool online;
  late bool serverWorks;
  late int probes;
  late Map<String, int> requests;
  late ProviderContainer container;

  Future<String> ask(String what) async {
    requests[what] = (requests[what] ?? 0) + 1;
    if (!online || !serverWorks) {
      throw const _NoAnswer();
    }
    return '$what ist da';
  }

  final account = NotifierProvider<_Account, String?>(_Account.new);
  final stories = FutureProvider<String>(
    (ref) => loadWithRecovery(ref, () => ask('Geschichten')),
    retry: leaveToLoadRecovery,
  );
  final cities = FutureProvider<String>(
    (ref) => loadWithRecovery(ref, () => ask('Städte')),
    retry: leaveToLoadRecovery,
  );
  final profile = FutureProvider.autoDispose<String>((ref) {
    final String who = ref.watch(account) ?? 'Gast';
    return loadWithRecovery(ref, () => ask('Profil $who'));
  }, retry: leaveToLoadRecovery);
  final broken = FutureProvider<String>(
    (ref) => loadWithRecovery(ref, () async {
      requests['defekt'] = (requests['defekt'] ?? 0) + 1;
      throw StateError('Programmfehler');
    }),
    retry: leaveToLoadRecovery,
  );

  final partly = FutureProvider<void>(
    (ref) => loadWithRecovery(ref, () async {
      final void Function() finishLater = reloadLater(ref);
      await ask('Abgleich');
      finishLater();
    }),
    retry: leaveToLoadRecovery,
  );

  setUp(() {
    online = true;
    serverWorks = true;
    probes = 0;
    requests = <String, int>{};
    container = ProviderContainer(
      overrides: [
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

  test('nach vier Minuten ohne Netz lädt alles von selbst nach', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container
        ..listen(stories, (_, _) {})
        ..listen(cities, (_, _) {});
      time.elapse(const Duration(minutes: 4));
      expect(container.read(stories).hasError, isTrue);
      expect(requests, <String, int>{'Geschichten': 1, 'Städte': 1});

      online = true;
      time.elapse(LoadRecovery.longestPauseOffline);

      expect(container.read(stories).value, 'Geschichten ist da');
      expect(container.read(cities).value, 'Städte ist da');
      expect(requests, <String, int>{'Geschichten': 2, 'Städte': 2});
      container.dispose();
    });
  });

  test('ohne Netz geht keine Anfrage hinaus, nur die seltene Probe', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container.listen(stories, (_, _) {});
      time.elapse(const Duration(minutes: 10));

      expect(requests['Geschichten'], 1);
      expect(probes, lessThanOrEqualTo(34));
      container.dispose();
    });
  });

  test('ist nichts mehr offen, fragt niemand mehr', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container.listen(stories, (_, _) {});
      time.elapse(const Duration(seconds: 1));
      online = true;
      time.elapse(const Duration(minutes: 1));
      final int until = probes;
      time.elapse(const Duration(hours: 1));

      expect(probes, until);
      expect(requests['Geschichten'], 2);
      expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
      container.dispose();
    });
  });

  test('Signal, aber der Server antwortet nicht: die Pausen wachsen', () {
    fakeAsync((FakeAsync time) {
      serverWorks = false;
      container.listen(stories, (_, _) {});
      time.elapse(const Duration(minutes: 10));

      // Riverpod allein kam in 38 Sekunden auf elf Anfragen.
      expect(requests['Geschichten'], inInclusiveRange(10, 16));

      serverWorks = true;
      time.elapse(LoadRecovery.longestPauseOnline);
      expect(container.read(stories).value, 'Geschichten ist da');
      container.dispose();
    });
  });

  test('flackert das Netz, gibt es keinen Sturm', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container
        ..listen(stories, (_, _) {})
        ..listen(cities, (_, _) {});
      serverWorks = false;
      for (int i = 0; i < 120; i++) {
        online = i.isEven;
        time.elapse(const Duration(seconds: 1));
      }

      expect(requests['Geschichten'], lessThanOrEqualTo(9));
      expect(requests['Städte'], lessThanOrEqualTo(9));
      container.dispose();
    });
  });

  test('im Hintergrund ruht alles, beim Zurückkommen geht es sofort', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container.listen(stories, (_, _) {});
      time.elapse(const Duration(minutes: 1));
      lifecycle(AppLifecycleState.paused);
      final int before = probes;
      time.elapse(const Duration(hours: 2));
      expect(probes, before);

      online = true;
      time.elapse(const Duration(hours: 1));
      expect(container.read(stories).hasError, isTrue);

      lifecycle(AppLifecycleState.resumed);
      time.elapse(Duration.zero);
      expect(container.read(stories).value, 'Geschichten ist da');
      container.dispose();
    });
  });

  test('kommt eins durch, folgen die anderen gleich', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container.listen(stories, (_, _) {});
      // Lange genug, dass die Pause ihre volle Länge hat.
      time.elapse(const Duration(minutes: 5));
      online = true;
      // Jemand öffnet die Städteliste, und die kommt an.
      container.listen(cities, (_, _) {});
      time.elapse(LoadRecovery.firstPause);

      expect(container.read(stories).value, 'Geschichten ist da');
      container.dispose();
    });
  });

  test('ein Knopf holt alles, was fehlt, ohne vorher zu fragen', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container
        ..listen(stories, (_, _) {})
        ..listen(cities, (_, _) {});
      time.elapse(const Duration(seconds: 1));
      online = true;
      container.read(loadRecoveryProvider).retryNow();
      time.elapse(Duration.zero);

      expect(probes, 0);
      expect(container.read(stories).value, 'Geschichten ist da');
      expect(container.read(cities).value, 'Städte ist da');
      container.dispose();
    });
  });

  test('nach einem Kontowechsel lädt nur noch das neue Konto', () {
    fakeAsync((FakeAsync time) {
      online = false;
      container.read(account.notifier).signIn('A');
      container.listen(profile, (_, _) {});
      time.elapse(const Duration(seconds: 1));
      container.read(account.notifier).signIn('B');
      time.elapse(const Duration(seconds: 1));
      online = true;
      time.elapse(const Duration(minutes: 1));

      expect(container.read(profile).value, 'Profil B ist da');
      expect(requests['Profil A'], 1);
      container.dispose();
    });
  });

  test('was niemand mehr ansieht, wird vergessen', () {
    fakeAsync((FakeAsync time) {
      online = false;
      final sub = container.listen(profile, (_, _) {});
      time.elapse(const Duration(seconds: 1));
      sub.close();
      time.elapse(const Duration(minutes: 1));
      final int before = probes;
      time.elapse(const Duration(minutes: 5));

      expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
      expect(probes, before);
      container.dispose();
    });
  });

  test('ein Rest, der nie durchgeht, wird höchstens einmal je Minute '
      'versucht', () {
    fakeAsync((FakeAsync time) {
      container.listen(partly, (_, _) {});
      time.elapse(const Duration(hours: 1));

      expect(requests['Abgleich'], lessThan(70));
      container.dispose();
    });
  });

  test('„Nochmal versuchen“ lädt auch, was nicht an der Verbindung lag', () {
    fakeAsync((FakeAsync time) {
      container.listen(broken, (_, _) {}, onError: (_, _) {});
      time.elapse(const Duration(seconds: 1));
      container.read(loadRecoveryProvider).retryNow(also: broken);
      time.elapse(const Duration(seconds: 1));

      expect(requests['defekt'], 2);
      container.dispose();
    });
  });

  test('ohne Zuhörer ruht alles, mit dem nächsten geht es weiter', () {
    fakeAsync((FakeAsync time) {
      online = false;
      final ProviderContainer quiet = ProviderContainer(
        overrides: [
          loadRecoveryProbeProvider.overrideWithValue(() async {
            probes++;
            return online;
          }),
        ],
      );
      final root = quiet.listen(loadRecoveryProvider, (_, _) {});
      quiet.listen(stories, (_, _) {});
      time.elapse(const Duration(seconds: 1));
      root.close();
      expect(time.pendingTimers, isEmpty);

      online = true;
      quiet.listen(loadRecoveryProvider, (_, _) {});
      time.elapse(LoadRecovery.longestPauseOffline);
      expect(quiet.read(stories).value, 'Geschichten ist da');
      quiet.dispose();
      container.dispose();
    });
  });

  test('ein Programmfehler wird nicht wiederholt', () {
    fakeAsync((FakeAsync time) {
      container.listen(broken, (_, _) {}, onError: (_, _) {});
      time.elapse(const Duration(minutes: 5));

      expect(requests['defekt'], 1);
      expect(probes, 0);
      container.dispose();
    });
  });

  test('auch etwas ohne Provider kann warten und wird einmal geholt', () {
    fakeAsync((FakeAsync time) {
      online = false;
      int sent = 0;
      container.read(loadRecoveryProvider)
        ..waitFor('Funde', () => sent++)
        ..waitFor('Funde', () => sent++);
      time.elapse(const Duration(minutes: 1));
      expect(sent, 0);

      online = true;
      time.elapse(LoadRecovery.longestPauseOffline);
      expect(sent, 1);
      container.dispose();
    });
  });
}

final class _NoAnswer implements Exception {
  const _NoAnswer();
}

class _Account extends Notifier<String?> {
  @override
  String? build() => null;

  void signIn(String? who) => state = who;
}
