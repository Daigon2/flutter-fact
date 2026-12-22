import 'package:fact_app/app/puzzles/fact_puzzle_page.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/challenges/presentation/pages/challenges_page.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_story.dart';
import 'package:fact_app/features/collection/presentation/pages/collection_page.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/progression/presentation/widgets/leaderboard_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/store_screenshots.dart';
import '../support/accessibility.dart';
import '../support/app_fonts.dart';
import 'store_feature_graphic.dart';
import 'store_scenes.dart';
import 'store_stories.dart';

/// Der schnelle Wächter der Store-Bilder (P87).
///
/// Die Bilder selbst entstehen am Emulator, siehe
/// `docs/rebuild/p87-screenshots.md`. Hier wird geprüft, dass jede Szene sich
/// in beiden Sprachen und beiden Größen öffnen lässt und nichts überläuft. Ein
/// Überlauf ist in `flutter test` von selbst ein Fehler.
void main() {
  setUpAll(loadAppFonts);

  const Map<StoreScene, Type> pages = <StoreScene, Type>{
    StoreScene.map: MapPage,
    StoreScene.story: FactPage,
    StoreScene.travelBook: CollectionPage,
    StoreScene.puzzle: FactPuzzlePage,
    StoreScene.hunt: ChallengesPage,
    StoreScene.daily: DailyPage,
    StoreScene.cityIntro: CityIntroStory,
    StoreScene.ranking: LeaderboardSection,
    StoreScene.featureGraphic: StoreFeatureGraphic,
  };

  for (final StoreTarget target in StoreTarget.values) {
    for (final AppLanguage language in <AppLanguage>[
      AppLanguage.de,
      AppLanguage.en,
    ]) {
      for (final StoreScene scene in StoreScene.values) {
        testWidgets(
          '${target.folder} ${language.name} ${scene.fileName} öffnet sich '
          'ohne Überlauf',
          (WidgetTester tester) async {
            holdPlatformViews(tester);
            tester.view.physicalSize = Size(
              target.width.toDouble(),
              target.height.toDouble(),
            );
            tester.view.devicePixelRatio = target.density / 160;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(
              StoreSceneApp(
                scene: scene,
                language: language,
                safeArea: EdgeInsets.only(
                  top: target.top.toDouble(),
                  bottom: target.bottom.toDouble(),
                ),
              ),
            );
            await _advance(tester);
            await openStoreScene(tester.binding.rootElement!, scene);
            await _advance(tester);
            final Future<void> settled = settleStoreScene(
              tester.binding.rootElement!,
              scene,
              language,
            );
            await _advance(tester);
            await settled;

            expect(find.byType(pages[scene]!), findsOneWidget);

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 1));
          },
        );
      }
    }
  }

  test('das Werkzeug kennt dieselben Szenen in derselben Reihenfolge', () {
    expect(
      StoreScene.screens.map((StoreScene scene) => scene.fileName),
      storeSceneNames,
    );
    expect(StoreScene.featureGraphic.fileName, storeFeatureGraphicName);
  });

  test('jede Geschichte ist in beiden Sprachen vollständig', () {
    for (final Fact story in storeStories) {
      final FactText german = story.content;
      final FactText english = story.translations['en']!;
      for (final FactText text in <FactText>[german, english]) {
        final String reason = 'Geschichte ${story.id.value}';
        expect(text.title, isNotEmpty, reason: reason);
        expect(text.body, isNotEmpty, reason: reason);
        expect(text.place, isNotEmpty, reason: reason);
        expect(text.hook, isNotEmpty, reason: reason);
        expect(text.source, contains('·'), reason: '$reason: zwei Quellen');
      }
      expect(english.body, isNot(german.body));
    }
  });

  test('Rätsel und Tagesfrage gibt es in beiden Sprachen', () {
    expect(storePuzzle('en').question, isNot(storePuzzle('de').question));
    final DailyQuestion german = storeDailyQuestion('de');
    final DailyQuestion english = storeDailyQuestion('en');
    expect(english.question, isNot(german.question));
    expect(english.choices.length, german.choices.length);
    expect(storeDailyReveal('en').body, isNot(storeDailyReveal('de').body));
  });
}

/// Lässt Abrufe und Übergänge zu Ende laufen, ohne auf Stillstand zu warten:
/// auf der Karte bewegt sich immer etwas.
Future<void> _advance(WidgetTester tester) async {
  for (int frame = 0; frame < 20; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
