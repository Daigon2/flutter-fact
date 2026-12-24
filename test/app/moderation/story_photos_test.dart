import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/user_photo_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/repositories/user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_head.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/features/moderation/presentation/photo_report_button.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:fact_app/services/supabase/supabase_config.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/facts/fake_user_photo_repository.dart';
import '../../features/moderation/fake_moderation_repository.dart';
import '../../support/app_fonts.dart';

/// Das Nutzerfoto in der zusammengesetzten App (P127, F14): Schalter,
/// Verdrahtung und der ganze Weg vom Fähnchen bis zum verschwundenen Foto.
void main() {
  setUpAll(loadAppFonts);

  const FactId id = FactId(1);
  late ui.Image drawn;
  setUpAll(() async => drawn = await drawUserPhoto(width: 120, height: 90));

  group('Schalter', () {
    ProviderContainer container([Set<NewFeature>? on]) {
      final ProviderContainer c = ProviderContainer(
        overrides: [
          ...productionOverrides(
            preferences: InMemoryKeyValueStore(),
            passwordResetLinks: PasswordResetLinkInbox(),
          ),
          if (on != null) newFeaturesProvider.overrideWithValue(on),
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('ab Werk aus: kein Adapter', () {
      for (final ProviderContainer c in <ProviderContainer>[
        container(),
        container(<NewFeature>{
          for (final NewFeature feature in NewFeature.values)
            if (feature != NewFeature.creatorPhoto) feature,
        }),
      ]) {
        expect(c.read(userPhotosAreOnProvider), isFalse);
        expect(
          c.read(userPhotoRepositoryProvider),
          same(unavailableUserPhotoRepository),
        );
        expect(c.read(shownUserPhotoProvider(id)), isNull);
      }
    });

    test('mit dem Schalter der echte, und eine Meldung nimmt das Foto weg', () {
      final ProviderContainer c = container(<NewFeature>{
        NewFeature.creatorPhoto,
      });
      expect(c.read(userPhotosAreOnProvider), isTrue);
      expect(
        () => c.read(userPhotoRepositoryProvider),
        // Es scheitert erst am fehlenden Projekt, nicht am untätigen Standard.
        throwsA(
          isA<Object>().having(
            (Object error) => '$error',
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
      c.read(moderationPhotoGoneProvider)('p1');
      expect(c.read(hiddenUserPhotosProvider), <String>{'p1'});
    });
  });

  group('Auf der Seite', () {
    late FakeUserPhotoRepository photos;
    late FakeModerationRepository moderation;
    late ProviderContainer container;
    setUp(() {
      photos = FakeUserPhotoRepository();
      moderation = FakeModerationRepository();
    });

    Future<void> pump(
      WidgetTester tester, {
      bool isOn = true,
      bool isMine = false,
      bool signedIn = true,
    }) async {
      tester.view
        ..physicalSize = const Size(390, 844) * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      container = ProviderContainer(
        overrides: [
          userPhotosAreOnProvider.overrideWithValue(isOn),
          moderationPhotoGoneProvider.overrideWith(
            (ref) => ref.read(hiddenUserPhotosProvider.notifier).hide,
          ),
          userPhotoRepositoryProvider.overrideWithValue(photos),
          photoDecoderProvider.overrideWithValue(
            (Uint8List bytes) async => drawn.clone(),
          ),
          moderationRepositoryProvider.overrideWithValue(moderation),
          moderationSignedInProvider.overrideWithValue(signedIn),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          collectedFactsAccountProvider.overrideWithValue(
            signedIn ? 'user-a' : null,
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(const <FactId>[id]),
          ),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          factByIdProvider(id).overrideWith(
            (ref) => Fact(
              id: id,
              content: const FactText(
                title: 'Die Nachbarin',
                body: 'Sie wusste alles.',
              ),
              isUserCreated: true,
              isMine: isMine,
              mineFor: isMine ? 'user-a' : null,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: const FactRoute(factId: 1).build(context, state),
            ),
          ),
          GoRoute(path: '/login', builder: (_, _) => const Text('ANMELDUNG')),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: FactTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final Finder photo = find.byKey(FactStoryHead.photoKey);
    final Finder flag = find.byKey(PhotoReportButton.buttonKey);

    testWidgets('dringend gemeldet: das Foto ist weg, die Geschichte bleibt', (
      tester,
    ) async {
      moderation.outcome = ReportOutcome.hidden;
      await pump(tester);
      expect(photo, findsOneWidget);
      await tester.tap(flag);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ich bin darauf zu sehen'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(ModerationActions.sendButtonKey));
      await tester.tap(find.byKey(ModerationActions.sendButtonKey));
      await tester.pumpAndSettle();
      expect(moderation.reports.single.$1, PhotoTarget(testUserPhoto.id));
      expect(find.textContaining('jetzt ausgeblendet'), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(photo, findsNothing);
      expect(flag, findsNothing);
      expect(find.text('Die Nachbarin'), findsOneWidget);
      // Und die Geschichte selbst lässt sich weiter melden.
      expect(find.text('Geschichte melden'), findsOneWidget);
    });

    testWidgets('E5: ein Gast sieht das Foto und kommt zur Anmeldung', (
      tester,
    ) async {
      await pump(tester, signedIn: false);
      expect(photo, findsOneWidget);
      await tester.tap(flag);
      await tester.pumpAndSettle();
      expect(find.textContaining('support@fact-guide.com'), findsOneWidget);
      await tester.tap(find.byKey(ModerationActions.signInKey));
      await tester.pumpAndSettle();
      expect(find.text('ANMELDUNG'), findsOneWidget);
      expect(moderation.reports, isEmpty);
    });

    testWidgets('an der eigenen Geschichte steht das Foto ohne Fähnchen', (
      tester,
    ) async {
      await pump(tester, isMine: true);
      expect(photo, findsOneWidget);
      expect(flag, findsNothing);
    });

    testWidgets('Schalter aus: kein Foto, keine Anfrage', (tester) async {
      await pump(tester, isOn: false);
      expect(photo, findsNothing);
      expect(photos.asked, isEmpty);
    });

    testWidgets('nach einem Block fragt die App noch einmal', (tester) async {
      await pump(tester);
      photos.photo = null;
      container.read(Provider<void Function(BlockScope)>(reloadHiddenByBlock))(
        BlockScope.stories,
      );
      await tester.pumpAndSettle();
      expect(photos.asked, hasLength(2));
      expect(photo, findsNothing);
    });
  });

  test('nur der Kopf der Geschichte kennt das Nutzerfoto: Teilen, '
      'Tagesgeschichte und Reisebuch übernehmen keines', () {
    final List<String> users = <String>[
      for (final FileSystemEntity file in Directory(
        'lib',
      ).listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains('user_photo_providers.dart'))
          file.path.replaceAll(r'\', '/'),
    ];
    expect(
      users,
      unorderedEquals(<String>[
        'lib/app/moderation/moderation_composition.dart',
        'lib/app/moderation/story_photos.dart',
        'lib/features/facts/presentation/pages/fact_page.dart',
      ]),
    );
  });
}
