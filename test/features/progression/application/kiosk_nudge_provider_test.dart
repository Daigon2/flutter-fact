import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/data/key_value_kiosk_nudge_store.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_nudge_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Hinweis auf den Kiosk, einmal je Konto (P131e).
void main() {
  late InMemoryKeyValueStore device;
  late String? account;
  late int coins;

  setUp(() {
    device = InMemoryKeyValueStore();
    account = 'a';
    coins = 100;
  });

  ProviderContainer container() {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        kioskNudgeStoreProvider.overrideWithValue(
          KeyValueKioskNudgeStore(device),
        ),
        progressionAccountProvider.overrideWith((ref) => account),
        knownProgressProvider.overrideWith(
          (ref) => ProgressSnapshot(coinBalance: coins, xp: 0, score: 0),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(kioskNudgeProvider, (_, _) {});
    return c;
  }

  test('ab 100 Coins, vorher nicht', () {
    coins = 99;
    expect(container().read(kioskNudgeProvider), isFalse);
    coins = 100;
    expect(container().read(kioskNudgeProvider), isTrue);
  });

  test('ein Gast bekommt ihn nie', () {
    account = null;
    expect(container().read(kioskNudgeProvider), isFalse);
  });

  test('gezeigt bleibt er stehen, auch wenn die Coins sinken, und kommt nach '
      'einem Neustart nicht wieder', () {
    final ProviderContainer c = container();
    c.read(kioskNudgeProvider.notifier).shown();
    expect(c.read(kioskNudgeProvider), isTrue);

    coins = 20;
    c.invalidate(knownProgressProvider);
    expect(c.read(kioskNudgeProvider), isTrue);

    coins = 200;
    expect(container().read(kioskNudgeProvider), isFalse);
  });

  test('noch nicht gesehen, kommt er nach einem Neustart', () {
    expect(container().read(kioskNudgeProvider), isTrue);
    expect(container().read(kioskNudgeProvider), isTrue);
  });

  test('geschlossen ist geschlossen, auch bei mehr Coins', () {
    final ProviderContainer c = container();
    c.read(kioskNudgeProvider.notifier).shown();
    c.read(kioskNudgeProvider.notifier).dismiss();
    coins = 300;
    c.invalidate(knownProgressProvider);
    expect(c.read(kioskNudgeProvider), isFalse);
  });

  test('wer den Kiosk selbst findet, braucht ihn nicht mehr', () {
    coins = 10;
    container().read(kioskNudgeProvider.notifier).dismiss();
    coins = 100;
    expect(container().read(kioskNudgeProvider), isFalse);
  });

  test('das nächste Konto am selben Gerät bekommt seinen eigenen', () {
    final ProviderContainer c = container();
    c.read(kioskNudgeProvider.notifier).shown();
    account = 'b';
    c.invalidate(progressionAccountProvider);
    expect(c.read(kioskNudgeProvider), isTrue);
    c.read(kioskNudgeProvider.notifier).dismiss();
    expect(c.read(kioskNudgeProvider), isFalse);
  });

  test('der Merkzettel im Speicher kennt nur seine Konten', () async {
    final KioskNudgeStore store = InMemoryKioskNudgeStore();
    await store.markShown('a');
    expect(store.wasShown('a'), isTrue);
    expect(store.wasShown('b'), isFalse);
  });
}
