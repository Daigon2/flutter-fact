import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo_crop.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/features/creator/presentation/widgets/my_stories_section.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import 'creator_harness.dart';

/// Ein eigenes Foto im Creator (P127): dazunehmen, zuschneiden, ansehen und
/// abschicken.
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  late ui.Image picture;
  late Uint8List png;
  setUp(() => phone = CreatorHarness());

  const String story =
      'Im Hof hinter der Nummer 9 stand jahrelang ein Klavier. Jeden Abend '
      'hat jemand darauf gespielt, immer dasselbe Lied.';

  /// Ein erfundenes Bild, und Fotos sind an.
  Future<void> photosOn(WidgetTester tester) async {
    await tester.runAsync(() async {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..drawColor(const Color(0xFF7DB4D8), ui.BlendMode.src)
        ..drawRect(
          const Rect.fromLTWH(0, 70, 160, 50),
          ui.Paint()..color = const Color(0xFF6E8B4E),
        );
      picture = await recorder.endRecording().toImage(160, 120);
      png = (await picture.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
    });
    addTearDown(picture.dispose);
    phone
      ..withPhotos(picture)
      ..preparer!.result = png;
  }

  Future<void> open(
    WidgetTester tester, {
    StoryStep step = StoryStep.preview,
    Size size = const Size(390, 844),
    double textScale = 1,
    double keyboard = 0,
    AppLanguage language = AppLanguage.de,
  }) {
    phone.write(step: step, title: 'Das Klavier', body: story);
    return phone.pump(
      tester,
      isRouted: true,
      size: size,
      textScale: textScale,
      keyboard: keyboard,
      language: language,
    );
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> addPhoto(WidgetTester tester) async {
    await tap(tester, CreatorPhotoKeys.choose);
    await tap(tester, CreatorPhotoCrop.consentKey);
    await tap(tester, CreatorPhotoCrop.keepKey);
  }

  StoryDraft stored() => StoryDraft.fromJson(phone.store.read('anna')!);

  for (final StoryStep step in <StoryStep>[
    StoryStep.write,
    StoryStep.preview,
  ]) {
    testWidgets('Schalter aus: in „${step.name}“ steht nichts von Fotos', (
      tester,
    ) async {
      await open(tester, step: step);
      expect(find.byType(CreatorPhotoButtons), findsNothing);
      expect(find.byType(CreatorPhotoCard), findsNothing);
      expect(phone.camera.calls, isEmpty);
    });
  }

  testWidgets('C1: aus dem Schreiben heraus, und die Vorschau zeigt es', (
    tester,
  ) async {
    await photosOn(tester);
    phone.server.isOffline = true;
    await open(tester, step: StoryStep.write);
    expect(phone.camera.calls, isEmpty);
    await addPhoto(tester);
    // Zurück beim Text, nichts verloren.
    expect(find.byKey(CreatorWrite.bodyKey), findsOneWidget);
    expect(stored().body, story);
    expect(stored().photo, isNotNull);
    expect(find.text('Foto entfernen'), findsOneWidget);

    // Neu gestartet, direkt in der Vorschau.
    await phone.store.write(
      'anna',
      stored().copyWith(step: StoryStep.preview).toJson(),
    );
    await tester.pumpWidget(const SizedBox());
    await phone.pump(tester, isRouted: true);
    await tester.pumpAndSettle();
    expect(find.byType(CreatorPhotoPicture), findsOneWidget);
    expect(find.byType(CreatorBalloon), findsNothing);
    expect(find.bySemanticsLabel('Dein Foto'), findsWidgets);
  });

  testWidgets('C2: ohne Haken kommt es nicht dazu, und ein Satz sagt warum', (
    tester,
  ) async {
    await photosOn(tester);
    await open(tester);
    await tap(tester, CreatorPhotoKeys.take);
    expect(phone.camera.calls, <String>['take']);
    expect(
      tester.widget<Checkbox>(find.byKey(CreatorPhotoCrop.consentKey)).value,
      isFalse,
    );
    await tap(tester, CreatorPhotoCrop.keepKey);
    expect(
      find.text('Dafür brauchen wir den Haken. Ohne Foto geht es auch.'),
      findsOneWidget,
    );
    expect(stored().photo, isNull);
    await tap(tester, CreatorPhotoCrop.withoutKey);
    expect(find.byKey(CreatorPreview.sendKey), findsOneWidget);
    expect(phone.camera.alive, isEmpty);
    await tap(tester, CreatorPreview.sendKey);
    expect(phone.server.submitted, 1);
    expect(phone.photos.calls, isEmpty);
  });

  testWidgets('C5: beim zweiten Foto ist der Haken leer, und Zurück behält das '
      'erste', (tester) async {
    await photosOn(tester);
    await open(tester);
    await addPhoto(tester);
    await tap(tester, CreatorPhotoKeys.change);
    await tap(tester, CreatorPhotoKeys.choose);
    expect(
      tester.widget<Checkbox>(find.byKey(CreatorPhotoCrop.consentKey)).value,
      isFalse,
    );
    expect(find.text('Altes Foto behalten'), findsOneWidget);
    await phone.systemBack(tester);
    expect(find.byKey(CreatorPreview.sendKey), findsOneWidget);
    expect(stored().photo?.file, 'foto-0.jpg');
  });

  testWidgets('C6: kein Platz auf dem Handy: Satz, und ohne Foto geht es '
      'weiter', (tester) async {
    await photosOn(tester);
    phone.files.isFull = true;
    await open(tester);
    await addPhoto(tester);
    expect(
      find.textContaining('kein Platz für das Foto. Dein Text ist gespeichert'),
      findsOneWidget,
    );
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    await tap(tester, CreatorPhotoCrop.withoutKey);
    await tap(tester, CreatorPreview.sendKey);
    expect(phone.server.submitted, 1);
  });

  testWidgets('Kamera ausgeschaltet: Einstellungen und die eigenen Fotos', (
    tester,
  ) async {
    await photosOn(tester);
    phone.camera.trouble = PhotoTrouble.deniedForever;
    await open(tester);
    await tap(tester, CreatorPhotoKeys.take);
    expect(find.text('Die Kamera geht gerade nicht'), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    await tester.tap(find.byKey(CreatorPhotoKeys.settings));
    await tester.pumpAndSettle();
    expect(phone.events, <String>['settings']);
    await tap(tester, CreatorPhotoKeys.take);
    phone.camera.trouble = null;
    await tester.tap(find.widgetWithText(TextButton, 'Aus deinen Fotos'));
    await tester.pumpAndSettle();
    expect(find.byType(CreatorPhotoCrop), findsOneWidget);
  });

  testWidgets('C3: ein gerettetes Bild wartet beim Öffnen schon', (
    tester,
  ) async {
    await photosOn(tester);
    phone.camera.lost = 'gerettet';
    await open(tester, step: StoryStep.write);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(CreatorWrite)),
    );
    await c.read(creatorPhotoStartProvider);
    await tester.pumpAndSettle();
    expect(find.byType(CreatorPhotoCrop), findsOneWidget);
    expect(stored().body, story);
  });

  group('zuschneiden (C8)', () {
    for (final (Size size, double scale) in <(Size, double)>[
      (const Size(390, 844), 1),
      (const Size(320, 568), 3),
    ]) {
      testWidgets('jede Handlung geht mit Knöpfen, ${size.width} Schrift '
          '$scale', (tester) async {
        final List<String> said = <String>[];
        tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
              SystemChannels.accessibility,
              (Object? message) async {
                if (message case {
                  'type': 'announce',
                  'data': {'message': final String text},
                }) {
                  said.add(text);
                }
                return null;
              },
            );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger
              .setMockDecodedMessageHandler<Object?>(
                SystemChannels.accessibility,
                null,
              ),
        );
        await photosOn(tester);
        await open(tester, size: size, textScale: scale);
        await tap(tester, CreatorPhotoKeys.choose);
        expect(tester.takeException(), isNull);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
        await tap(tester, CreatorPhotoCrop.zoomInKey);
        await tap(tester, CreatorPhotoCrop.moveKey('left'));
        await tap(tester, CreatorPhotoCrop.moveKey('up'));
        await tap(tester, CreatorPhotoCrop.moveKey('right'));
        await tap(tester, CreatorPhotoCrop.moveKey('down'));
        await tap(tester, CreatorPhotoCrop.turnKey);
        await tap(tester, CreatorPhotoCrop.zoomOutKey);
        expect(said, <String>[
          'Vergrößerung 125 Prozent',
          'Ausschnitt nach links geschoben',
          'Ausschnitt nach oben geschoben',
          'Ausschnitt nach rechts geschoben',
          'Ausschnitt nach unten geschoben',
          'Foto um ein Viertel nach rechts gedreht',
          'Vergrößerung 100 Prozent',
        ]);
        await tap(tester, CreatorPhotoCrop.consentKey);
        await tap(tester, CreatorPhotoCrop.keepKey);
        expect(phone.preparer!.crops.single.turns, 1);
        expect(phone.preparer!.crops.single.zoom, closeTo(1, 0.001));
      });
    }

    testWidgets('der Finger zieht das Bild, nicht die Seite', (tester) async {
      await photosOn(tester);
      await open(tester, size: const Size(320, 568));
      await tap(tester, CreatorPhotoKeys.choose);
      await tap(tester, CreatorPhotoCrop.zoomInKey);
      await tester.ensureVisible(find.byKey(CreatorPhotoCrop.frameKey));
      await tester.pumpAndSettle();
      final double top = tester
          .getTopLeft(find.byKey(CreatorPhotoCrop.frameKey))
          .dy;
      await tester.drag(
        find.byKey(CreatorPhotoCrop.frameKey),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(CreatorPhotoCrop.frameKey)).dy,
        closeTo(top, 1),
      );
      await tap(tester, CreatorPhotoCrop.consentKey);
      await tap(tester, CreatorPhotoCrop.keepKey);
      final crop = phone.preparer!.crops.single;
      // Bild nach oben gezogen: der Ausschnitt liegt ganz unten.
      expect(crop.top + crop.height, closeTo(1200, 0.5));
    });

    testWidgets('zwei Finger vergrößern', (tester) async {
      await photosOn(tester);
      await open(tester);
      await tap(tester, CreatorPhotoKeys.choose);
      final Offset middle = tester.getCenter(
        find.byKey(CreatorPhotoCrop.frameKey),
      );
      final TestGesture a = await tester.startGesture(
        middle - const Offset(40, 0),
      );
      final TestGesture b = await tester.startGesture(
        middle + const Offset(40, 0),
      );
      await a.moveBy(const Offset(-20, 0));
      await b.moveBy(const Offset(20, 0));
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      await tap(tester, CreatorPhotoCrop.consentKey);
      await tap(tester, CreatorPhotoCrop.keepKey);
      expect(phone.preparer!.crops.single.zoom, closeTo(1.5, 0.1));
    });
  });

  group('abschicken', () {
    testWidgets('mit Foto', (tester) async {
      await photosOn(tester);
      await open(tester);
      await addPhoto(tester);
      await tap(tester, CreatorPreview.sendKey);
      expect(find.text('Deine Geschichte ist unterwegs.'), findsOneWidget);
      expect(phone.photos.photos, hasLength(1));
      expect(phone.files.files, isEmpty);
    });

    testWidgets('U1: ohne Netz „Später abschicken“, und nichts ist weg', (
      tester,
    ) async {
      await photosOn(tester);
      await open(tester);
      await addPhoto(tester);
      phone.server.isOffline = true;
      await tap(tester, CreatorPreview.sendKey);
      expect(
        find.textContaining('Geschichte und Foto bleiben auf diesem Handy'),
        findsOneWidget,
      );
      await tap(tester, CreatorPhotoKeys.later);
      expect(phone.events, <String>['close']);
      expect(stored().photo, isNotNull);
    });

    testWidgets('U5: abgelehnt, dann ohne Foto', (tester) async {
      await photosOn(tester);
      await open(tester);
      await addPhoto(tester);
      phone.photos.refuses = SubmissionFailureKind.photoRefused;
      await tap(tester, CreatorPreview.sendKey);
      expect(find.text('Es liegt am Foto'), findsOneWidget);
      expect(find.byKey(CreatorPhotoKeys.change).hitTestable(), findsOneWidget);
      expect(phone.server.submitted, 0);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      await tester.tap(find.byKey(CreatorPhotoKeys.sendWithout));
      await tester.pumpAndSettle();
      expect(phone.server.submitted, 1);
      expect(phone.photos.photos, isEmpty);
      expect(find.text('Deine Geschichte ist unterwegs.'), findsOneWidget);
    });

    for (final bool hasPhoto in <bool>[false, true]) {
      testWidgets('kleines Handy, Schrift 3: der Fehler lässt den Knopf '
          'stehen, ${hasPhoto ? 'mit' : 'ohne'} Foto', (tester) async {
        if (hasPhoto) {
          await photosOn(tester);
        }
        await open(tester, size: const Size(320, 568), textScale: 3);
        if (hasPhoto) {
          await addPhoto(tester);
        }
        phone.server.isOffline = true;
        await tester.tap(find.byKey(CreatorPreview.sendKey));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        phone.server.isOffline = false;
        await tester.tap(find.byKey(CreatorPreview.sendKey));
        await tester.pumpAndSettle();
        expect(phone.server.submitted, 1);
      });
    }

    testWidgets('abgelehnt und entfernt: der Satz dazu geht mit', (
      tester,
    ) async {
      await photosOn(tester);
      await open(tester);
      await addPhoto(tester);
      phone.photos.refuses = SubmissionFailureKind.photoRefused;
      await tap(tester, CreatorPreview.sendKey);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.textContaining('nicht annehmen'), findsOneWidget);
      await tap(tester, CreatorPhotoKeys.remove);
      expect(find.textContaining('nicht annehmen'), findsNothing);
    });

    testWidgets('U5: heute zu viele Fotos: morgen oder ohne', (tester) async {
      await photosOn(tester);
      await open(tester);
      await addPhoto(tester);
      phone.photos.refuses = SubmissionFailureKind.photoLimit;
      await tap(tester, CreatorPreview.sendKey);
      expect(find.text('Ohne Foto abschicken'), findsOneWidget);
      await tester.tap(find.text('Morgen abschicken'));
      await tester.pumpAndSettle();
      expect(phone.events, <String>['close']);
      expect(stored().photo, isNotNull);
    });

    testWidgets('C7: Schalter inzwischen aus: erst die Frage, dann ohne', (
      tester,
    ) async {
      await phone.store.write(
        'anna',
        const StoryDraft(
            step: StoryStep.preview,
            title: 'Das Klavier',
            body: story,
            place: StoryPlace(latitude: 48.1, longitude: 11.5, name: 'Hof'),
          ).toJson()
          ..['photo'] = <String, Object?>{
            'file': 'f.jpg',
            'sha256': 'a',
            'rights_version': 'v',
          },
      );
      await phone.pump(tester, isRouted: true);
      expect(find.byType(CreatorPhotoCard), findsNothing);
      await tap(tester, CreatorPreview.sendKey);
      expect(phone.server.calls, isEmpty);
      expect(
        find.textContaining('Fotos nehmen wir gerade nicht'),
        findsWidgets,
      );
      expect(find.byKey(CreatorPhotoKeys.change), findsNothing);
      await tester.tap(find.byKey(CreatorPhotoKeys.sendWithout));
      await tester.pumpAndSettle();
      expect(phone.server.submitted, 1);
      expect(phone.photos.calls, isEmpty);
    });

    testWidgets(
      'die alte Fassung hatte ein Foto: die Karte sagt, dass es fehlt',
      (tester) async {
        await photosOn(tester);
        phone.server.list = <MySubmission>[
          MySubmission(
            id: 'alt',
            state: SubmissionState.rejected,
            createdAt: DateTime.utc(2026, 12, 19),
          ),
        ];
        phone.photos.states = const <String, SubmissionPhoto>{
          'alt': (
            id: 'p9',
            state: SubmissionPhotoState.uploaded,
            reason: null,
            isReplaced: false,
          ),
        };
        await phone.store.write(
          'anna',
          const StoryDraft(
            step: StoryStep.preview,
            title: 'Das Klavier',
            body: story,
            place: StoryPlace(latitude: 48.1, longitude: 11.5, name: 'Hof'),
            revision: (id: 'alt', note: null),
          ).toJson(),
        );
        await phone.pump(tester, isRouted: true);
        await tester.pumpAndSettle();
        expect(find.textContaining('Wähl es noch einmal aus'), findsOneWidget);
      },
    );
  });

  group('„Meine Geschichten“ (U7)', () {
    Widget stories() =>
        MyStoriesSection(onOpen: (_) {}, onRevise: (_) {}, onContinue: (_) {});

    setUp(() {
      phone.server.list = <MySubmission>[
        MySubmission(
          id: 's9',
          state: SubmissionState.submitted,
          createdAt: DateTime.utc(2026, 12, 19),
          title: 'Das Klavier im Hof',
          isReadable: true,
        ),
      ];
    });

    for (final SubmissionPhotoState state in SubmissionPhotoState.values) {
      for (final AppLanguage language in AppLanguage.values) {
        testWidgets('${state.name} hat einen Satz (${language.code})', (
          tester,
        ) async {
          await photosOn(tester);
          phone.photos.states = <String, SubmissionPhoto>{
            's9': (id: 'p9', state: state, reason: null, isReplaced: false),
          };
          await phone.pump(tester, child: stories(), language: language);
          await tester.pumpAndSettle();
          final String text = tester
              .widget<Text>(
                find.descendant(
                  of: find.byType(StoryPhotoLine),
                  matching: find.byType(Text),
                ),
              )
              .data!;
          expect(text, isNot(contains('creator.')));
        });
      }
    }

    testWidgets('ein unbekannter Zustand heißt „wird geprüft“', (tester) async {
      await photosOn(tester);
      phone.photos.states = const <String, SubmissionPhoto>{
        's9': (
          id: 'p9',
          state: SubmissionPhotoState.unknown,
          reason: null,
          isReplaced: false,
        ),
      };
      await phone.pump(tester, child: stories());
      await tester.pumpAndSettle();
      expect(find.text('Dein Foto wird geprüft.'), findsOneWidget);
    });

    for (final SubmissionPhotoReason reason in SubmissionPhotoReason.values) {
      testWidgets('abgelehnt: ${reason.name}', (tester) async {
        await photosOn(tester);
        phone.photos.states = <String, SubmissionPhoto>{
          's9': (
            id: 'p9',
            state: SubmissionPhotoState.rejected,
            reason: reason,
            isReplaced: false,
          ),
        };
        await phone.pump(tester, child: stories());
        await tester.pumpAndSettle();
        final Finder line = find.textContaining(
          'Dein Foto haben wir nicht genommen. ',
        );
        expect(line, findsOneWidget);
        expect(tester.widget<Text>(line).data, isNot(contains('creator.')));
      });
    }

    testWidgets('Schalter aus: keine Zeile und keine Anfrage', (tester) async {
      await phone.pump(tester, child: stories());
      await tester.pumpAndSettle();
      expect(find.byType(StoryPhotoLine), findsNothing);
      expect(phone.photos.loads, 0);
    });

    testWidgets('gehen die Fotos nicht, steht die Liste trotzdem', (
      tester,
    ) async {
      await photosOn(tester);
      await phone.pump(tester, child: stories());
      await tester.pumpAndSettle();
      expect(find.text('Das Klavier im Hof'), findsOneWidget);
      expect(find.byType(StoryPhotoLine), findsNothing);
    });
  });
}
