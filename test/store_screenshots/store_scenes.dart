/// Welche Bildschirme in den Stores stehen und wie man sie öffnet (P87).
///
/// Jede Szene ist die echte App mit dem Spielstand aus `store_fixture.dart`.
/// Hier wird nur navigiert, nichts nachgebaut.
library;

import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_story.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_section.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'store_feature_graphic.dart';
import 'store_fixture.dart';
import 'store_stories.dart';

/// Die Szenen in der Reihenfolge, in der sie im Store stehen.
///
/// [fileName] ist der Dateiname ohne Endung. Die Zahl vorn hält die
/// Reihenfolge beim Hochladen.
enum StoreScene {
  /// Die Karte mit Ballons und Spielfigur. Braucht ein Gerät: die Karte ist
  /// eine native Ansicht.
  map('01-karte', StoreStandpoint.oldTown),

  /// Eine Geschichte, vor der man gerade steht.
  story('02-geschichte', StoreStandpoint.pinakothek),

  /// Das Reisebuch.
  travelBook('03-reisebuch', StoreStandpoint.oldTown),

  /// Ein Rätsel.
  puzzle('04-raetsel', StoreStandpoint.oldTown),

  /// Die Schnitzeljagd vor dem Start.
  hunt('05-schnitzeljagd', StoreStandpoint.oldTown),

  /// Die Geschichte des Tages, schon beantwortet.
  daily('06-tagesgeschichte', StoreStandpoint.oldTown),

  /// Die erste Karte des Stadt-Intros, mit Foto und Bildnachweis.
  cityIntro('07-stadt', StoreStandpoint.oldTown),

  /// Die Rangliste im Profil, aufgeklappt.
  ranking('08-rangliste', StoreStandpoint.oldTown),

  /// Die Feature-Grafik von Google Play, kein Bildschirm der App.
  featureGraphic('feature-grafik', StoreStandpoint.oldTown);

  const StoreScene(this.fileName, this.standpoint);

  /// Dateiname ohne Endung.
  final String fileName;

  /// Wo die Figur steht.
  final StoreStandpoint standpoint;

  /// Die Bildschirmfotos, ohne die Feature-Grafik.
  static List<StoreScene> get screens => <StoreScene>[
    for (final StoreScene scene in values)
      if (scene != featureGraphic) scene,
  ];
}

/// Die App in einer Szene.
///
/// [safeArea] ersetzt die Ränder des Geräts, auf dem die Bilder entstehen, durch
/// die des Geräts, für das sie gedacht sind.
class StoreSceneApp extends StatelessWidget {
  /// Erzeugt die App für [scene] in [language].
  const StoreSceneApp({
    required this.scene,
    required this.language,
    required this.safeArea,
    super.key,
  });

  /// Welcher Bildschirm.
  final StoreScene scene;

  /// In welcher Sprache.
  final AppLanguage language;

  /// Der Rand oben und unten, der frei bleibt.
  final EdgeInsets safeArea;

  @override
  Widget build(BuildContext context) {
    if (scene == StoreScene.featureGraphic) {
      return StoreFeatureGraphic(language: language);
    }
    final MediaQueryData device = MediaQuery.of(context);
    return MediaQuery(
      data: device.copyWith(padding: safeArea, viewPadding: safeArea),
      child: ProviderScope(
        overrides: [
          ...storeOverrides(language: language, standpoint: scene.standpoint),
          // P157: nur diese zwei Bilder zeigen „Spielen“, die übrigen sehen
          // aus wie die ausgelieferte App.
          if (scene == StoreScene.puzzle || scene == StoreScene.hunt)
            newFeaturesProvider.overrideWithValue(const <NewFeature>{
              NewFeature.play,
            }),
        ],
        child: const FactApp(),
      ),
    );
  }
}

/// Öffnet [scene] in der laufenden App unter [root].
///
/// Einmal aufrufen, nachdem die App das erste Mal gezeichnet ist.
Future<void> openStoreScene(BuildContext root, StoreScene scene) async {
  if (scene == StoreScene.featureGraphic || scene == StoreScene.map) {
    return;
  }
  final BuildContext app = elementOfType<FactApp>(root)!;
  final router = ProviderScope.containerOf(
    app,
    listen: false,
  ).read(appRouterProvider);
  switch (scene) {
    case StoreScene.map:
    case StoreScene.featureGraphic:
      return;
    case StoreScene.story:
      router.go(FactRoute(factId: storyFactId.value).location);
    case StoreScene.travelBook:
      router.go(const CollectionRoute().location);
    case StoreScene.puzzle:
      router.go(
        FactPuzzleRoute(
          factId: puzzleFactId.value,
          puzzleId: storePuzzleId,
        ).location,
      );
    case StoreScene.hunt:
      router.go(const ChallengesRoute().location);
    case StoreScene.daily:
      router.go(const DailyRoute().location);
    case StoreScene.cityIntro:
      unawaited(
        showCityIntro(
          router.routerDelegate.navigatorKey.currentContext!,
          storeCity,
        ),
      );
    case StoreScene.ranking:
      router.go(const ProfileRoute().location);
  }
}

/// Bringt die offene Szene in den Zustand, den das Bild zeigt.
///
/// Mit echten Tipps und echtem Scrollen, nichts wird von außen gesetzt.
Future<void> settleStoreScene(
  BuildContext root,
  StoreScene scene,
  AppLanguage language,
) async {
  switch (scene) {
    case StoreScene.story:
      // Titel nach oben, damit der Text über dem Sammelknopf Platz hat.
      final String title = storeStories
          .firstWhere((story) => story.id == storyFactId)
          .contentFor(language.code)
          .title!;
      await Scrollable.ensureVisible(
        elementWhere(
          root,
          (Widget widget) => widget is Text && widget.data == title,
        )!,
        alignment: 0.1,
      );
    case StoreScene.daily:
      _tap(
        elementWhere(
          root,
          (Widget widget) => widget.key == DailyPage.choiceKey('yes'),
        )!,
      );
    case StoreScene.ranking:
      final Element section = elementWhere(
        root,
        (Widget widget) =>
            widget is ProfileSection && widget.icon == AppSymbols.trophy,
      )!;
      await Scrollable.ensureVisible(section, alignment: 0.3);
      _tap(section);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await Scrollable.ensureVisible(section, alignment: 0.03);
    case StoreScene.map:
    case StoreScene.travelBook:
    case StoreScene.puzzle:
    case StoreScene.hunt:
    case StoreScene.cityIntro:
    case StoreScene.featureGraphic:
      return;
  }
}

/// Tippt auf die Mitte von [target], wie ein Finger.
void _tap(Element target) {
  final RenderBox box = target.renderObject! as RenderBox;
  final Offset position = box.localToGlobal(box.size.center(Offset.zero));
  final int viewId = View.of(target).viewId;
  GestureBinding.instance
    ..handlePointerEvent(
      PointerDownEvent(pointer: 1, position: position, viewId: viewId),
    )
    ..handlePointerEvent(
      PointerUpEvent(pointer: 1, position: position, viewId: viewId),
    );
}

/// Das erste Element unter [root], dessen Widget ein [T] ist.
Element? elementOfType<T extends Widget>(BuildContext root) =>
    elementWhere(root, (Widget widget) => widget is T);

/// Das erste Element unter [root], dessen Widget [matches] erfüllt.
Element? elementWhere(BuildContext root, bool Function(Widget) matches) {
  Element? found;
  void visit(Element element) {
    if (found != null) {
      return;
    }
    if (matches(element.widget)) {
      found = element;
      return;
    }
    element.visitChildren(visit);
  }

  (root as Element).visitChildren(visit);
  return found;
}
