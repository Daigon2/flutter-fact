import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der zweite Satz nennt die richtige Ursache (E-681).
void main() {
  const String key = 'library.loadFailed';

  Future<String> textWhen(
    Future<bool> reachable, {
    AppLanguage language = AppLanguage.de,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        loadRecoveryProbeProvider.overrideWithValue(() => reachable),
        appStringsProvider.overrideWithValue(AppStrings.of(language)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(failedTextProvider(key), (_, _) {});
    await pumpEventQueue();
    return container.read(failedTextProvider(key));
  }

  test('ist der Server nicht zu erreichen, geht es um das Netz', () async {
    expect(
      await textWhen(Future<bool>.value(false)),
      'Deine Geschichten ließen sich nicht laden. Hast du gerade Netz?',
    );
    expect(
      await textWhen(Future<bool>.value(false), language: AppLanguage.en),
      'Your stories couldn’t be loaded. Are you online?',
    );
  });

  test('antwortet er, liegt es nicht am Netz', () async {
    expect(
      await textWhen(Future<bool>.value(true)),
      'Deine Geschichten ließen sich nicht laden. '
      'Das liegt an uns, nicht an deinem Netz.',
    );
    expect(
      await textWhen(Future<bool>.value(true), language: AppLanguage.en),
      'Your stories couldn’t be loaded. '
      'That’s on our side, not your connection.',
    );
  });

  test('solange das niemand weiß, steht keine Vermutung da', () async {
    expect(
      await textWhen(Completer<bool>().future),
      'Deine Geschichten ließen sich nicht laden.',
    );
  });

  test('kein Satz dazu fragt selbst schon nach dem Netz', () {
    for (final AppLanguage language in AppLanguage.values) {
      for (final String key in failedTextKeys) {
        expect(
          AppStrings.of(language).text(key),
          isNot(matches(RegExp('Netz|Verbindung|online|connection'))),
          reason: '$key, ${language.code}',
        );
      }
    }
  });
}
