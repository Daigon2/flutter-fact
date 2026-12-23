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

    testWidgets('gibt es schon eine neuere Fassung, führt der Weg zu „Meine '
        'Geschichten“', (tester) async {
      phone.server.stories['s9'] = MyStory(
        id: 's9',
        state: SubmissionState.rejected,
        title: 'Klavier',
        body: story,
        revisedBy: (id: 's10', state: SubmissionState.submitted),
      );
      await phone.pump(tester, entry: revision);
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsNothing);
      expect(phone.store.read('anna'), isNull);
      expect(find.text('Die hast du schon überarbeitet.'), findsOneWidget);
      await tester.tap(find.byKey(CreatorPage.storiesKey));
      expect(phone.events, <String>['stories']);
    });

    testWidgets('kam jemand am anderen Gerät zuvor, sagt es die Vorschau, und '
        'der Text bleibt', (tester) async {
      returnStory();
      await phone.pump(tester, entry: revision);
      await tester.pumpAndSettle();
      phone.server.put(
        's10',
        SubmissionState.submitted,
        payload: '{"revises_submission_id":"s9"}',
      );
      for (final Key next in <Key>[
        CreatorWrite.nextKey,
        CreatorName.nextKey,
        CreatorPreview.sendKey,
      ]) {
        await tester.tap(find.byKey(next));
        await tester.pumpAndSettle();
      }
      expect(find.byType(CreatorSent), findsNothing);
      expect(find.textContaining('schon eine neuere Fassung'), findsOneWidget);
      expect(stored().title, 'Klavier');
      expect(phone.server.created, 0);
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

  group('eine nie abgeschickte Geschichte', () {
    const CreatorEntry unsent = CreatorContinueEntry('s4');
    const String payload =
        '{"city_id":"rom","latitude":48.1,"longitude":11.5,'
        '"texts":[{"language_code":"de","title":"Klavier","body":"x"}],'
        '"revises_submission_id":"s9"}';

    void leaveDraft() {
      phone.server
        ..put('s4', SubmissionState.draft, version: 3, payload: payload)
        ..stories['s4'] = MyStory(
          id: 's4',
          state: SubmissionState.draft,
          title: 'Klavier',
          body: story,
          languageCode: 'de',
          place: const StoryPlace(latitude: 48.1, longitude: 11.5),
          revisesId: 's9',
          saved: (payload: payload, version: 3),
        );
    }

    testWidgets('geht dort weiter und wird als dieselbe abgeschickt', (
      tester,
    ) async {
      returnStory();
      leaveDraft();
      await phone.pump(tester, entry: unsent);
      await tester.pumpAndSettle();
      expect(find.textContaining('Hier stand ein Klavier.'), findsOneWidget);
      // Der Hinweis steht an der alten Fassung und kommt mit.
      expect(stored().revision, (id: 's9', note: 'Wann war das?'));

      for (final Key next in <Key>[
        CreatorWrite.nextKey,
        CreatorName.nextKey,
        CreatorPreview.sendKey,
      ]) {
        await tester.tap(find.byKey(next));
        await tester.pumpAndSettle();
      }
      expect(find.byType(CreatorSent), findsOneWidget);
      expect(phone.server.created, 0);
      expect(phone.server.idsSent, <String?>['s4', 's4']);
      expect(phone.server.versionsSent, <int>[3, 4]);
      expect(phone.server.stateOf('s4'), SubmissionState.submitted);
      // Die Stadt von damals gilt weiter, der Ort ist derselbe.
      expect(phone.server.payloads.single, contains('"city_id":"rom"'));
    });

    testWidgets('ohne den Hinweis geht es auch', (tester) async {
      leaveDraft();
      await phone.pump(tester, entry: unsent);
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsOneWidget);
      expect(stored().revision, (id: 's9', note: null));
    });

    testWidgets('liegt sie noch am Gerät, gilt der Stand dort', (tester) async {
      leaveDraft();
      final StoryDraft here = StoryDraft.continuing(
        phone.server.stories['s4']!,
        newId: () => 'op',
      ).written('Neuer Satz.', languageCode: 'de');
      await phone.store.write('anna', here.toJson());
      await phone.pump(tester, entry: unsent);
      await tester.pumpAndSettle();
      expect(find.text('Neuer Satz.'), findsOneWidget);
      expect(phone.server.calls, isEmpty);
    });

    testWidgets('fragt vor einer anderen angefangenen Geschichte', (
      tester,
    ) async {
      leaveDraft();
      phone.write(step: StoryStep.write, body: 'Angefangen');
      await phone.pump(tester, entry: unsent);
      await tester.pumpAndSettle();
      expect(
        find.text('Verwerfen und die andere weiterschreiben'),
        findsOneWidget,
      );
      expect(stored().body, 'Angefangen');
      await tester.tap(find.byKey(CreatorPage.replaceKey));
      await tester.pumpAndSettle();
      expect(stored().attempt?.submissionId, 's4');
    });

    testWidgets('inzwischen abgeschickt: nichts wird überschrieben', (
      tester,
    ) async {
      phone.server.stories['s4'] = MyStory(
        id: 's4',
        state: SubmissionState.submitted,
        title: 'Klavier',
        body: story,
      );
      await phone.pump(tester, entry: unsent);
      await tester.pumpAndSettle();
      expect(find.byType(CreatorWrite), findsNothing);
      expect(phone.store.read('anna'), isNull);
    });
  });
}
