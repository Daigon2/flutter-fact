import 'dart:async';

import 'package:fact_app/app/editorial/editorial_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_work_store.dart';
import 'package:fact_app/features/editorial/presentation/pages/editorial_page.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_profile_card.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../editorial_fixtures.dart';

/// Die Seite in einer kleinen App, vor einem Profil.
class EditorialApp {
  EditorialApp([List<OpenStory>? stories])
    : server = FakeEditorialServer(stories);

  final FakeEditorialServer server;
  final InMemoryStoryWorkStore works = InMemoryStoryWorkStore();
  String? account = 'anna';
  AppLanguage language = AppLanguage.de;
  bool isDark = false;
  bool hasScreenReader = false;
  String clipboard = '';
  int signIns = 0;
  late ProviderContainer container;
  late final NotifierProvider<_Session, String?> _session =
      NotifierProvider<_Session, String?>(() => _Session(account));

  ProviderOrFamily get openStories => openStoriesProvider;

  void signIn(String? account) =>
      container.read(_session.notifier).become(account);

  /// Öffnet die Seite wie im echten Ablauf: aus dem Profil.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool opens = true,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (hasScreenReader) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard =
              (call.arguments as Map<Object?, Object?>)['text']! as String;
        }
        return call.method == 'Clipboard.getData'
            ? <String, Object?>{'text': clipboard}
            : null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: SafeArea(
              child: Column(
                children: <Widget>[
                  const Text('PROFIL'),
                  EditorialProfileCard(
                    onOpen: () => unawaited(
                      GoRouter.of(context).push<void>('/editorial'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          routes: <RouteBase>[
            GoRoute(
              path: 'editorial',
              builder: (BuildContext context, _) => EditorialPage(
                parts: testParts,
                onClose: () => context.pop(),
                onSignIn: () => signIns++,
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        editorialRepositoryProvider.overrideWithValue(server),
        editorialAccountProvider.overrideWith((ref) => ref.watch(_session)),
        storyWorkStoreProvider.overrideWithValue(works),
        editorialClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 24, 12),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: isDark ? FactTheme.dark() : FactTheme.light(),
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          locale: Locale(language.code),
          supportedLocales: const <Locale>[Locale('de'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (opens) {
      unawaited(router.push<void>('/editorial'));
      await tester.pumpAndSettle();
    }
  }
}

/// Zeichen und Vorschau wie in der App, statt der Karte eine Fläche.
final EditorialParts testParts = EditorialParts(
  map: (double latitude, double longitude) => const SizedBox(
    height: EditorialMap.height,
    child: ColoredBox(
      color: Color(0xFFDDE3D5),
      child: Icon(Icons.place, size: 40, color: Color(0xFFE8380D)),
    ),
  ),
  categoryBadge: (String? categoryId, double size) =>
      EditorialCategoryBadge(categoryId: categoryId, size: size),
  preview:
      (StoryText text, String source, String? categoryId, String? author) =>
          FactStoryPreview(
            title: text.title,
            body: text.body,
            source: source,
            categoryId: categoryId,
            author: author,
            balloon: CreatorBalloon(
              headSize: 84,
              category: categoryId == null
                  ? null
                  : FactCategory.ofId(categoryId),
              hasGround: false,
            ),
          ),
  nearbyStory: (int factId) => Text('NACHBAR $factId'),
);

class _Session extends Notifier<String?> {
  _Session(this._start);

  final String? _start;

  @override
  String? build() => _start;

  void become(String? account) => state = account;
}
