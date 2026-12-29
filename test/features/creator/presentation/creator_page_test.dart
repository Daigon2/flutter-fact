import 'dart:async';
import 'dart:convert';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_name.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_profile_hint.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_where.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/features/creator/presentation/widgets/my_stories_section.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_name_card.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_remove.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/text_layout.dart';
import '../../../support/unbroken_words.dart';
import 'creator_harness.dart';

/// Der Creator nach dem Ort (P107), der Einstieg im Profil und „Meine
/// Geschichten“ (P66). Den Ort prüft `creator_where_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  setUp(() => phone = CreatorHarness());

  MyStoriesSection stories() => MyStoriesSection(
    onOpen: (String id) => phone.events.add('open $id'),
    onRevise: (String id) => phone.events.add('revise $id'),
    onContinue: (String id) => phone.events.add('continue $id'),
  );

  const String story =
      'Im Hof hinter der Nummer 9 stand jahrelang ein Klavier. Jeden Abend '
      'hat jemand darauf gespielt, immer dasselbe Lied.';

  Map<String, Object?> sent() =>
      jsonDecode(phone.server.payloads.single) as Map<String, Object?>;

  /// Der Kopf des einen Ballons auf dem Schreibschritt.
  double headOf(WidgetTester tester) =>
      tester.widget<CreatorBalloon>(find.byType(CreatorBalloon)).headSize;

  testWidgets('ein Gast sieht den Weg zur Anmeldung, sonst nichts', (
    tester,
  ) async {
    await phone.pump(tester, account: null);
    expect(find.text('Kennst du eine Geschichte?'), findsOneWidget);
    expect(find.byKey(CreatorWhere.confirmKey), findsNothing);
    expect(phone.permission.requests, 0);
    await tester.tap(find.text('Anmelden oder Konto erstellen'));
    expect(phone.events, <String>['sign-in']);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  group('Name und Münzen (P111)', () {
    const StoryTerms both = StoryTerms(canShowName: true, approvalCoins: 37);
    const String coins =
        '37 Coins, wenn jemand aus der Redaktion deine Geschichte freigibt. '
        'Für selbst freigegebene gibt es keine.';

    Future<void> open(
      WidgetTester tester, {
      StoryTerms? terms = both,
      AppLanguage language = AppLanguage.de,
      bool isNamed = false,
    }) async {
      phone.server.termsAnswer = terms;
      phone.write(
        step: StoryStep.preview,
        title: 'Klavier',
        body: story,
        isNamed: isNamed,
      );
      await phone.pump(tester, language: language);
      await tester.pumpAndSettle();
    }

    Future<void> flip(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(StoryNameCard.switchKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StoryNameCard.switchKey));
      await tester.pumpAndSettle();
    }

    Switch toggle(WidgetTester tester) =>
        tester.widget<Switch>(find.byType(Switch));

    testWidgets('der Schalter ist aus, sagt was er tut, und die Vorschau '
        'zeigt sofort den Namen', (tester) async {
      await open(tester);
      expect(toggle(tester).value, isFalse);
      expect(find.text('Mit meinem Namen'), findsOneWidget);
      expect(find.text('Ohne Namen'), findsOneWidget);
      expect(find.textContaining('Erzählt von'), findsNothing);
      expect(
        find.text(
          'Eingeschaltet sehen alle, die deine Geschichte öffnen, deinen '
          'Benutzernamen. Sobald sie erschienen ist, kannst du das jederzeit '
          'ändern.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Blockiert dich jemand'), findsNothing);

      await flip(tester);
      expect(toggle(tester).value, isTrue);
      expect(find.text('Ohne Namen'), findsNothing);
      // Unter dem Titel und am Schalter.
      expect(find.text('Erzählt von anna_9'), findsNWidgets(2));
      expect(find.textContaining('Blockiert dich jemand'), findsOneWidget);

      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
      expect(sent()['show_author_name'], isTrue);
    });

    testWidgets('wieder aus heißt: nichts geht mit', (tester) async {
      await open(tester, isNamed: true);
      expect(toggle(tester).value, isTrue);
      await flip(tester);
      expect(find.textContaining('Erzählt von'), findsNothing);
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
      expect(sent(), isNot(contains('show_author_name')));
    });

    testWidgets('der Betrag kommt vom Server, bei 0 steht nichts da', (
      tester,
    ) async {
      await open(tester);
      expect(find.text(coins), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        terms: const StoryTerms(canShowName: true, approvalCoins: 0),
      );
      expect(find.textContaining(RegExp('Coin|Münz')), findsNothing);
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets('ein einzelner Coin steht in der Einzahl', (tester) async {
      await open(
        tester,
        terms: const StoryTerms(canShowName: false, approvalCoins: 1),
      );
      expect(
        find.text(
          '1 Coin, wenn jemand aus der Redaktion deine Geschichte freigibt. '
          'Für selbst freigegebene gibt es keinen.',
        ),
        findsOneWidget,
      );
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('auf Englisch', (tester) async {
      await open(tester, language: AppLanguage.en, isNamed: true);
      expect(find.text('Told by anna_9'), findsNWidgets(2));
      expect(
        find.text(
          '37 coins when one of our editors approves your story. You don’t '
          'get any for approving your own.',
        ),
        findsOneWidget,
      );
    });

    Future<void> send(WidgetTester tester) async {
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
    }

    testWidgets('kann der Server beides nicht, ist alles wie vorher', (
      tester,
    ) async {
      for (final StoryTerms? terms in <StoryTerms?>[null, StoryTerms.none]) {
        await open(tester, terms: terms, isNamed: terms != null);
        expect(find.byType(Switch), findsNothing);
        expect(find.textContaining('Erzählt von'), findsNothing);
        expect(find.textContaining(RegExp('Coin|Münz')), findsNothing);
        await send(tester);
        expect(phone.server.payloads.last, isNot(contains('show_author_name')));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('fehlt die Auskunft und der Name ist an, steht der Schalter '
        'da, und genau das geht hinaus', (tester) async {
      await open(tester, terms: null, isNamed: true);
      expect(toggle(tester).value, isTrue);
      expect(find.text('Erzählt von anna_9'), findsNWidgets(2));
      await send(tester);
      expect(sent()['show_author_name'], isTrue);
    });

    testWidgets('ohne Auskunft ausgeschaltet, bleibt der Schalter stehen und '
        'der Name weg', (tester) async {
      await open(tester, terms: null, isNamed: true);
      await flip(tester);
      expect(toggle(tester).value, isFalse);
      await send(tester);
      expect(sent(), isNot(contains('show_author_name')));
    });

    testWidgets('ging die Frage unterwegs verloren, fragt die Vorschau noch '
        'einmal', (tester) async {
      phone.write(step: StoryStep.title, title: 'Klavier', body: story);
      await phone.pump(tester);
      await tester.pumpAndSettle();
      phone.server.termsAnswer = both;
      await tester.tap(find.byKey(CreatorName.nextKey));
      await tester.pumpAndSettle();
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets('ohne Benutzernamen gibt es nichts zu zeigen; ist er nur '
        'nicht geladen, bleibt der Schalter', (tester) async {
      phone.username = const AsyncData<String?>(null);
      await open(tester);
      expect(find.byType(Switch), findsNothing);
      await tester.pumpWidget(const SizedBox());
      phone.username = const AsyncLoading<String?>();
      await open(tester, isNamed: true);
      expect(find.byType(Switch), findsOneWidget);
      expect(find.text('Mit deinem Benutzernamen'), findsOneWidget);
      expect(find.textContaining('Erzählt von'), findsNothing);
    });

    testWidgets('während des Sendens steht der Schalter still', (tester) async {
      await open(tester);
      final Completer<void> gate = Completer<void>();
      phone.server.hold = gate.future;
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pump();
      expect(toggle(tester).onChanged, isNull);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('ein Vorleser hört Namen und Stellung in einem', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await open(tester);
      final Finder row = find.bySemanticsLabel(RegExp('^Mit meinem Namen'));
      expect(row, findsOneWidget);
      expect(
        tester.getSemantics(row),
        isSemantics(
          hasToggledState: true,
          isToggled: false,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });
  });

  testWidgets('vom Ort bis zum Abschicken, nur mit dem, was Pflicht ist', (
    tester,
  ) async {
    await phone.pump(tester);
    await phone.drag(tester, CreatorHarness.cameraAt(48.2, 11.6));
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();

    // Ohne genug Text kein Weiter, und die App sagt, was fehlt.
    expect(find.text('Was ist hier passiert?'), findsOneWidget);
    expect(find.text('Ein paar ehrliche Sätze reichen.'), findsOneWidget);
    await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'x' * 79);
    await tester.pumpAndSettle();
    const String more = 'Noch ein, zwei Sätze, dann geht es weiter.';
    expect(find.text(more), findsOneWidget);
    await tester.tap(find.byKey(CreatorWrite.nextKey));
    await tester.pumpAndSettle();
    expect(find.byKey(CreatorName.titleKey), findsNothing);
    await tester.enterText(find.byKey(CreatorWrite.bodyKey), story);
    await tester.pumpAndSettle();
    expect(find.text(more), findsNothing);
    await tester.tap(find.byKey(CreatorWrite.nextKey));
    await tester.pumpAndSettle();

    // Der Titel ist Pflicht, Quelle und Kategorie nicht.
    expect(find.text('Ein Titel fehlt noch.'), findsOneWidget);
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();
    expect(find.byType(FactStoryPreview), findsNothing);
    await tester.enterText(
      find.byKey(CreatorName.titleKey),
      'Das Klavier\nim Hof',
    );
    await tester.pumpAndSettle();
    expect(find.text('Ein Titel fehlt noch.'), findsNothing);
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();

    expect(find.byType(FactStoryPreview), findsOneWidget);
    expect(find.text('Das Klavier im Hof'), findsOneWidget);
    expect(find.text('Die Kategorie wählt die Redaktion.'), findsOneWidget);
    expect(
      find.text('Nach der Freigabe sehen alle diesen Ort auf der Karte.'),
      findsOneWidget,
    );
    // Weder Münzen noch Namensschalter, solange der Server beides nicht kann.
    expect(find.textContaining(RegExp('Coin|Münz')), findsNothing);
    expect(find.byType(Switch), findsNothing);

    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(phone.server.calls.map((String c) => c.split(' ').first), <String>[
      'save',
      'submit',
    ]);
    expect(sent().containsKey('category_id'), isFalse);
    expect(sent()['sources'], isEmpty);
    expect(sent()['city_id'], 'muc');
    expect(sent()['latitude'], 48.2);
    expect(find.text('Deine Geschichte ist unterwegs.'), findsOneWidget);
    expect(find.text('Wird geprüft'), findsOneWidget);
    expect(phone.store.read('anna'), isNull);
    await tester.tap(find.byKey(CreatorSent.storiesKey));
    await tester.tap(find.byKey(CreatorSent.doneKey));
    expect(phone.events, <String>['stories', 'close']);
  });

  testWidgets('Quelle und Kategorie gehen mit, ein zweiter Tipp nimmt die '
      'Kategorie zurück', (tester) async {
    phone.write(step: StoryStep.title, title: 'Klavier', body: story);
    await phone.pump(tester);
    // Alle elf stehen da, ohne zu wischen, und jeder hat gleich viel Platz,
    // auch in der letzten, nicht vollen Reihe.
    for (final String id in creatorCategoryIds) {
      expect(find.byKey(CreatorName.categoryKey(id)), findsOneWidget);
    }
    expect(find.byKey(CreatorName.categoryKey('nat')), findsNothing);
    expect(<double>{
      for (final String id in creatorCategoryIds)
        tester
            .getSize(find.byKey(CreatorName.categoryKey(id)))
            .width
            .roundToDouble(),
    }, hasLength(1));
    await tester.ensureVisible(find.byKey(CreatorName.categoryKey('arch')));
    await tester.tap(find.byKey(CreatorName.categoryKey('arch')));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(CreatorName.categoryKey('arch'))),
      isSemantics(isChecked: true),
    );
    await tester.tap(find.byKey(CreatorName.categoryKey('arch')));
    await tester.pumpAndSettle();
    expect(phone.store.read('anna')?['category_id'], isNull);
    await tester.tap(find.byKey(CreatorName.categoryKey('arch')));
    await tester.enterText(find.byKey(CreatorName.sourceKey), 'Von Oma');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();
    expect(find.text('Architektur'), findsOneWidget);
    expect(find.text('Von Oma'), findsOneWidget);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(sent()['category_id'], 'arch');
    expect(phone.server.payloads.single, contains('"citation":"Von Oma"'));
  });

  testWidgets('scheitert das Senden, bleibt alles, es gibt einen Satz und der '
      'zweite Versuch legt nichts doppelt an', (tester) async {
    phone.server.failSubmit = SubmissionFailureKind.unavailable;
    phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
    await phone.pump(tester);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Das Senden hat nicht geklappt.'),
      findsOneWidget,
    );
    expect(find.text('Klavier'), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    phone.server.failSubmit = null;
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(phone.server.created, 1);
    expect(find.text('Deine Geschichte ist unterwegs.'), findsOneWidget);
  });

  testWidgets('ist die frühere Fassung schon erschienen, sagt es die letzte '
      'Seite, auch ob der Name dabeisteht', (tester) async {
    phone.server.failSubmit = SubmissionFailureKind.unavailable;
    phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
    await phone.pump(tester);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    phone.server
      ..failSubmit = null
      ..put('s1', SubmissionState.approved, version: 3)
      ..stories['s1'] = const MyStory(
        id: 's1',
        state: SubmissionState.approved,
        title: 'Klavier',
        body: story,
        factId: 7,
      );
    await tester.tap(find.byKey(CreatorTopBar.backKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(CreatorName.titleKey), 'Der Flügel');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(phone.server.payloads.single, contains('Klavier'));
    expect(find.text('Deine Geschichte ist schon erschienen.'), findsOneWidget);
    expect(find.textContaining('in der früheren Fassung'), findsOneWidget);
    expect(find.textContaining('Dein Name steht nicht dabei.'), findsOneWidget);
    // Nichts liegt mehr bei der Redaktion.
    expect(find.textContaining('liest sie die Redaktion'), findsNothing);
    expect(find.text('Wird geprüft'), findsNothing);

    // Der geänderte Text ist noch da, und man kann ihn mitnehmen.
    final List<String> copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add(
            (call.arguments as Map<Object?, Object?>)['text']! as String,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    expect(find.textContaining('Danach ist er weg.'), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    await tester.tap(find.byKey(CreatorSent.copyKey));
    await tester.pumpAndSettle();
    expect(copied, <String>['Der Flügel\n\n$story']);
    expect(find.text('Text kopiert'), findsOneWidget);
    expect(phone.store.read('anna')?['title'], 'Der Flügel');
    await tester.tap(find.byKey(CreatorSent.doneKey));
    await tester.pumpAndSettle();
    expect(phone.store.read('anna'), isNull);
    expect(phone.events, <String>['close']);
  });

  testWidgets('kam sie inzwischen zurück, steht der Grund da, der Text bleibt, '
      'und abschicken geht noch einmal (E-316)', (tester) async {
    phone.server.failSubmit = SubmissionFailureKind.unavailable;
    phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
    await phone.pump(tester, isRouted: true);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    phone.server
      ..failSubmit = null
      ..put('s1', SubmissionState.rejected, version: 3)
      ..stories['s1'] = const MyStory(
        id: 's1',
        state: SubmissionState.rejected,
        title: 'Klavier',
        body: story,
        reviewNote: 'Wann war das?',
      );
    await tester.tap(find.byKey(CreatorTopBar.backKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(CreatorName.titleKey), 'Der Flügel');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(find.text('Deine Geschichte kam zurück'), findsOneWidget);
    expect(find.text('Wann war das?'), findsOneWidget);
    // Der Griff des Textfelds läge sonst über dem Fenster.
    expect(
      find.byWidgetPredicate(
        (Widget widget) => '${widget.runtimeType}' == '_SelectionHandleOverlay',
      ),
      findsNothing,
    );
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();

    // Wie beim Überarbeiten: am Text, mit dem Hinweis daneben.
    expect(find.byKey(CreatorWrite.noteKey), findsOneWidget);
    await tester.tap(find.byKey(CreatorWrite.nextKey));
    await tester.pumpAndSettle();
    expect(find.text('Der Flügel'), findsOneWidget);
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(phone.server.submitted, 1);
    expect(
      jsonDecode(phone.server.payloads.last),
      containsPair('revises_submission_id', 's1'),
    );
  });

  testWidgets('die Sprache des Textes steht mit dem ersten Zeichen fest', (
    tester,
  ) async {
    phone.write(step: StoryStep.write);
    await phone.pump(tester, language: AppLanguage.en);
    await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'A');
    await tester.pumpAndSettle();
    expect(phone.store.read('anna')?['language_code'], 'en');
    await tester.enterText(find.byKey(CreatorWrite.bodyKey), '');
    await tester.pumpAndSettle();
    expect(phone.store.read('anna')?['language_code'], isNull);
  });

  for (final bool byGesture in <bool>[false, true]) {
    testWidgets('während des Sendens kommt man hinaus, der Entwurf bleibt und '
        'der Versuch auch${byGesture ? ' (Geste)' : ''}', (tester) async {
      final Completer<void> gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) {
          gate.complete();
        }
      });
      phone.server.hold = gate.future;
      phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
      await phone.pump(tester);
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pump();
      if (byGesture) {
        await phone.systemBack(tester);
      } else {
        await tester.tap(find.byKey(CreatorTopBar.closeKey));
      }
      expect(phone.events, <String>['close']);
      expect(phone.store.read('anna')?['title'], 'Klavier');
      expect(phone.store.read('anna')?['attempt'], isNotNull);
    });
  }

  testWidgets('während des Sendens ändert nichts den Entwurf', (tester) async {
    final Completer<void> gate = Completer<void>();
    phone.server.hold = gate.future;
    phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
    await phone.pump(tester);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pump();
    await tester.ensureVisible(find.byKey(CreatorPreview.placeKey));
    await tester.pump();
    await tester.tap(find.byKey(CreatorPreview.placeKey), warnIfMissed: false);
    await tester.pump();
    expect(find.byKey(CreatorPreview.sendKey), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Deine Geschichte ist unterwegs.'), findsOneWidget);
  });

  testWidgets('Zurück geht einen Schritt zurück und verliert nichts', (
    tester,
  ) async {
    phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
    await phone.pump(tester);
    await phone.systemBack(tester);
    expect(find.widgetWithText(TextField, 'Klavier'), findsOneWidget);
    await tester.tap(find.byKey(CreatorTopBar.backKey));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, story), findsOneWidget);
    await phone.systemBack(tester);
    expect(find.text('Diesen Ort nehmen'), findsOneWidget);
    await phone.systemBack(tester);
    expect(find.text('davor'), findsOneWidget);
    expect(phone.store.read('anna')?['body'], story);
  });

  testWidgets(
    'Wischen vom Rand geht einen Schritt zurück und verliert nichts',
    (tester) async {
      phone.write(step: StoryStep.write, title: 'Klavier');
      await phone.pump(tester, isNormalPage: true);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), story);
      await tester.pumpAndSettle();
      Future<void> swipe() async {
        await tester.flingFrom(
          const Offset(5, 500),
          const Offset(250, 0),
          1000,
        );
        await tester.pumpAndSettle();
      }

      await swipe();
      expect(find.text('Diesen Ort nehmen'), findsOneWidget);
      expect(phone.store.read('anna')?['body'], story);
      // Beim Ort darf die Seite zu, der Entwurf liegt im Speicher.
      await swipe();
      expect(find.text('davor'), findsOneWidget);
      expect(phone.store.read('anna')?['body'], story);
      expect(phone.store.read('anna')?['title'], 'Klavier');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('„Ort ändern“ führt zur Karte und danach zurück zur Vorschau', (
    tester,
  ) async {
    phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
    await phone.pump(tester);
    await tester.ensureVisible(find.byKey(CreatorPreview.placeKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorPreview.placeKey));
    await tester.pumpAndSettle();
    await phone.drag(tester, CreatorHarness.cameraAt(48.3, 11.7));
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(find.byType(FactStoryPreview), findsOneWidget);
    expect(phone.storedPlace?.latitude, 48.3);
  });

  testWidgets('„Ort ändern“ und dann Zurück: es gilt wieder der alte Ort', (
    tester,
  ) async {
    phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
    await phone.pump(tester);
    for (final bool byGesture in <bool>[false, true]) {
      await tester.ensureVisible(find.byKey(CreatorPreview.placeKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CreatorPreview.placeKey));
      await tester.pumpAndSettle();
      await phone.drag(tester, CreatorHarness.cameraAt(48.3, 11.7));
      if (byGesture) {
        await phone.systemBack(tester);
      } else {
        await tester.tap(find.byKey(CreatorTopBar.backKey));
        await tester.pumpAndSettle();
      }
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FactStoryPreview), findsOneWidget);
      expect(
        phone.storedPlace,
        const StoryPlace(latitude: 48.1, longitude: 11.5, name: 'Klenzestraße'),
      );
      // Und die Karte steht auch wieder dort.
      expect(phone.picker.view.center.latitude, 48.1);
    }
  });

  testWidgets('der alte Ort behält beim Zurück auch dann seinen Namen, wenn '
      'die Karte woanders anfing', (tester) async {
    phone
      ..write(step: StoryStep.preview, title: 'Klavier', body: story)
      ..spotName = (name: 'Zeil', kind: MapSpotNameKind.street);
    await phone.pump(tester);
    Future<void> change(double lat) async {
      await tester.ensureVisible(find.byKey(CreatorPreview.placeKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CreatorPreview.placeKey));
      await tester.pumpAndSettle();
      await phone.drag(tester, CreatorHarness.cameraAt(lat, 11.7));
      await tester.pump(const Duration(seconds: 1));
    }

    await change(48.3);
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    final StoryPlace? taken = phone.storedPlace;
    expect(taken?.name, contains('Zeil'));

    await change(48.4);
    // Der Name ist beim Ausblenden noch nicht gelesen.
    phone.spotName = null;
    // Die Karte fährt zurück, während der Schritt schon ausblendet. Er darf
    // dabei nichts mehr eintragen.
    await tester.tap(find.byKey(CreatorTopBar.backKey));
    await tester.pumpAndSettle();
    expect(phone.storedPlace, taken);
  });

  testWidgets('nach dem Senden sind Uhr und Akku auf der hellen Karte dunkel, '
      'auf der dunklen hell', (tester) async {
    for (final (ThemeData theme, SystemUiOverlayStyle style)
        in <(ThemeData, SystemUiOverlayStyle)>[
          (FactTheme.light(), SystemUiOverlayStyle.dark),
          (FactTheme.dark(), SystemUiOverlayStyle.light),
        ]) {
      phone = CreatorHarness()
        ..write(step: StoryStep.preview, title: 'Klavier', body: story);
      await phone.pump(tester, theme: theme);
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(SystemChrome.latestStyle, style, reason: 'steigt');
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle, style, reason: 'oben');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('beim Ausblenden nach dem Senden bleibt die Vorschau, wie sie '
      'war', (tester) async {
    phone.write(
      step: StoryStep.preview,
      title: 'Klavier',
      body: story,
      category: 'myth',
    );
    await phone.pump(tester);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(phone.store.read('anna'), isNull);
    expect(find.byType(FactStoryPreview), findsOneWidget);
    expect(find.text('Klavier'), findsOneWidget);
    expect(find.text('Die Kategorie wählt die Redaktion.'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(FactStoryPreview), findsNothing);
  });

  testWidgets('die Vorschau trägt den Ballon der Kategorie im Kopf', (
    tester,
  ) async {
    phone.write(
      step: StoryStep.preview,
      title: 'Klavier',
      body: story,
      category: 'myth',
    );
    await phone.pump(tester);
    final CreatorBalloon balloon = tester.widget(
      find.descendant(
        of: find.byType(FactStoryPreview),
        matching: find.byType(CreatorBalloon),
      ),
    );
    expect(balloon.category?.id, 'myth');
  });

  testWidgets('beim Titel steht „Ansehen“ über der Tastatur, und darunter, '
      'wofür die Quelle ist', (tester) async {
    phone.write(step: StoryStep.title, title: 'Klavier', body: story);
    await phone.pump(tester, keyboard: 336);
    expect(
      find.text('Deine Antwort steht später als Quelle bei der Geschichte.'),
      findsOneWidget,
    );
    final Rect next = tester.getRect(find.byKey(CreatorName.nextKey));
    expect(next.bottom, lessThanOrEqualTo(844 - 336));
    expect(next.width, lessThan(200));
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();
    expect(find.byType(FactStoryPreview), findsOneWidget);
  });

  testWidgets('der Gast findet die Anmeldung unten, auch bei 320 Punkten und '
      'doppelter Schrift', (tester) async {
    await phone.pump(
      tester,
      account: null,
      size: const Size(320, 568),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final Finder button = find.text('Anmelden oder Konto erstellen');
    expect(button.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(button).dy, greaterThan(480));
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('auch bei Schrift 3,0 auf 320 Punkten steht jeder Anstoß ganz '
        'da, ${language.code} (E-770)', (tester) async {
      phone.write(step: StoryStep.write);
      await phone.pump(
        tester,
        size: const Size(320, 1600),
        textScale: 3,
        language: language,
      );
      expect(find.byType(ActionChip), findsWidgets);
      expect(labelsCutOff(), isEmpty);
      for (final Element chip in find.byType(ActionChip).evaluate()) {
        expectNoBrokenWords(tester, within: find.byWidget(chip.widget));
      }
    });
  }

  testWidgets('Uhr und Akku bleiben in der Vorschau lesbar: hell über dem '
      'Kopf, dunkel über dem Text', (tester) async {
    phone.write(
      step: StoryStep.preview,
      title: 'Klavier',
      body: List<String>.filled(12, story).join(' '),
    );
    await phone.pump(tester);
    expect(SystemChrome.latestStyle, SystemUiOverlayStyle.light);
    // Kurz nach dem Kopf liegt er noch unter der Uhr, aber hinter dem Schleier.
    for (final double by in <double>[120, 300]) {
      await tester.drag(find.byType(FactStoryPreview), Offset(0, -by));
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle, SystemUiOverlayStyle.dark);
    }
  });

  testWidgets('ein Text über 64 KB: ein Satz statt eines Fehlers', (
    tester,
  ) async {
    phone.write(step: StoryStep.preview, title: 'T', body: 'ä' * 33000);
    await phone.pump(tester);
    expect(find.textContaining('zu lang zum Senden'), findsOneWidget);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(phone.server.calls, isEmpty);
  });

  group('Schreiben hat Vorrang', () {
    testWidgets('drei Zeilen lassen den Ballon groß, die vierte schickt ihn in '
        'die Kopfzeile, und dort bleibt er', (tester) async {
      phone.write(step: StoryStep.write);
      await phone.pump(tester);
      expect(headOf(tester), greaterThan(60));
      expect(find.byType(MapAttribution).hitTestable(), findsOneWidget);
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'a\nb\nc');
      await tester.pumpAndSettle();
      expect(headOf(tester), greaterThan(60));
      final double before = tester
          .getTopLeft(find.byKey(CreatorWrite.bodyKey))
          .dy;
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'a\nb\nc\nd');
      await tester.pumpAndSettle();
      expect(headOf(tester), 30);
      expect(find.byType(MapAttribution), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(CreatorWrite.bodyKey)).dy,
        lessThan(before - 100),
      );
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'a');
      await tester.pumpAndSettle();
      expect(headOf(tester), 30);
    });

    testWidgets('dabei bleibt das Textfeld dasselbe, sonst gehen beim Tippen '
        'Buchstaben verloren (E-1011)', (tester) async {
      phone.write(step: StoryStep.write);
      await phone.pump(tester);
      final Finder field = find.descendant(
        of: find.byKey(CreatorWrite.bodyKey),
        matching: find.byType(EditableText),
      );
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'a\nb\nc');
      await tester.pumpAndSettle();
      final State<StatefulWidget> before = tester.state(field);
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'a\nb\nc\nd');
      await tester.pumpAndSettle();
      expect(tester.state(field), same(before));
    });

    testWidgets('jeder Anstoß ist ganz zu lesen oder gar nicht da', (
      tester,
    ) async {
      for (final (Size size, double scale, double keyboard)
          in <(Size, double, double)>[
            (const Size(390, 844), 1, 0),
            (const Size(390, 844), 1, 336),
            (const Size(320, 568), 1, 0),
            (const Size(320, 568), 1, 260),
            (const Size(320, 568), 2, 0),
            (const Size(320, 568), 2, 260),
            (const Size(390, 844), 2, 336),
          ]) {
        phone = CreatorHarness()..write(step: StoryStep.write, body: story);
        await phone.pump(
          tester,
          size: size,
          textScale: scale,
          keyboard: keyboard,
        );
        await tester.pumpAndSettle();
        final String where = '$size $scale $keyboard';
        expect(tester.takeException(), isNull, reason: where);
        for (final String question in <String>[
          'creator.write.who',
          'creator.write.today',
        ]) {
          final Finder prompt = find.byKey(CreatorWrite.promptKey(question));
          if (prompt.evaluate().isEmpty) {
            expect(keyboard, greaterThan(0), reason: where);
            continue;
          }
          final Rect box = tester.getRect(prompt);
          expect(box.left, greaterThanOrEqualTo(0), reason: where);
          expect(box.right, lessThanOrEqualTo(size.width), reason: where);
          expect(
            box.bottom,
            lessThanOrEqualTo(
              tester.getRect(find.byKey(CreatorWrite.nextKey)).top + 1,
            ),
            reason: where,
          );
          final RenderParagraph text = tester.renderObject(
            find.descendant(of: prompt, matching: find.byType(RichText)),
          );
          expect(text.didExceedMaxLines, isFalse, reason: where);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('ein getippter Anstoß wird vorgelesen', (tester) async {
      phone.write(step: StoryStep.write);
      await phone.pump(tester);
      await tester.tap(find.byKey(CreatorWrite.promptKey('creator.write.who')));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(CreatorHeadline),
            matching: find.text('Wer war dabei?'),
          ),
        ),
        isSemantics(isLiveRegion: true, isHeader: true),
      );
    });

    testWidgets('jeder Satz macht den Ballon etwas größer', (tester) async {
      phone.write(step: StoryStep.write);
      await phone.pump(tester);
      final double empty = headOf(tester);
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'Eins. Zwei.');
      await tester.pumpAndSettle();
      expect(headOf(tester), empty + 12);
    });

    testWidgets('ein Anstoß tauscht die Frage und schreibt nichts in den '
        'Text', (tester) async {
      phone.write(step: StoryStep.write, body: 'Kurz.');
      await phone.pump(tester);
      await tester.tap(
        find.byKey(CreatorWrite.promptKey('creator.write.today')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<CreatorHeadline>(find.byType(CreatorHeadline)).text,
        'Was sieht man heute noch davon?',
      );
      expect(
        find.byKey(CreatorWrite.promptKey('creator.write.what')),
        findsOneWidget,
      );
      expect(phone.store.read('anna')?['body'], 'Kurz.');
    });

    for (final (String name, Size size, double scale, double keyboard)
        in <(String, Size, double, double)>[
          ('390 Punkte', const Size(390, 844), 1, 336),
          ('320 Punkte', const Size(320, 568), 1, 260),
          ('320 Punkte, doppelte Schrift', const Size(320, 568), 2, 260),
        ]) {
      testWidgets('$name, Tastatur offen: Text und Weiter sind über ihr', (
        tester,
      ) async {
        phone.write(step: StoryStep.write, body: story);
        await phone.pump(
          tester,
          size: size,
          textScale: scale,
          keyboard: keyboard,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final Rect text = tester.getRect(find.byKey(CreatorWrite.bodyKey));
        // Mindestens zwei Zeilen zum Schreiben.
        expect(text.height, greaterThan(2 * 17 * 1.45 * scale));
        // Auch solange noch etwas fehlt und ein Satz das sagt.
        await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'Im Hof.');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byKey(CreatorWrite.bodyKey)).height,
          greaterThan(2 * 17 * 1.45 * scale),
        );
        if (scale == 2) {
          // Ganz eng nimmt der Satz dem Text keinen Platz weg.
          expect(find.textContaining('Noch ein, zwei Sätze'), findsNothing);
        }
        await tester.enterText(find.byKey(CreatorWrite.bodyKey), story);
        await tester.pumpAndSettle();
        final Rect next = tester.getRect(find.byKey(CreatorWrite.nextKey));
        expect(next.bottom, lessThanOrEqualTo(size.height - keyboard));
        await tester.tap(find.byKey(CreatorWrite.nextKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CreatorName.titleKey), findsOneWidget);
      });
    }
  });

  testWidgets('bei reduzierter Bewegung ist der Ballon sofort oben', (
    tester,
  ) async {
    phone.write(
      step: StoryStep.preview,
      title: 'Klavier',
      body: story,
      category: 'myth',
    );
    await phone.pump(tester, stillness: true);
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pump();
    await tester.pump();
    final CreatorBalloon balloon = tester.widget(find.byType(CreatorBalloon));
    expect(balloon.rise, CreatorSent.height);
    expect(balloon.paleness, 1);
    // Er trägt die Kategorie, obwohl der Entwurf schon leer ist.
    expect(balloon.category?.id, 'myth');
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('hell', FactTheme.light()),
    ('dunkel', FactTheme.dark()),
  ]) {
    for (final (AppLanguage language, Size size, double scale)
        in <(AppLanguage, Size, double)>[
          (AppLanguage.de, const Size(390, 844), 1),
          (AppLanguage.de, const Size(320, 568), 2),
          (AppLanguage.en, const Size(320, 568), 2),
        ]) {
      testWidgets('$name, ${language.code}, ${size.width.round()} Punkte, '
          'Schrift $scale: jeder Schritt passt und ist zugänglich', (
        tester,
      ) async {
        phone.server.termsAnswer = const StoryTerms(
          canShowName: true,
          approvalCoins: 37,
        );
        phone.write(
          step: StoryStep.write,
          title: 'Klavier',
          body: story,
          isNamed: true,
        );
        await phone.pump(
          tester,
          theme: theme,
          language: language,
          size: size,
          textScale: scale,
        );
        int cards = 0;
        for (final Key next in <Key>[
          CreatorWrite.nextKey,
          CreatorName.nextKey,
          CreatorPreview.sendKey,
          CreatorSent.storiesKey,
        ]) {
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Die Schlüssel der Schritte sind gleich, die Karte gibt es nur einmal.
          if (find.byType(StoryNameCard).evaluate().isNotEmpty) {
            cards++;
            await tester.ensureVisible(find.byKey(StoryNameCard.switchKey));
            await tester.pumpAndSettle();
            await expectMeetsGuidelines(
              tester,
              skip: guidelinesAwaitingDecision,
            );
          }
          await tester.ensureVisible(find.byKey(next));
          await tester.pumpAndSettle();
          expect(find.byKey(next).hitTestable(), findsOneWidget);
          await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
          await tester.tap(find.byKey(next));
        }
        expect(cards, 1);
        await tester.ensureVisible(find.byKey(CreatorSent.doneKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CreatorSent.doneKey).hitTestable(), findsOneWidget);
        expect(find.byType(MapAttribution).hitTestable(), findsOneWidget);
      });
    }

    testWidgets('Barrierefreiheit $name: Meine Geschichten und Hinweis', (
      tester,
    ) async {
      phone.server.list = <MySubmission>[
        for (final SubmissionState state in SubmissionState.values)
          MySubmission(
            id: state.name,
            state: state,
            createdAt: DateTime.utc(2026, 12, 19),
            title: state == SubmissionState.draft
                ? null
                : 'Titel ${state.name}',
            reviewNote: state == SubmissionState.rejected ? 'Ohne Beleg' : null,
          ),
      ];
      await phone.pump(
        tester,
        theme: theme,
        child: ListView(
          children: <Widget>[
            CreatorProfileHint(onOpen: () => phone.events.add('open')),
            stories(),
          ],
        ),
      );
      expect(find.text('Ohne Titel'), findsOneWidget);
      expect(find.text('Ohne Beleg'), findsOneWidget);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  }

  testWidgets('Meine Geschichten: Neues steht in der Zeile, zu der es '
      'gehört (P129d)', (tester) async {
    phone.server.list = <MySubmission>[
      for (final String id in <String>['s1', 's2'])
        MySubmission(
          id: id,
          state: SubmissionState.approved,
          createdAt: DateTime.utc(2026, 12, 19),
          title: 'T $id',
        ),
    ];
    await phone.pump(
      tester,
      child: MyStoriesSection(
        onOpen: (_) {},
        onRevise: (_) {},
        onContinue: (_) {},
        newsOf: (String id) => id == 's1' ? '2 neue Kommentare' : null,
      ),
    );
    expect(
      find.descendant(
        of: find.byKey(MyStoriesSection.rowKey('s1')),
        matching: find.text('2 neue Kommentare'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 neue Kommentare'), findsOneWidget);
  });

  testWidgets('Meine Geschichten: jeder Zustand mit eigenem Wort', (
    tester,
  ) async {
    phone.server.list = <MySubmission>[
      for (final SubmissionState state in SubmissionState.values)
        MySubmission(
          id: state.name,
          state: state,
          createdAt: DateTime.utc(2026, 12, 19),
          title: 'T ${state.name}',
        ),
    ];
    await phone.pump(tester, child: stories(), language: AppLanguage.en);
    for (final String label in <String>[
      'Not sent',
      'Under review',
      'Approved',
      'Back to you',
      'Withdrawn',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('MY STORIES'), findsOneWidget);
  });

  testWidgets('von „abgeschickt“ springt das Reisebuch zu „Meine '
      'Geschichten“, und nur dann', (tester) async {
    phone.server.list = <MySubmission>[
      MySubmission(
        id: 's1',
        state: SubmissionState.submitted,
        createdAt: DateTime.utc(2026, 12, 22),
        title: 'Klavier',
      ),
    ];
    final Widget book = SingleChildScrollView(
      child: Column(
        children: <Widget>[
          const SizedBox(height: 2000),
          stories(),
          const SizedBox(height: 900),
        ],
      ),
    );
    await phone.pump(tester, child: book);
    await tester.pumpAndSettle();
    expect(find.text('MEINE GESCHICHTEN').hitTestable(), findsNothing);
    ProviderScope.containerOf(
      tester.element(find.byType(MyStoriesSection)),
    ).read(creatorStoriesRequestProvider.notifier).request();
    await tester.pumpAndSettle();
    expect(find.text('MEINE GESCHICHTEN').hitTestable(), findsOneWidget);
    // Einmal, danach gehört das Scrollen wieder dem Menschen.
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, 1500),
    );
    await tester.pumpAndSettle();
    expect(find.text('MEINE GESCHICHTEN').hitTestable(), findsNothing);
    // Auch dann, wenn die Liste neu geladen wird.
    ProviderScope.containerOf(
      tester.element(find.byType(MyStoriesSection)),
    ).invalidate(mySubmissionsProvider);
    await tester.pumpAndSettle();
    expect(find.text('MEINE GESCHICHTEN').hitTestable(), findsNothing);
  });

  testWidgets('Meine Geschichten: wer den Reiter wieder aufmacht, sieht den '
      'neuen Stand, und dazwischen verschwindet nichts (E-333)', (
    tester,
  ) async {
    MySubmission piano(SubmissionState state) => MySubmission(
      id: 's1',
      state: state,
      createdAt: DateTime.utc(2026, 12, 22),
      title: 'Klavier',
    );
    phone.server.list = <MySubmission>[piano(SubmissionState.submitted)];
    final ValueNotifier<bool> isOpen = ValueNotifier<bool>(true);
    addTearDown(isOpen.dispose);
    await phone.pump(
      tester,
      child: ValueListenableBuilder<bool>(
        valueListenable: isOpen,
        builder: (_, bool enabled, Widget? child) =>
            TickerMode(enabled: enabled, child: child!),
        child: ListView(children: <Widget>[stories()]),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Wird geprüft'), findsOneWidget);
    // Gerade erst geladen, das Aufgehen fragt nicht noch einmal.
    expect(phone.server.mineLoads, 1);

    Future<void> reopen() async {
      isOpen.value = false;
      await tester.pump();
      isOpen.value = true;
      await tester.pump();
    }

    phone.server.list = <MySubmission>[piano(SubmissionState.approved)];
    await reopen();
    await tester.pumpAndSettle();
    expect(phone.server.mineLoads, 1);

    phone.now = phone.now.add(MyStoriesRefresh.pause);
    final Completer<void> gate = Completer<void>();
    phone.server.holdMine = gate.future;
    await reopen();
    await tester.pump();
    expect(phone.server.mineLoads, 2);
    expect(find.text('Wird geprüft'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Klavier'), findsOneWidget);
    expect(find.text('Wird geprüft'), findsNothing);
    expect(phone.server.mineLoads, 2);
  });

  testWidgets('Meine Geschichten: ein Tipp liest, eine zurückgegebene lässt '
      'sich überarbeiten; der alte Server kann beides nicht', (tester) async {
    MySubmission returned({required bool isReadable}) => MySubmission(
      id: 's9',
      state: SubmissionState.rejected,
      createdAt: DateTime.utc(2026, 12, 22),
      title: 'Klavier',
      categoryId: 'myth',
      reviewNote: 'Wann war das?',
      isReadable: isReadable,
    );
    phone.server.list = <MySubmission>[returned(isReadable: true)];
    await phone.pump(tester, child: ListView(children: <Widget>[stories()]));
    await tester.pumpAndSettle();
    expect(find.text('Wann war das?'), findsOneWidget);
    expect(
      tester.widget<CreatorBalloon>(find.byType(CreatorBalloon)).category?.id,
      'myth',
    );
    await tester.tap(find.text('Klavier'));
    await tester.tap(find.byKey(MyStoriesSection.reviseKey('s9')));
    expect(phone.events, <String>['open s9', 'revise s9']);

    phone.server.list = <MySubmission>[returned(isReadable: false)];
    await phone.signIn(tester, null);
    await phone.signIn(tester, 'anna');
    await tester.pumpAndSettle();
    expect(find.text('Wann war das?'), findsOneWidget);
    expect(find.byKey(MyStoriesSection.reviseKey('s9')), findsNothing);
    await tester.tap(find.text('Klavier'));
    expect(phone.events, hasLength(2));
  });

  testWidgets('Meine Geschichten: schon überarbeitet führt zur neueren '
      'Fassung', (tester) async {
    phone.server.list = <MySubmission>[
      MySubmission(
        id: 's9',
        state: SubmissionState.rejected,
        createdAt: DateTime.utc(2026, 12, 22),
        title: 'Klavier',
        isReadable: true,
        revisedBy: (id: 's10', state: SubmissionState.submitted),
      ),
    ];
    await phone.pump(tester, child: ListView(children: <Widget>[stories()]));
    await tester.pumpAndSettle();
    expect(find.byKey(MyStoriesSection.reviseKey('s9')), findsNothing);
    await tester.tap(find.byKey(MyStoriesSection.newerKey('s9')));
    expect(phone.events, <String>['open s10']);
  });

  for (final (AppLanguage language, Size size, double scale)
      in <(AppLanguage, Size, double)>[
        (AppLanguage.de, const Size(390, 844), 1),
        (AppLanguage.en, const Size(320, 568), 2),
      ]) {
    testWidgets('Meine Geschichten, ${language.code}, Schrift $scale: nie '
        'Abgeschicktes geht weiter oder nach einer Frage weg', (tester) async {
      phone.server
        ..put('s4', SubmissionState.draft)
        ..list = <MySubmission>[
          MySubmission(
            id: 's4',
            state: SubmissionState.draft,
            createdAt: DateTime.utc(2026, 12, 22),
            title: 'Klavier',
            isReadable: true,
          ),
        ];
      await phone.pump(
        tester,
        child: ListView(children: <Widget>[stories()]),
        language: language,
        size: size,
        textScale: scale,
        isRouted: true,
      );
      await tester.pumpAndSettle();
      final Finder remove = find.byKey(MyStoriesSection.removeKey('s4'));
      await tester.tap(find.byKey(MyStoriesSection.continueKey('s4')));
      expect(phone.events, <String>['continue s4']);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);

      // Danebentippen heißt nein.
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.byKey(removeStoryConfirmKey), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(phone.server.stateOf('s4'), SubmissionState.draft);
      expect(find.text('Klavier'), findsOneWidget);

      // Ohne Netz ist sie trotzdem sofort weg.
      phone.server.isOffline = true;
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(removeStoryConfirmKey));
      await tester.pumpAndSettle();
      expect(find.text('Klavier'), findsNothing);
      expect(phone.store.readDiscarded('anna'), <String>{'s4'});
    });
  }

  testWidgets('Meine Geschichten: leer und für den Gast unsichtbar', (
    tester,
  ) async {
    await phone.pump(tester, child: stories());
    expect(find.text('MEINE GESCHICHTEN'), findsNothing);
    await phone.pump(tester, child: stories(), account: null);
    expect(find.text('MEINE GESCHICHTEN'), findsNothing);
  });

  testWidgets('der Einstieg im Profil ist offen, ohne Fundzahl und ohne '
      'Schloss', (tester) async {
    await phone.pump(
      tester,
      account: null,
      child: CreatorProfileHint(onOpen: () => phone.events.add('open')),
    );
    expect(find.textContaining('Freigeschaltet'), findsNothing);
    await tester.tap(find.text('Hier weiß ich was'));
    expect(phone.events, <String>['open']);
  });
}
