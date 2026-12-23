import 'dart:convert';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device.dart';
import 'support/world.dart';

/// Eine Geschichte erzählen, zurückbekommen, überarbeiten, freigeben, und was
/// andere danach damit tun: sammeln, melden, blockieren.
///
/// Die Tests erzählen einen Ablauf und bauen aufeinander auf.
void creatorContract(World Function() world) {
  late Device frida;
  late Device gustav;
  late StoryDraft draft;
  late String firstId;
  late int factId;

  setUpAll(() async {
    frida = await world().person('frida');
    gustav = await world().person('gustav');
    draft = StoryDraft(
      title: 'Die Tür im Hof "${world().run}"',
      body:
          'Hinter der grünen Tür lag bis 1912 eine Druckerei. '
          'Wer genau hinsieht, findet am Rahmen noch den Haken für die Glocke.',
      languageCode: 'de',
      categoryId: 'hist',
      source: 'Stadtarchiv',
      place: StoryPlace.picked(latitude: 51.5341234, longitude: 9.9357891),
      showsAuthorName: true,
    );
  });

  String payloadOf(StoryDraft story) => jsonEncode(
    story.payload(
      languageCode: 'de',
      cityId: world().city.id.value,
      canShowName: true,
    ),
  );

  Future<SubmissionReceipt> save(StoryDraft story, {String? operation}) =>
      frida.submissions.save(
        frida.id,
        submissionId: null,
        expectedVersion: 0,
        payload: payloadOf(story),
        operation: operation ?? newOperationId(),
      );

  Future<SubmissionReceipt> submit(SubmissionReceipt saved) =>
      frida.submissions.submit(
        frida.id,
        submissionId: saved.submissionId,
        expectedVersion: saved.version,
        operation: newOperationId(),
      );

  Future<SubmissionReceipt> withdraw(SubmissionReceipt now) =>
      frida.submissions.withdraw(
        frida.id,
        submissionId: now.submissionId,
        expectedVersion: now.version,
        operation: newOperationId(),
      );

  Matcher refused(SubmissionFailureKind kind) => throwsA(
    isA<SubmissionFailure>().having(
      (SubmissionFailure f) => f.kind,
      'kind',
      kind,
    ),
  );

  Future<MySubmission> listed(String id) async => (await frida.submissions.mine(
    frida.id,
  )).singleWhere((MySubmission s) => s.id == id);

  Future<Fact?> seenBy(Device device) async {
    final FactBatch batch = await device.facts.fetchFactById(FactId(factId));
    expect(batch.report.defects.map((d) => '$d'), isEmpty);
    return batch.facts.firstOrNull;
  }

  test('der Server verspricht Namen und 50 Münzen', () async {
    final terms = await frida.submissions.terms(frida.id);
    expect(terms.canShowName, isTrue);
    expect(terms.approvalCoins, 50);
  });

  test('speichern, noch einmal senden, ändern und einreichen', () async {
    final String operation = newOperationId();
    final SubmissionReceipt first = await save(draft, operation: operation);
    expect(first.state, SubmissionState.draft);
    expect(first.version, 1);
    final SubmissionReceipt replay = await save(draft, operation: operation);
    expect(replay.submissionId, first.submissionId);
    firstId = first.submissionId;

    final SubmissionReceipt changed = await frida.submissions.save(
      frida.id,
      submissionId: firstId,
      expectedVersion: first.version,
      payload: payloadOf(draft),
      operation: newOperationId(),
    );
    expect(changed.version, 2);
    await expectLater(submit(first), refused(SubmissionFailureKind.conflict));
    expect((await listed(firstId)).isUnsent, isTrue);

    final MyStory saved = await frida.submissions.story(frida.id, firstId);
    expect(saved.title, draft.title);
    expect(saved.body, draft.body);
    expect(saved.source, draft.source);
    expect(saved.categoryId, 'hist');
    expect(saved.place, draft.place);
    expect(saved.showsAuthorName, isTrue);
    expect(saved.saved!.version, 2);
    // Der weitergeschriebene Entwurf schickt dasselbe, was auf dem Server liegt.
    expect(
      jsonDecode(
        payloadOf(StoryDraft.continuing(saved, newId: newOperationId)),
      ),
      jsonDecode(saved.saved!.payload),
    );

    expect((await submit(changed)).state, SubmissionState.submitted);
    final SubmissionReceipt status = await frida.submissions.status(
      frida.id,
      submissionId: firstId,
    );
    expect(status.version, 3);
    final MySubmission waiting = (await frida.submissions.waiting(
      frida.id,
    )).single;
    expect(waiting.title, draft.title);
    expect(waiting.place!.isSameSpot(draft.place!), isTrue);
  });

  test('ein anderes Konto kommt an die Einreichung nicht heran', () async {
    await expectLater(
      gustav.submissions.story(gustav.id, firstId),
      refused(SubmissionFailureKind.account),
    );
    await expectLater(
      gustav.submissions.withdraw(
        gustav.id,
        submissionId: firstId,
        expectedVersion: 3,
        operation: newOperationId(),
      ),
      refused(SubmissionFailureKind.account),
    );
    expect(await gustav.submissions.mine(gustav.id), isEmpty);
  });

  test('zurückgegeben mit Hinweis, genau einmal zu überarbeiten', () async {
    await world().editor.command('transition_submission', <String, Object?>{
      'p_id': firstId,
      'p_action': 'reject',
      'p_note': 'Bitte die Jahreszahl belegen.',
      'p_expected_version': 3,
    });
    final MySubmission returned = await listed(firstId);
    expect(returned.state, SubmissionState.rejected);
    expect(returned.reviewNote, 'Bitte die Jahreszahl belegen.');
    expect(returned.canRevise, isTrue);

    final StoryDraft revised = StoryDraft.revising(
      await frida.submissions.story(frida.id, firstId),
    );
    expect(revised.showsAuthorName, isTrue);
    final SubmissionReceipt second = await save(revised);
    expect((await listed(firstId)).revisedBy, (
      id: second.submissionId,
      state: SubmissionState.draft,
    ));
    expect((await listed(firstId)).canRevise, isFalse);
    await expectLater(save(revised), refused(SubmissionFailureKind.superseded));

    // Zurückgezogen macht den Weg für eine weitere Fassung frei.
    final SubmissionReceipt submitted = await submit(second);
    expect((await withdraw(submitted)).state, SubmissionState.withdrawn);
    expect((await listed(firstId)).canRevise, isTrue);
    await expectLater(
      withdraw(submitted),
      refused(SubmissionFailureKind.conflict),
    );

    final SubmissionReceipt third = await submit(await save(revised));
    final Map<String, Object?> approved = await world().editor.command(
      'approve_new_fact_submission',
      <String, Object?>{
        'p_id': third.submissionId,
        'p_expected_version': third.version,
        'p_quality_score': 2,
        'p_translations': <Object?>[
          <String, Object?>{
            'language_code': 'en',
            'title': 'The door in the courtyard',
            'body': 'Behind the green door was a print shop until 1912.',
          },
        ],
        'p_corrections': null,
        'p_reason': 'Belegt',
      },
    );
    factId = (approved['fact_id']! as num).toInt();
    final MyStory story = await frida.submissions.story(
      frida.id,
      third.submissionId,
    );
    expect(story.state, SubmissionState.approved);
    expect(story.factId, factId);
    expect(story.reviewNote, isNull);
  });

  test('die Freigabe bringt 50 Münzen, und nur der Autorin', () async {
    expect((await frida.progress.read(frida.id)).coinBalance, 50);
    expect((await gustav.progress.read(gustav.id)).coinBalance, 0);
  });

  test('die Geschichte steht auf der Karte, für sie als eigene', () async {
    final Fact mine = (await seenBy(frida))!;
    expect(mine.isMine, isTrue);
    expect(mine.isUserCreated, isTrue);
    expect(mine.authorName, world().usernameOf('frida'));
    expect(mine.contentFor('en').title, 'The door in the courtyard');
    for (final Device other in <Device>[gustav, world().guest]) {
      final Fact fact = (await seenBy(other))!;
      expect(fact.isMine, isFalse);
      expect(fact.authorName, world().usernameOf('frida'));
    }
  });

  test('der Name lässt sich aus- und wieder einschalten', () async {
    Future<bool> show({required bool isShown}) =>
        frida.submissions.setAuthorName(
          frida.id,
          factId: factId,
          isShown: isShown,
          operation: newOperationId(),
        );
    expect(await show(isShown: false), isFalse);
    expect((await seenBy(gustav))!.authorName, isNull);
    expect(await show(isShown: true), isTrue);
    expect((await seenBy(gustav))!.authorName, isNotNull);
    await expectLater(
      gustav.submissions.setAuthorName(
        gustav.id,
        factId: factId,
        isShown: false,
        operation: newOperationId(),
      ),
      refused(SubmissionFailureKind.account),
    );
  });

  test('melden geht einmal je Ziel, doppelt sagt es das', () async {
    final StoryTarget story = StoryTarget(factId);
    expect(
      await gustav.moderation.report(
        story,
        ReportReason.personalData,
        details: ' steht eine Adresse drin ',
      ),
      ReportOutcome.reported,
    );
    expect(
      await gustav.moderation.report(story, ReportReason.spam),
      ReportOutcome.alreadyReported,
    );
    await expectLater(
      gustav.moderation.report(const StoryTarget(999999999), ReportReason.spam),
      _moderationFails(ModerationFailureKind.targetGone),
    );
  });

  test('wer die Person blockiert, liest ihren Namen nicht mehr', () async {
    await frida.collect(world().facts.first);
    final RankedPlayer author = (await frida.leaderboard.own(
      frida.id,
      filter: LeaderboardFilter.initial,
    ))!;
    final PlayerTarget target = PlayerTarget(author.handle);
    expect(
      await gustav.moderation.report(target, ReportReason.impersonation),
      ReportOutcome.reported,
    );
    await gustav.moderation.block(target);
    await gustav.moderation.block(target);

    expect(await gustav.leaderboard.card(author.handle), isNull);
    expect((await seenBy(gustav))!.authorName, isNull);
    expect((await seenBy(world().guest))!.authorName, isNotNull);
    final BlockedEntry entry = (await gustav.moderation.myBlocks()).single;
    expect((entry as BlockedPlayer).username, world().usernameOf('frida'));
    expect(await frida.moderation.myBlocks(), isEmpty);

    await gustav.moderation.unblock(
      entry.blockId,
      operationId: newOperationId(),
    );
    await gustav.moderation.unblock(
      entry.blockId,
      operationId: newOperationId(),
    );
    expect(await gustav.moderation.myBlocks(), isEmpty);
    expect((await seenBy(gustav))!.authorName, isNotNull);
    await expectLater(
      frida.moderation.block(target),
      _moderationFails(ModerationFailureKind.targetGone),
      reason: 'sich selbst blockiert niemand',
    );
  });

  test('wer die Geschichten blockiert, sieht keine mehr davon', () async {
    await gustav.moderation.block(StoryTarget(factId));
    expect(await seenBy(gustav), isNull);
    expect(await seenBy(world().guest), isNotNull);
    final BlockedStoryAuthor entry =
        (await gustav.moderation.myBlocks()).single as BlockedStoryAuthor;
    expect(entry.titleIn('en'), 'The door in the courtyard');
    await gustav.moderation.unblock(
      entry.blockId,
      operationId: newOperationId(),
    );
    expect(await seenBy(gustav), isNotNull);
  });

  test('archiviert bleibt sie im Reisebuch derer, die sie haben', () async {
    final Fact fact = (await seenBy(gustav))!;
    await gustav.collect(fact);
    await gustav.saved.setSaved(
      factId: factId,
      saved: true,
      operationId: newOperationId(),
    );
    final List<Map<String, Object?>> row = await world().editor.client
        .from('facts')
        .select('version')
        .eq('id', factId);
    await world().editor.command('archive_fact', <String, Object?>{
      'p_id': factId,
      'p_expected_version': row.single['version'],
      'p_reason': 'Serververtrag',
    });

    expect(await seenBy(gustav), isNull);
    expect(await gustav.collection.collectedFactIds(gustav.id), <int>[factId]);
    expect(await gustav.saved.savedFactIds(gustav.id), <int>[factId]);
    final FactBatch archived = await gustav.facts.fetchMyArchivedFacts();
    expect(archived.report.defects.map((d) => '$d'), isEmpty);
    expect(archived.facts.single.id.value, factId);
    expect(archived.facts.single.isArchived, isTrue);
    expect(archived.facts.single.authorName, world().usernameOf('frida'));
    expect((await frida.facts.fetchMyArchivedFacts()).facts, isEmpty);

    await expectLater(
      frida.collect(fact),
      throwsA(isA<CollectFactUnavailable>()),
    );
    await gustav.saved.setSaved(
      factId: factId,
      saved: false,
      operationId: newOperationId(),
    );
    expect(await gustav.saved.savedFactIds(gustav.id), isEmpty);
  });

  test('mehr als eine Seite eigener Geschichten kommt vollständig', () async {
    final Device helga = await world().person('helga');
    final int count = 53;
    await Future.wait(<Future<void>>[
      for (int i = 0; i < count; i++)
        helga.submissions.save(
          helga.id,
          submissionId: null,
          expectedVersion: 0,
          payload: payloadOf(draft.copyWith(title: 'Nummer $i')),
          operation: newOperationId(),
        ),
    ]);
    final List<MySubmission> mine = await helga.submissions.mine(helga.id);
    expect(mine.map((MySubmission s) => s.title).toSet(), <String>{
      for (int i = 0; i < count; i++) 'Nummer $i',
    });
  });

  test('was der Server nicht annimmt, heißt ungültig', () async {
    await expectLater(
      frida.submissions.save(
        frida.id,
        submissionId: null,
        expectedVersion: 0,
        payload: jsonEncode(<String, Object?>{'show_author_name': 'ja'}),
        operation: newOperationId(),
      ),
      refused(SubmissionFailureKind.invalid),
    );
  });
}

Matcher _moderationFails(ModerationFailureKind kind) => throwsA(
  isA<ModerationFailure>().having(
    (ModerationFailure f) => f.kind,
    'kind',
    kind,
  ),
);
