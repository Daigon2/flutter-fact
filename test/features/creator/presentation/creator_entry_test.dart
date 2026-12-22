import 'dart:async';

import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/creator_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_name.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_where.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import 'creator_harness.dart';

/// Womit der Creator aufgeht (P107, Teil 2): eine Stelle von der Hauptkarte
/// oder eine zurückgegebene Geschichte.
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  setUp(() => phone = CreatorHarness());

  const StoryPlace pressed = StoryPlace(latitude: 48.2, longitude: 11.6);
  const CreatorEntry spot = CreatorSpotEntry(pressed, isExact: true);
  const CreatorEntry revision = CreatorRevisionEntry('s9');
  final String story = 'Hier stand ein Klavier. ' * 5;

  void returnStory({SubmissionState state = SubmissionState.rejected}) =>
      phone.server.stories['s9'] = MyStory(
        id: 's9',
        state: state,
        title: 'Klavier',
        body: story,
        languageCode: 'de',
        categoryId: 'myth',
        place: const StoryPlace(latitude: 48.1, longitude: 11.5),
        reviewNote: 'Wann war das?',
      );

  StoryDraft stored() => StoryDraft.fromJson(phone.store.read('anna') ?? {});

  group('eine Stelle von der Karte', () {
    testWidgets('beginnt beim Schreiben, und die Karte nennt die Straße', (
      tester,
    ) async {
      phone.spotName = (name: 'Ickstattstraße', kind: MapSpotNameKind.street);
      await phone.pump(tester, entry: spot);
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsOneWidget);
      expect(phone.picker.view.center.latitude, 48.2);
      expect(stored().place, pressed);

      phone.picker.handleIdle();
      await tester.pumpAndSettle();
      expect(stored().place?.name, 'Ickstattstraße');
      expect(stored().place?.isSameSpot(pressed), isTrue);
    });

    testWidgets('von weit weg gedrückt, geht erst die Karte auf', (
      tester,
    ) async {
      await phone.pump(
        tester,
        entry: const CreatorSpotEntry(pressed, isExact: false),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWhere), findsOneWidget);
      expect(phone.picker.view.center.latitude, 48.2);
    });

    testWidgets('ein Gast meldet sich an und behält sie', (tester) async {
      await phone.pump(tester, account: null, entry: spot);
      expect(find.text('Anmelden oder Konto erstellen'), findsOneWidget);
      await phone.signIn(tester, 'anna');
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsOneWidget);
      expect(stored().place, pressed);
    });

    testWidgets('ein Entwurf nur mit Ort weicht ohne Frage', (tester) async {
      phone.write();
      await phone.pump(tester, entry: spot);
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsOneWidget);
      expect(stored().place, pressed);
    });

    testWidgets('eine angefangene Geschichte geht nie ohne Frage verloren', (
      tester,
    ) async {
      phone.write(step: StoryStep.write, title: 'Alt', body: 'Angefangen');
      await phone.pump(tester, entry: spot);
      await tester.pumpAndSettle();
      expect(find.textContaining('„Alt“'), findsOneWidget);
      expect(stored().body, 'Angefangen');

      await tester.tap(find.byKey(CreatorPage.keepKey));
      await tester.pumpAndSettle();
      expect(find.text('Angefangen'), findsOneWidget);
      expect(stored().place?.latitude, 48.1);
    });

    testWidgets('erst „Verwerfen“ macht Platz', (tester) async {
      phone.write(step: StoryStep.write, body: 'Angefangen');
      await phone.pump(tester, entry: spot);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CreatorPage.replaceKey));
      await tester.pumpAndSettle();
      expect(stored().body, '');
      expect(stored().place, pressed);
      expect(find.byType(CreatorWrite), findsOneWidget);
      expect(find.text('Angefangen'), findsNothing);
    });

    testWidgets('gilt genau einmal, nicht noch für das nächste Konto', (
      tester,
    ) async {
      await phone.pump(tester, entry: spot);
      await tester.pumpAndSettle();
      await phone.signIn(tester, 'bert');
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWhere), findsOneWidget);
      expect(phone.store.read('bert'), isNull);
    });
  });

  group('eine zurückgegebene Geschichte', () {
    testWidgets('steht im Feld, samt Hinweis, und geht als neue mit Verweis '
        'zurück', (tester) async {
      returnStory();
      await phone.pump(tester, entry: revision);
      await tester.pumpAndSettle();
      expect(find.textContaining('Hier stand ein Klavier.'), findsOneWidget);
      await tester.tap(find.byKey(CreatorWrite.noteKey));
      await tester.pumpAndSettle();
      expect(find.text('Wann war das?'), findsOneWidget);
      await phone.systemBack(tester);

      for (final Key next in <Key>[
        CreatorWrite.nextKey,
        CreatorName.nextKey,
        CreatorPreview.sendKey,
      ]) {
        await tester.tap(find.byKey(next));
        await tester.pumpAndSettle();
      }
      expect(phone.server.idsSent.first, isNull);
      expect(
        phone.server.payloads.single,
        contains('"revises_submission_id":"s9"'),
      );
      expect(find.byType(CreatorSent), findsOneWidget);
    });

    testWidgets('ohne Netz: Hinweis, und der zweite Versuch lädt', (
      tester,
    ) async {
      returnStory();
      phone.server.isOffline = true;
      await phone.pump(tester, entry: revision);
      await tester.pumpAndSettle();
      expect(find.textContaining('ließ sich nicht laden'), findsOneWidget);
      phone.server.isOffline = false;
      await tester.tap(find.byKey(CreatorPage.retryKey));
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsOneWidget);
    });

    testWidgets('ist sie schon in Arbeit, geht es dort weiter', (tester) async {
      returnStory();
      unawaited(
        phone.store.write(
          'anna',
          StoryDraft.revising(
            phone.server.stories['s9']!,
          ).written('Es war 1998.', languageCode: 'de').toJson(),
        ),
      );
      await phone.pump(tester, entry: revision);
      await tester.pumpAndSettle();
      expect(find.text('Es war 1998.'), findsOneWidget);
      expect(phone.server.calls, isEmpty);
    });

    testWidgets('fragt vor einer anderen angefangenen Geschichte', (
      tester,
    ) async {
      returnStory();
      phone.write(step: StoryStep.write, body: 'Angefangen');
      await phone.pump(tester, entry: revision);
      await tester.pumpAndSettle();
      expect(phone.server.calls, isEmpty);
      await tester.tap(find.byKey(CreatorPage.replaceKey));
      await tester.pumpAndSettle();
      expect(stored().revision?.id, 's9');
    });

    testWidgets('was nicht mehr zurückgegeben ist, wird nicht überarbeitet', (
      tester,
    ) async {
      returnStory(state: SubmissionState.approved);
      await phone.pump(tester, entry: revision);
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsNothing);
      expect(phone.store.read('anna'), isNull);
    });
  });
}
