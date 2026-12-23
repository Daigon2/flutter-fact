import 'package:fact_app/app/creator/creator_account.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Name und Münzstand für den Creator, verdrahtet wie in `bootstrap()` (P111).
void main() {
  String? who = 'anna';
  late int progressLoads;

  ProviderContainer container() {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        creatorAccountProvider.overrideWith((ref) => who),
        creatorUsernameProvider.overrideWith(creatorUsernameOf),
        storyDecidedProvider.overrideWith(storyDecidedOf),
        ownUsernameProvider.overrideWith(
          (ref, String account) async => '${account}_9',
        ),
        progressProvider.overrideWith2(
          (String? account) =>
              _CountingProgress(account, () => progressLoads++),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    who = 'anna';
    progressLoads = 0;
  });

  test('der Name des angemeldeten Kontos, für den Gast keiner', () async {
    final ProviderContainer c = container();
    c.listen(creatorUsernameProvider, (_, _) {});
    expect(c.read(creatorUsernameProvider).hasValue, isFalse);
    await pumpEventQueue();
    expect(c.read(creatorUsernameProvider).value, 'anna_9');

    who = 'bert';
    c.invalidate(creatorAccountProvider);
    // Nie der Name des vorigen Kontos.
    expect(c.read(creatorUsernameProvider).value, isNull);
    await pumpEventQueue();
    expect(c.read(creatorUsernameProvider).value, 'bert_9');

    who = null;
    c.invalidate(creatorAccountProvider);
    expect(c.read(creatorUsernameProvider), const AsyncData<String?>(null));
  });

  test('nach einer Entscheidung liest die App den Münzstand neu', () async {
    final ProviderContainer c = container();
    c.listen(progressProvider('anna'), (_, _) {});
    await pumpEventQueue();
    expect(progressLoads, 1);
    c.read(storyDecidedProvider)('anna');
    await pumpEventQueue();
    expect(progressLoads, 2);
  });
}

class _CountingProgress extends ProgressNotifier {
  _CountingProgress(super.account, this.onLoad);

  final void Function() onLoad;

  @override
  Future<ProgressSnapshot> build() async {
    onLoad();
    return ProgressSnapshot.zero;
  }
}
