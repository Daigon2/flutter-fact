import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/medal_rank_up.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_up_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';

class _Medals extends MedalRankUpNotifier {
  @override
  List<MedalRankUp> build() => const <MedalRankUp>[
    MedalRankUp(
      kind: MedalRankUpKind.medal,
      key: 'collector',
      tier: MedalTier.bronze,
    ),
  ];
}

class _Queue extends LevelUpNoticeNotifier {
  _Queue(this._initial);

  final List<LevelUpNotice> _initial;

  @override
  List<LevelUpNotice> build() => _initial;
}

/// Der Hinweis beim Level-Aufstieg (P44b): einer je Level, nach den
/// Medaillen.
void main() {
  setUpAll(loadAppFonts);

  Future<ProviderContainer> pump(
    WidgetTester tester,
    List<LevelUpNotice> queue, {
    AppLanguage language = AppLanguage.de,
    bool medalShowing = false,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        if (medalShowing) medalRankUpProvider.overrideWith(_Medals.new),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        levelUpNoticeProvider.overrideWith(() => _Queue(queue)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Stack(children: <Widget>[LevelUpToast()]),
        ),
      ),
    );
    await tester.pump();
    return container;
  }

  testWidgets('jedes Level einzeln, mit seinen Münzen', (tester) async {
    await pump(tester, const <LevelUpNotice>[
      LevelUpNotice(level: 2, coins: 50),
      LevelUpNotice(level: 3, coins: 100),
    ]);
    expect(find.text('LEVEL 2 ERREICHT'), findsOneWidget);
    expect(find.text('Neugieriger · +50 Coins'), findsOneWidget);

    await tester.pump(LevelUpToast.visibleFor);
    await tester.pump();
    expect(find.text('LEVEL 3 ERREICHT'), findsOneWidget);
    expect(find.text('Entdecker · +100 Coins'), findsOneWidget);

    await tester.pump(LevelUpToast.visibleFor);
    await tester.pump();
    expect(find.textContaining('ERREICHT'), findsNothing);
  });

  testWidgets('ohne Münzen kein „+0“', (tester) async {
    await pump(tester, const <LevelUpNotice>[
      LevelUpNotice(level: 2, coins: 0),
    ]);
    expect(find.text('Neugieriger'), findsOneWidget);
    expect(find.textContaining('+'), findsNothing);
    await tester.pump(LevelUpToast.visibleFor);
  });

  testWidgets('wartet, solange ein Medaillen-Hinweis steht', (tester) async {
    final ProviderContainer container = await pump(
      tester,
      const <LevelUpNotice>[LevelUpNotice(level: 2, coins: 50)],
      medalShowing: true,
    );
    expect(find.text('LEVEL 2 ERREICHT'), findsNothing);
    await tester.pump(LevelUpToast.visibleFor * 2);
    expect(container.read(levelUpNoticeProvider), hasLength(1));

    container.read(medalRankUpProvider.notifier).dismiss();
    await tester.pump();
    expect(find.text('LEVEL 2 ERREICHT'), findsOneWidget);
    await tester.pump(LevelUpToast.visibleFor);
  });

  testWidgets('auf Englisch', (tester) async {
    await pump(tester, const <LevelUpNotice>[
      LevelUpNotice(level: 2, coins: 50),
    ], language: AppLanguage.en);
    expect(find.text('Curious · +50 coins'), findsOneWidget);
    await tester.pump(LevelUpToast.visibleFor);
  });
}
