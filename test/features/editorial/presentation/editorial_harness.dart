import 'dart:async';
import 'dart:ui' as ui;

import 'package:fact_app/app/editorial/editorial_composition.dart';
import 'package:fact_app/app/routing/swipe_back.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:fact_app/features/editorial/domain/story_work_store.dart';
import 'package:fact_app/features/editorial/presentation/pages/editorial_page.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_profile_card.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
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

  /// Mit eingeschalteten Fotos und [photos] am Server.
  EditorialApp.withPhotos(List<ReviewPhoto> photos, {List<OpenStory>? stories})
    : server = FakeEditorialServer(stories),
      hasPhotos = true {
    this.photos.photos = photos;
  }

  final FakeEditorialServer server;
  late final FakePhotoServer photos = FakePhotoServer(server, <ReviewPhoto>[]);
  final InMemoryPhotoWorkStore photoWorks = InMemoryPhotoWorkStore();
  bool hasPhotos = false;

  /// Ob die Datei des Fotos kaputt ist.
  bool isBroken = false;
  ui.Image? _picture;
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
              child: ListView(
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
              // Wie in der App (P169): mit Übergang und Zurückwischen.
              pageBuilder: (BuildContext context, GoRouterState state) =>
                  NormalPage(
                    key: state.pageKey,
                    isStill: false,
                    child: Builder(
                      builder: (BuildContext context) => EditorialPage(
                        parts: testParts,
                        onClose: () => context.pop(),
                        onSignIn: () => signIns++,
                      ),
                    ),
                  ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    if (hasPhotos) {
      await tester.runAsync(() async => _picture ??= await drawTestPhoto());
      addTearDown(_picture!.dispose);
    }
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        editorialRepositoryProvider.overrideWithValue(server),
        editorialAccountProvider.overrideWith((ref) => ref.watch(_session)),
        storyWorkStoreProvider.overrideWithValue(works),
        editorialPhotosAreOnProvider.overrideWithValue(hasPhotos),
        editorialPhotoRepositoryProvider.overrideWithValue(photos),
        photoWorkStoreProvider.overrideWithValue(photoWorks),
        photoDecoderProvider.overrideWithValue(
          (Uint8List bytes) async => isBroken
              ? throw const FormatException('kaputt')
              : _picture!.clone(),
        ),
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

/// Ein gemaltes Haus mit Uhr und davor ein Auto mit Kennzeichen, 4:3.
Future<ui.Image> drawTestPhoto() {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  Paint fill(int color) => Paint()..color = Color(color);
  final Canvas canvas = Canvas(recorder)
    ..scale(2)
    ..drawRect(const Rect.fromLTWH(0, 0, 800, 600), fill(0xFFA9C7DB))
    ..drawRect(const Rect.fromLTWH(0, 430, 800, 170), fill(0xFF8D8A86))
    ..drawRect(const Rect.fromLTWH(140, 110, 520, 330), fill(0xFFD9B48A))
    ..drawPath(
      Path()
        ..moveTo(110, 115)
        ..lineTo(400, 10)
        ..lineTo(690, 115)
        ..close(),
      fill(0xFF9A4B36),
    )
    ..drawRect(const Rect.fromLTWH(355, 300, 90, 140), fill(0xFF5B3A29));
  for (final double x in <double>[180, 270, 480, 570]) {
    canvas.drawRect(Rect.fromLTWH(x, 180, 56, 80), fill(0xFF44606F));
  }
  canvas
    ..drawCircle(const Offset(400, 190), 52, fill(0xFF5B3A29))
    ..drawCircle(const Offset(400, 190), 44, fill(0xFFF8F3E6))
    ..drawRect(const Rect.fromLTWH(397, 156, 6, 36), fill(0xFF2B2B2B))
    ..drawRect(const Rect.fromLTWH(376, 187, 26, 6), fill(0xFF2B2B2B))
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(520, 440, 230, 80),
        const Radius.circular(24),
      ),
      fill(0xFF2F5D8C),
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(560, 400, 140, 60),
        const Radius.circular(20),
      ),
      fill(0xFF3E6E9E),
    )
    ..drawCircle(const Offset(570, 522), 24, fill(0xFF222222))
    ..drawCircle(const Offset(702, 522), 24, fill(0xFF222222))
    ..drawRect(const Rect.fromLTWH(604, 486, 62, 16), fill(0xFFFFFFFF));
  return recorder.endRecording().toImage(1600, 1200);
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
