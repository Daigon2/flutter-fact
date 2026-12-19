import 'dart:convert';

import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:flutter_test/flutter_test.dart';

/// Entwurf, Prüfung und Nutzlast des Creators (P66).
void main() {
  final String eighty = 'x' * 80;

  StoryDraft ready({String? source}) => StoryDraft(
    title: ' Die Glasscherbenvilla ',
    body: '  $eighty  ',
    categoryId: 'hist',
    source: source ?? '',
  );

  group('Prüfung', () {
    test('ein vollständiger Entwurf hat kein Problem', () {
      expect(ready().problem, isNull);
    });

    test('Titel, Kategorie, Text: in der Reihenfolge der Quelle', () {
      expect(const StoryDraft().problem, StoryDraftProblem.title);
      expect(const StoryDraft(title: 'T').problem, StoryDraftProblem.category);
      expect(
        const StoryDraft(title: 'T', categoryId: 'hist').problem,
        StoryDraftProblem.body,
      );
    });

    test('79 Zeichen nach dem Trimmen reichen nicht, 80 schon', () {
      final StoryDraft short = ready().copyWith(body: '   ${'x' * 79}   ');
      expect(short.problem, StoryDraftProblem.body);
      expect(short.bodyLength, 79);
      expect(ready().copyWith(body: 'x' * 80).problem, isNull);
    });

    test('ein Emoji zählt als ein Zeichen, nicht als zwei', () {
      expect(StoryDraft(body: '😀' * 80).bodyLength, 80);
    });

    test('eine unbekannte Kategorie gilt als nicht gewählt', () {
      expect(
        ready().copyWith(categoryId: 'mond').problem,
        StoryDraftProblem.category,
      );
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
      final Map<String, Object?> payload = ready(source: ' Stadtarchiv ')
          .payload(
            languageCode: 'de',
            latitude: 48.137,
            longitude: 11.575,
            cityId: 'c1',
          );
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
      final Map<String, Object?> payload = ready().payload(
        languageCode: 'en',
        latitude: -33.9,
        longitude: 18.4,
      );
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
      final StoryDraft huge = ready().copyWith(body: 'ä' * 33000);
      expect(
        huge.problemAt(languageCode: 'de', latitude: 1, longitude: 1),
        StoryDraftProblem.tooLong,
      );
      final StoryDraft fits = ready().copyWith(body: 'ä' * 32000);
      expect(
        fits.problemAt(languageCode: 'de', latitude: 1, longitude: 1),
        isNull,
      );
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
        step: 3,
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
}
