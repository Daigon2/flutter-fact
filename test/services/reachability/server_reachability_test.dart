// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket nur für einen Test.
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:io';

import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:fact_app/services/reachability/socket_server_probe.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ob der Server gerade zu erreichen ist (P117, E-336).
void main() {
  late List<bool> answers;
  late int asked;

  setUp(() {
    answers = <bool>[];
    asked = 0;
  });

  ProviderContainer scope() {
    final container = ProviderContainer(
      overrides: [
        serverProbeProvider.overrideWithValue(() async {
          asked++;
          return answers.isEmpty || answers.removeAt(0);
        }),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('ohne Antwort gilt er als erreichbar, danach die Antwort', () {
    fakeAsync((FakeAsync time) {
      answers.add(false);
      final sub = scope().listen(serverReachableProvider, (_, _) {});
      expect(sub.read(), isTrue);
      time.flushMicrotasks();
      expect(sub.read(), isFalse);
      sub.close();
    });
  });

  test('solange jemand zuhört, fragt er nach und merkt das Netz', () {
    fakeAsync((FakeAsync time) {
      answers.addAll(<bool>[false, false, true]);
      final sub = scope().listen(serverReachableProvider, (_, _) {});
      time.elapse(serverProbeInterval);
      expect(sub.read(), isFalse);
      time.elapse(serverProbeInterval);
      expect(sub.read(), isTrue);
      expect(asked, 3);
      sub.close();
    });
  });

  test('hört niemand zu, fragt er nicht, und der letzte Stand bleibt', () {
    fakeAsync((FakeAsync time) {
      answers.add(false);
      final container = scope();
      container.listen(serverReachableProvider, (_, _) {}).close();
      time.elapse(serverProbeInterval * 5);
      expect(asked, 1);
      expect(container.read(serverReachableProvider), isFalse);

      final again = container.listen(serverReachableProvider, (_, _) {});
      time.flushMicrotasks();
      expect(asked, greaterThan(1));
      expect(again.read(), isTrue);
      again.close();
    });
  });

  test('eine Probe, die hängt, bekommt keine zweite daneben', () {
    fakeAsync((FakeAsync time) {
      final Completer<bool> gate = Completer<bool>();
      final container = ProviderContainer(
        overrides: [
          serverProbeProvider.overrideWithValue(() {
            asked++;
            return gate.future;
          }),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(serverReachableProvider, (_, _) {});
      time.elapse(serverProbeInterval * 3);
      expect(asked, 1);
      sub.close();
    });
  });

  group('socketServerProbe', () {
    test(
      'ein lauschender Port ist erreichbar, ein geschlossener nicht',
      () async {
        final ServerSocket server = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        final Uri uri = Uri.parse('http://127.0.0.1:${server.port}');
        expect(await socketServerProbe(uri)(), isTrue);

        await server.close();
        expect(await socketServerProbe(uri)(), isFalse);
      },
    );

    test('ein unbekannter Name ist nicht erreichbar', () async {
      expect(
        await socketServerProbe(Uri.parse('https://nirgends.invalid'))(),
        isFalse,
      );
    });
  });
}
