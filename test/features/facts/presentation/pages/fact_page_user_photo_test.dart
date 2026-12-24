import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/user_photo_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/user_photo.dart';
import 'package:fact_app/features/facts/domain/repositories/user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_head.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/unbroken_words.dart';
import '../../fake_user_photo_repository.dart';

/// Das freigegebene Nutzerfoto im Kopf der Geschichte (P127, F14).
void main() {
  setUpAll(loadAppFonts);

  const FactId factId = FactId(1);
  const Key reportKey = Key('test-report');
  late ui.Image drawn;
  setUpAll(() async => drawn = await drawUserPhoto());

  late FakeUserPhotoRepository server;
  late ProviderContainer container;
  late bool isBroken;
  String? reportFor;
  setUp(() {
    server = FakeUserPhotoRepository();
    isBroken = false;
  });

  Fact story({
    bool isUserCreated = true,
    bool isArchived = false,
    FactMedia? media,
    String? authorName = 'anna_9',
  }) => Fact(
    id: factId,
    categoryId: 'hist',
    content: const FactText(
      title: 'Der Brunnen, der nie fertig wurde',
      body: 'Drei Fische hat der Steinmetz geschafft, dann ging das Geld aus.',
      place: 'Fischbrunnen',
    ),
    isUserCreated: isUserCreated,
    isArchived: isArchived,
    media: media,
    authorName: authorName,
  );

  FactCityPicture cityPicture() => FactCityPicture(
    image: _ReadyImage(drawn),
    caption: 'Blick über München',
    credit: const PictureCredit(
      author: 'Erika Beispiel',
      licenseName: 'CC BY 2.0',
    ),
  );

  Future<void> pump(
    WidgetTester tester, {
    Fact? fact,
    bool isOn = true,
    bool hasCityPicture = true,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    ThemeData? theme,
    bool settle = true,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3
      ..padding = FakeViewPadding(top: (size.height > 800 ? 47 : 24) * 3);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        factByIdProvider(factId).overrideWith((ref) => fact ?? story()),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(const <FactId>[factId]),
        ),
        collectedFactsAccountProvider.overrideWith(
          (ref) => ref.watch(_session),
        ),
        userPhotosAreOnProvider.overrideWithValue(isOn),
        userPhotoRepositoryProvider.overrideWithValue(server),
        photoDecoderProvider.overrideWithValue(
          (Uint8List bytes) async =>
              isBroken ? throw const FormatException('kaputt') : drawn.clone(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: Consumer(
            builder: (BuildContext context, WidgetRef ref, _) {
              // Sonst holt niemand etwas nach.
              ref.listen(loadRecoveryProvider, (_, _) {});
              return Scaffold(
                body: FactPage(
                  factId: factId,
                  collectGate: FactCollectGate.noLocation,
                  collectReward: const FactCollectReward(coins: 1, xp: 1),
                  onCollect: () {},
                  cityPicture: (_) => hasCityPicture ? cityPicture() : null,
                  photoReport: (_, String photoId) {
                    reportFor = photoId;
                    return const SizedBox.square(key: reportKey, dimension: 48);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  final Finder photo = find.byKey(FactStoryHead.photoKey);
  final Finder city = find.byKey(FactStoryHead.cityImageKey);
  double sheetTop(WidgetTester tester) =>
      tester.getRect(find.byKey(FactPage.sheetKey)).top;

  group('Welches Bild im Kopf steht', () {
    testWidgets('das Nutzerfoto geht vor dem Stadtbild, mit Name und Weg zum '
        'Melden', (tester) async {
      await pump(tester);
      expect(photo, findsOneWidget);
      expect(find.text('Foto von anna_9'), findsOneWidget);
      // Zeile und Nachweis des Stadtbilds gelten nicht mehr.
      expect(find.text('Blick über München'), findsNothing);
      expect(find.byType(PictureCreditBadge), findsNothing);
      expect(find.byKey(reportKey), findsOneWidget);
      expect(reportFor, testUserPhoto.id);
      expect(find.text('Fischbrunnen'), findsOneWidget);
      expect(server.asked, <FactId>[factId]);
      expect(server.pictures, <String>[testUserPhoto.path]);
    });

    testWidgets('ein Bild der Redaktion geht vor, dann fragt die App gar '
        'nicht', (tester) async {
      debugNetworkImageHttpClientProvider = _PendingClient.new;
      try {
        await pump(
          tester,
          fact: story(
            media: const FactMedia(
              thumbnailUrl: 'https://example.invalid/k.jpg',
            ),
          ),
        );
        expect(find.byKey(FactPage.heroImageKey), findsOneWidget);
        expect(photo, findsNothing);
        expect(server.asked, isEmpty);
      } finally {
        debugNetworkImageHttpClientProvider = null;
        PaintingBinding.instance.imageCache
          ..clear()
          ..clearLiveImages();
      }
    });

    testWidgets('kommt das Bild der Redaktion nicht an, springt das Foto ein', (
      tester,
    ) async {
      // Der Testrahmen beantwortet jede Netzanfrage mit 400.
      await pump(
        tester,
        fact: story(
          media: const FactMedia(thumbnailUrl: 'https://example.invalid/k.jpg'),
        ),
      );
      expect(photo, findsOneWidget);
    });

    testWidgets('eine Geschichte der Redaktion oder eine archivierte fragt '
        'nicht', (tester) async {
      for (final Fact fact in <Fact>[
        story(isUserCreated: false),
        story(isArchived: true),
      ]) {
        await pump(tester, fact: fact);
        expect(photo, findsNothing);
        expect(city, findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      expect(server.asked, isEmpty);
    });

    testWidgets('Schalter aus: keine Anfrage und derselbe Kopf wie bisher', (
      tester,
    ) async {
      await pump(tester, isOn: false);
      expect(server.asked, isEmpty);
      expect(photo, findsNothing);
      expect(find.text('Blick über München'), findsOneWidget);
      expect(find.byType(PictureCreditBadge), findsOneWidget);
      expect(find.byKey(reportKey), findsNothing);
      expect(find.byType(IndexedStack), findsNothing);
    });

    testWidgets('auch auf dem Farbband einer Stadt ohne Bild', (tester) async {
      server.gate = Completer<void>();
      await pump(tester, hasCityPicture: false);
      final double before = sheetTop(tester);
      expect(find.byKey(FactStoryHead.coinKey), findsOneWidget);
      server.gate!.complete();
      await tester.pumpAndSettle();
      expect(photo, findsOneWidget);
      expect(find.text('Foto von anna_9'), findsOneWidget);
      expect(find.byKey(reportKey), findsOneWidget);
      expect(find.byKey(FactStoryHead.coinKey), findsOneWidget);
      expect(sheetTop(tester), before);
    });
  });

  group('Name und Beschreibung', () {
    testWidgets('ein Name nur, wenn ihn der Server zum Foto nennt', (
      tester,
    ) async {
      server.photo = UserPhoto(
        id: testUserPhoto.id,
        path: testUserPhoto.path,
        altTexts: testUserPhoto.altTexts,
      );
      await pump(tester);
      expect(find.text('Foto aus der Community'), findsOneWidget);
      expect(find.text('Foto von anna_9'), findsNothing);
    });

    for (final (AppLanguage language, String label) in <(AppLanguage, String)>[
      (
        AppLanguage.de,
        'Foto von anna_9. Ein Brunnen mit drei Fischen aus Stein.',
      ),
      (AppLanguage.en, 'Photo by anna_9. A fountain with three stone fish.'),
    ]) {
      testWidgets('ein Bildschirmleser hört, was zu sehen ist '
          '(${language.code})', (tester) async {
        await pump(tester, language: language);
        expect(find.bySemanticsLabel(label), findsOneWidget);
        // Das Stadtbild darunter gibt es für ihn nicht mehr.
        expect(find.bySemanticsLabel(RegExp('München|Munich')), findsNothing);
      });
    }
  });

  group('Nichts springt', () {
    for (final (Size size, double scale) in <(Size, double)>[
      (const Size(390, 844), 1),
      (const Size(320, 568), 3),
    ]) {
      testWidgets('langsames Netz, ${size.width.toInt()} breit, Schrift '
          '$scale: erst das Stadtbild, dann das Foto an derselben Stelle', (
        tester,
      ) async {
        server
          ..gate = Completer<void>()
          ..pictureGate = Completer<void>();
        await pump(tester, size: size, textScale: scale);
        final double before = sheetTop(tester);
        expect(city, findsOneWidget);
        expect(photo, findsNothing);
        server.gate!.complete();
        await tester.pumpAndSettle();
        // Ohne die Datei noch kein Name und kein Melden.
        expect(photo, findsNothing);
        expect(find.text('Blick über München'), findsOneWidget);
        server.pictureGate!.complete();
        await tester.pumpAndSettle();
        expect(photo, findsOneWidget);
        expect(sheetTop(tester), before);
      });
    }

    testWidgets('das Foto blendet ein, bei reduzierter Bewegung nicht', (
      tester,
    ) async {
      double opacity() => tester
          .widget<Opacity>(
            find.ancestor(of: photo, matching: find.byType(Opacity)).first,
          )
          .opacity;
      server.pictureGate = Completer<void>();
      await pump(tester);
      server.pictureGate!.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(opacity(), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(opacity(), 1);

      await tester.pumpWidget(const SizedBox.shrink());
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      server.pictureGate = Completer<void>();
      await pump(tester);
      server.pictureGate!.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(opacity(), 1);
    });
  });

  group('Wenn etwas schiefgeht', () {
    testWidgets('kein Foto, kein Netz, Datei weg oder kaputt: das bisherige '
        'Bild, ohne Meldung', (tester) async {
      for (final void Function() arrange in <void Function()>[
        () => server.photo = null,
        () => server.failure = const UserPhotoFailure('weg'),
        () => server.hasFile = false,
        () => isBroken = true,
      ]) {
        server = FakeUserPhotoRepository();
        isBroken = false;
        arrange();
        await pump(tester);
        expect(tester.takeException(), isNull);
        expect(photo, findsNothing);
        expect(find.text('Blick über München'), findsOneWidget);
        expect(find.byKey(reportKey), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await tester.pump(const Duration(minutes: 1));
      }
    });

    testWidgets('kommt das Netz zurück, kommt auch das Foto', (tester) async {
      server.failure = const UserPhotoFailure('weg');
      await pump(tester);
      expect(photo, findsNothing);
      server.failure = null;
      await tester.pump(LoadRecovery.firstPause);
      await tester.pumpAndSettle();
      expect(photo, findsOneWidget);
    });

    testWidgets('gerade gemeldet: das Foto ist sofort weg, die Geschichte '
        'bleibt, und nichts rutscht', (tester) async {
      await pump(tester);
      final double before = sheetTop(tester);
      container.read(hiddenUserPhotosProvider.notifier).hide(testUserPhoto.id);
      await tester.pump();
      expect(photo, findsNothing);
      expect(find.text('Blick über München'), findsOneWidget);
      expect(find.text('Der Brunnen, der nie fertig wurde'), findsOneWidget);
      expect(sheetTop(tester), before);
    });

    testWidgets('beim nächsten Öffnen fragt die App neu, nichts bleibt im '
        'Zwischenspeicher', (tester) async {
      await pump(tester);
      expect(photo, findsOneWidget);
      server.photo = null;
      final ProviderContainer kept = container;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: kept,
          child: const SizedBox.shrink(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        await kept.read(
          userPhotoProvider((account: null, factId: factId)).future,
        ),
        isNull,
      );
      expect(server.asked, hasLength(2));
    });

    testWidgets('wer nach einer Pause zurückkommt, sieht ein inzwischen '
        'entferntes Foto nicht mehr, ohne Netz aber weiter', (tester) async {
      await pump(tester);
      Future<void> leaveAndReturn() async {
        container.invalidate(
          userPhotoProvider((account: null, factId: factId)),
        );
        await tester.pumpAndSettle();
      }

      server.failure = const UserPhotoFailure('weg');
      await leaveAndReturn();
      expect(photo, findsOneWidget);
      server
        ..failure = null
        ..photo = null;
      await leaveAndReturn();
      expect(photo, findsNothing);
      // Die Datei wurde dafür nicht noch einmal geladen.
      expect(server.pictures, hasLength(1));
      expect(container.read(appForegroundProvider), isTrue);
    });

    testWidgets('nach einem Kontowechsel zählt nur die Antwort für das neue '
        'Konto', (tester) async {
      await pump(tester);
      expect(photo, findsOneWidget);
      // Das neue Konto hat die Person blockiert.
      server
        ..photo = null
        ..gate = Completer<void>();
      container.read(_session.notifier).signIn('bert');
      await tester.pump();
      await tester.pump();
      expect(photo, findsNothing);
      server.gate!.complete();
      await tester.pumpAndSettle();
      expect(photo, findsNothing);
      expect(server.asked, hasLength(2));
    });
  });

  group('Klein und mit großer Schrift', () {
    for (final AppLanguage language in AppLanguage.values) {
      for (final bool hasCityPicture in <bool>[true, false]) {
        testWidgets('320 × 568, Schrift 3,0 (${language.code}, '
            '${hasCityPicture ? 'Stadtbild' : 'Farbband'}): nichts liegt '
            'aufeinander, kein Wort bricht', (tester) async {
          await pump(
            tester,
            language: language,
            hasCityPicture: hasCityPicture,
            size: const Size(320, 568),
            textScale: 3,
          );
          expect(tester.takeException(), isNull);
          expect(photo, findsOneWidget);
          expectNoBrokenWords(tester, within: find.byKey(FactPage.heroKey));
          final List<Rect> boxes = <Rect>[
            for (final Key key in <Key>[
              FactPage.backButtonKey,
              FactPage.saveButtonKey,
              FactPage.shareButtonKey,
              FactStoryHead.placeKey,
              FactStoryHead.photoLineKey,
              reportKey,
              if (!hasCityPicture) FactStoryHead.coinKey,
            ])
              tester.getRect(find.byKey(key)),
          ];
          for (int a = 0; a < boxes.length; a++) {
            expect(boxes[a].left, greaterThanOrEqualTo(0));
            expect(boxes[a].right, lessThanOrEqualTo(320));
            for (int b = a + 1; b < boxes.length; b++) {
              expect(boxes[a].overlaps(boxes[b]), isFalse, reason: '$a, $b');
            }
          }
        });
      }
    }

    testWidgets('Barrierefreiheit, hell und dunkel, mit und ohne Stadtbild', (
      tester,
    ) async {
      for (final ThemeData theme in <ThemeData>[
        FactTheme.light(),
        FactTheme.dark(),
      ]) {
        for (final bool hasCityPicture in <bool>[true, false]) {
          await pump(tester, theme: theme, hasCityPicture: hasCityPicture);
          await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
    });
  });
}

final NotifierProvider<_Session, String?> _session =
    NotifierProvider<_Session, String?>(_Session.new);

class _Session extends Notifier<String?> {
  @override
  String? build() => null;

  void signIn(String? account) => state = account;
}

/// Ein Bild, das sofort da ist.
class _ReadyImage extends ImageProvider<_ReadyImage> {
  const _ReadyImage(this.image);

  final ui.Image image;

  @override
  Future<_ReadyImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_ReadyImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _ReadyImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    SynchronousFuture<ImageInfo>(ImageInfo(image: image.clone())),
  );
}

class _PendingClient extends Fake implements HttpClient {
  @override
  set autoUncompress(bool value) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      Completer<HttpClientRequest>().future;
}
