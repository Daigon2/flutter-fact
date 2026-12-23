/// Ein Bildrätsel in einer App, so weit es sie braucht (F4, F5).
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'fake_then_and_now.dart';
import 'picture_puzzle_server.dart';

/// Startet die App neu mit dem Rätsel `p1` von [server], oder mit [body].
Future<PictureServer> pumpPicturePuzzle(
  WidgetTester tester, {
  required PicturePuzzleServer server,
  String? account = 'anna',
  Widget? body,
  bool switchedOn = true,
  AppLanguage language = AppLanguage.de,
  ThemeData? theme,
  Size size = const Size(390, 844),
  double textScale = 1,
  Set<String> failing = const <String>{},
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();
  final PictureServer pictures = await PictureServer.start(tester);
  pictures.failing.addAll(failing);
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body:
              body ??
              PuzzleView(
                factId: 7,
                puzzleId: 'p1',
                number: 1,
                onClose: () {},
                onSignIn: () {},
                outcome: (_, {required bool solved}) =>
                    Text(solved ? 'Ausgang: gelöst' : 'Ausgang: gesperrt'),
              ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      // Ein neuer Aufruf ist ein neuer Start der App.
      key: UniqueKey(),
      overrides: [
        puzzleRepositoryProvider.overrideWithValue(server),
        if (switchedOn)
          picturePuzzleRepositoryProvider.overrideWithValue(server),
        progressRepositoryProvider.overrideWithValue(const _Progress()),
        progressionAccountProvider.overrideWith((ref) => account),
        puzzleClockProvider.overrideWithValue(() => server.now),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
      ],
      child: Consumer(
        builder: (BuildContext context, WidgetRef ref, Widget? child) {
          // Wie `lib/app/app.dart`: der Stand des Servers nach dem Start.
          ref.listen(puzzleProgressSyncProvider, (_, _) {});
          return child!;
        },
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: router,
        ),
      ),
    ),
  );
  await settlePictures(tester);
  return pictures;
}

class _Progress implements ProgressRepository {
  const _Progress();

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 0, xp: 0, score: 0);
}
