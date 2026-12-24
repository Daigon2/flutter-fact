import 'dart:convert';

import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Entwurf, Prüfung und Nutzlast des Creators (P66).
void main() {
  final String eighty = 'x' * 80;

  StoryDraft ready({String? source}) => StoryDraft(
    title: ' Die Glasscherbenvilla ',
    body: '  $eighty  ',
    categoryId: 'hist',
    source: source ?? '',
    place: const StoryPlace(latitude: 48.137, longitude: 11.575),
  );

  group('Prüfung', () {
    test('ein vollständiger Entwurf hat kein Problem', () {
      expect(ready().problem, isNull);
    });

    test('Ort, Geschichte, Titel: in der Reihenfolge der Schritte', () {
      const StoryPlace place = StoryPlace(latitude: 1, longitude: 1);
      expect(const StoryDraft().problem, StoryDraftProblem.place);
      expect(const StoryDraft(place: place).problem, StoryDraftProblem.body);
      expect(
        StoryDraft(place: place, body: eighty, title: '  ').problem,
        StoryDraftProblem.title,
      );
    });

    test('79 Zeichen nach dem Trimmen reichen nicht, 80 schon', () {
      final StoryDraft short = ready().copyWith(body: '   ${'x' * 79}   ');
      expect(short.problem, StoryDraftProblem.body);
      expect(short.bodyLength, 79);
      expect(short.missingLength, 1);
      expect(ready().missingLength, 0);
      expect(ready().copyWith(body: 'x' * 80).problem, isNull);
    });

    test('ein Emoji zählt als ein Zeichen, nicht als zwei', () {
      expect(StoryDraft(body: '😀' * 80).bodyLength, 80);
    });

    test('die Kategorie darf fehlen, eine unbekannte geht nicht hinaus', () {
      for (final StoryDraft draft in <StoryDraft>[
        ready().copyWith(clearCategory: true),
        ready().copyWith(categoryId: 'mond'),
      ]) {
        expect(draft.problem, isNull);
        expect(
          draft.payload(languageCode: 'de').containsKey('category_id'),
          isFalse,
        );
      }
    });

    test('ein Titel über 120 Zeichen ist zu lang', () {
      expect(
        ready().copyWith(title: 'x' * 121).problem,
        StoryDraftProblem.tooLong,
      );
      expect(ready().copyWith(title: 'x' * 120).problem, isNull);
    });
  });

  group('Nutzlast', () {
    test('die Felder, die approve_new_fact_submission kennt', () {
      final Map<String, Object?> payload = ready(
        source: ' Stadtarchiv ',
      ).payload(languageCode: 'de', cityId: 'c1');
      expect(payload, <String, Object?>{
        'city_id': 'c1',
        'category_id': 'hist',
        'latitude': 48.137,
        'longitude': 11.575,
        'texts': <Object?>[
          <String, Object?>{
            'language_code': 'de',
            'title': 'Die Glasscherbenvilla',
            'body': eighty,
          },
        ],
        'sources': <Object?>[
          <String, Object?>{'position': 1, 'citation': 'Stadtarchiv'},
        ],
      });
    });

    test('ohne Stadt und Quelle: kein city_id, leere Quellen', () {
      final Map<String, Object?> payload = ready().payload(languageCode: 'en');
      expect(payload.containsKey('city_id'), isFalse);
      expect(payload['sources'], isEmpty);
    });

    test('Länge wie jsonb::text: Leerzeichen nach Doppelpunkt und Komma', () {
      final Map<String, Object?> sample = <String, Object?>{
        'a': 1,
        'b': <Object?>['ä', 2],
      };
      // jsonb::text schreibt {"a": 1, "b": ["ä", 2]}
      expect(
        jsonbTextBytes(sample),
        utf8.encode('{"a": 1, "b": ["ä", 2]}').length,
      );
    });

    test('über 64 KB ist zu lang, die Grenze des Servers', () {
      final StoryDraft huge = ready().copyWith(source: 'ä' * 33000);
      expect(huge.problemIn(languageCode: 'de'), StoryDraftProblem.tooLong);
      final StoryDraft fits = ready().copyWith(source: 'ä' * 32000);
      expect(fits.problemIn(languageCode: 'de'), isNull);
    });

    test('der Text darf 10000 Zeichen haben, wie auf dem Server (P121)', () {
      for (final (int length, StoryDraftProblem? problem)
          in <(int, StoryDraftProblem?)>[
            (creatorMaxBody, null),
            (creatorMaxBody + 1, StoryDraftProblem.tooLong),
          ]) {
        expect(
          ready().copyWith(body: 'ä' * length).problemIn(languageCode: 'de'),
          problem,
        );
      }
    });
  });

  group('Versuch', () {
    test('derselbe Inhalt behält Kennungen, ein neuer bekommt neue', () {
      int n = 0;
      String ids() => 'op-${n++}';
      final SubmissionAttempt first = SubmissionAttempt.forPayload(
        '{"a": 1}',
        previous: null,
        newId: ids,
      );
      expect(
        SubmissionAttempt.forPayload('{"a": 1}', previous: first, newId: ids),
        same(first),
      );
      final SubmissionAttempt other = SubmissionAttempt.forPayload(
        '{"a": 2}',
        previous: first,
        newId: ids,
      );
      expect(other.saveOperation, isNot(first.saveOperation));
      expect(other.submitOperation, isNot(first.submitOperation));
      expect(other.submissionId, isNull);
    });

    test('nach dem Speichern ändert ein neuer Inhalt dieselbe Einreichung', () {
      int n = 0;
      String ids() => 'op-${n++}';
      final SubmissionAttempt saved = SubmissionAttempt.forPayload(
        '{"a": 1}',
        previous: null,
        newId: ids,
      ).saved(submissionId: 's1', version: 1);
      final SubmissionAttempt next = SubmissionAttempt.forPayload(
        '{"a": 2}',
        previous: saved,
        newId: ids,
      );
      expect(next.submissionId, 's1');
      expect(next.version, 1);
      expect(next.isSaved, isFalse);
    });

    test('übersteht JSON hin und zurück', () {
      final StoryDraft draft = ready(source: 'Q').copyWith(
        step: StoryStep.preview,
        attempt: const SubmissionAttempt(
          payload: '{}',
          saveOperation: 'a',
          submitOperation: 'b',
          submissionId: 's',
          version: 2,
          isSaved: true,
        ),
      );
      expect(StoryDraft.fromJson(draft.toJson()), draft);
      expect(
        StoryDraft.fromJson(<String, Object?>{'step': 'x'}),
        const StoryDraft(),
      );
    });
  });

  group('Überarbeiten (P107)', () {
    const MyStory returned = MyStory(
      id: 's9',
      state: SubmissionState.rejected,
      title: 'Klavier',
      body: 'Es stand hier.',
      languageCode: 'en',
      categoryId: 'myth',
      source: 'Oma',
      place: StoryPlace(latitude: 48.1, longitude: 11.5),
      reviewNote: 'Wann war das?',
    );

    test('übernimmt alles und beginnt beim Text', () {
      final StoryDraft draft = StoryDraft.revising(returned);
      expect(draft.step, StoryStep.write);
      expect(draft.title, 'Klavier');
      expect(draft.body, 'Es stand hier.');
      expect(draft.languageCode, 'en');
      expect(draft.categoryId, 'myth');
      expect(draft.source, 'Oma');
      expect(draft.place, returned.place);
      expect(draft.revision, (id: 's9', note: 'Wann war das?'));
      expect(draft.attempt, isNull);
    });

    test('ohne Ort beginnt es bei der Karte', () {
      final StoryDraft draft = StoryDraft.revising(
        const MyStory(
          id: 's9',
          state: SubmissionState.rejected,
          title: 'Klavier',
          body: 'Es stand hier.',
        ),
      );
      expect(draft.step, StoryStep.place);
      expect(draft.isEmpty, isFalse);
    });

    test('der Verweis geht mit und übersteht Ändern und Speichern', () {
      final StoryDraft draft = StoryDraft.revising(returned)
          .written('Es stand 1998 hier.', languageCode: 'de')
          .copyWith(title: 'Das Klavier');
      expect(draft.payload(languageCode: 'de')['revises_submission_id'], 's9');
      expect(StoryDraft.fromJson(draft.toJson()), draft);
      expect(
        ready().payload(languageCode: 'de'),
        isNot(contains('revises_submission_id')),
      );
    });

    test('ist alles gelöscht, gehört der neue Text nicht mehr zur alten '
        'Geschichte', () {
      StoryDraft body(StoryDraft d, String text) =>
          d.written(text, languageCode: 'de');
      final List<StoryDraft Function(StoryDraft)> clearing =
          <StoryDraft Function(StoryDraft)>[
            (StoryDraft d) => d.copyWith(title: ' '),
            (StoryDraft d) => d.copyWith(source: ''),
            (StoryDraft d) => body(d, ' '),
          ];
      // Gleich, welches Feld als letztes leer wird.
      for (int last = 0; last < clearing.length; last++) {
        StoryDraft draft = StoryDraft.revising(returned);
        for (int i = 1; i <= clearing.length; i++) {
          expect(draft.revision, isNotNull);
          draft = clearing[(last + i) % clearing.length](draft);
        }
        expect(draft.revision, isNull);
        final StoryDraft other = body(
          draft,
          'Etwas ganz anderes.',
        ).copyWith(title: 'Brunnen');
        expect(
          other.payload(languageCode: 'de'),
          isNot(contains('revises_submission_id')),
        );
      }
    });
  });

  group('Name an der Geschichte (P111)', () {
    Map<String, Object?> payload(StoryDraft d, {required bool canShowName}) =>
        d.payload(languageCode: 'de', canShowName: canShowName);

    test('ab Werk aus, und dann steht nichts davon in der Nutzlast', () {
      expect(ready().showsAuthorName, isFalse);
      expect(
        payload(ready(), canShowName: true),
        isNot(contains('show_author_name')),
      );
    });

    test('eingeschaltet geht er mit, aber nur, wenn der Server ihn kennt', () {
      final StoryDraft named = ready().copyWith(showsAuthorName: true);
      expect(payload(named, canShowName: true)['show_author_name'], isTrue);
      expect(
        payload(named, canShowName: false),
        isNot(contains('show_author_name')),
      );
      // Ohne Angabe gilt die vorsichtige Seite.
      expect(
        named.payload(languageCode: 'de'),
        isNot(contains('show_author_name')),
      );
    });

    test('übersteht den Gerätespeicher und Ändern, und zählt beim '
        'Vergleich', () {
      final StoryDraft named = ready().copyWith(showsAuthorName: true);
      expect(named, isNot(ready()));
      expect(StoryDraft.fromJson(named.toJson()), named);
      expect(named.copyWith(title: 'Anders').showsAuthorName, isTrue);
      expect(
        named.written('Anders', languageCode: 'de').showsAuthorName,
        isTrue,
      );
      expect(named.copyWith(showsAuthorName: false), ready());
      // Alles andere als ein klares Ja heißt nein.
      for (final Object? raw in <Object?>[null, 'true', 1]) {
        expect(
          StoryDraft.fromJson(<String, Object?>{
            ...named.toJson(),
            'show_author_name': raw,
          }).showsAuthorName,
          isFalse,
        );
      }
    });

    test('wer alles löscht, schreibt etwas Neues, und dafür hat niemand '
        'zugestimmt', () {
      final StoryDraft named = ready().copyWith(showsAuthorName: true);
      expect(
        named
            .copyWith(title: '')
            .written('', languageCode: 'de')
            .showsAuthorName,
        isFalse,
      );
      expect(
        named
            .written('', languageCode: 'de')
            .copyWith(title: ' ')
            .showsAuthorName,
        isFalse,
      );
    });

    test('Überarbeiten und Weiterschreiben behalten die Wahl', () {
      MyStory story({required bool isNamed}) => MyStory(
        id: 's9',
        state: SubmissionState.rejected,
        title: 'Klavier',
        body: 'Es stand hier.',
        showsAuthorName: isNamed,
      );
      for (final bool isNamed in <bool>[true, false]) {
        expect(
          StoryDraft.revising(story(isNamed: isNamed)).showsAuthorName,
          isNamed,
        );
        expect(
          StoryDraft.continuing(
            story(isNamed: isNamed),
            newId: () => 'op',
          ).showsAuthorName,
          isNamed,
        );
      }
    });
  });

  test('ein Entwurf nur mit Ort enthält noch nichts, was fehlen würde', () {
    const StoryPlace place = StoryPlace(latitude: 1, longitude: 1);
    expect(const StoryDraft(place: place).hasStory, isFalse);
    expect(const StoryDraft(place: place, body: ' ').hasStory, isFalse);
    expect(const StoryDraft(body: 'x').hasStory, isTrue);
    expect(const StoryDraft(title: 'x').hasStory, isTrue);
    expect(const StoryDraft(source: 'x').hasStory, isTrue);
  });
}
