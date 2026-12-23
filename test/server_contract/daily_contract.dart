import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/device.dart';
import 'support/world.dart';

/// Die Geschichte des Tages: raten als Gast, antworten mit Konto.
void dailyContract(World Function() world) {
  late Device emil;
  late Device guest;
  late String estimate;
  late String choice;
  late String cityQuiz;

  setUpAll(() async {
    guest = world().guest;
    emil = await world().person('emil');
    choice = await _publish(world(), 'wahr', _choices('truefalse', 2));
    cityQuiz = await _publish(world(), 'stadt', <String, Object?>{
      ..._choices('city', 4),
      'city_id': world().city.id.value,
    });
    estimate = await _publish(world(), 'zahl', <String, Object?>{
      'format': 'estimate',
      'minimum': 0,
      'maximum': 100,
      'step': 0.5,
      'tolerance': 10,
      'options': <Object?>[],
      'solution': <String, Object?>{'expected_number': 42.5},
    });
    final DailyFeed feed = await guest.daily.feed(languageCode: 'de');
    if (feed.today == null) {
      // Ein Plan für heute ist unveränderlich. Ein zweiter Lauf am selben Tag
      // nimmt den des ersten.
      final String today = await _publish(world(), 'heute', _choices('odd', 3));
      await world().editor.command('plan_daily_issue', <String, Object?>{
        'p_day': feed.serverDay.toIso8601String().substring(0, 10),
        'p_version': today,
        'p_expected_version': 0,
        'p_reason': 'Serververtrag',
      });
    }
  });

  test('heute steht oben, in beiden Sprachen und ohne Lösung', () async {
    for (final String language in <String>['de', 'en']) {
      final DailyFeed feed = await guest.daily.feed(languageCode: language);
      final DailyEntry today = feed.today!;
      expect(today.question.choices, isNotEmpty);
      expect(today.reveal, isNull);
      expect(today.record, isNull);
      expect(feed.answered, isNull);
      expect(feed.serverDay.isUtc, isTrue);
    }
  });

  test('jede Frageart kommt mit ihren Feldern an', () async {
    final DailyQuestion number = await _find(guest, estimate, 'en');
    expect(number.format, DailyFormat.estimate);
    expect(number.question, 'Question');
    expect(number.minimum, 0);
    expect(number.maximum, 100);
    expect(number.step, 0.5);
    expect(number.unit, 'metres');

    final DailyQuestion quiz = await _find(guest, cityQuiz, 'de');
    expect(quiz.format, DailyFormat.city);
    expect(quiz.choices, hasLength(4));
    expect(quiz.cityId, isNull, reason: 'die Stadt ist die Lösung');
  });

  test('ein Gast rät und bekommt die Auflösung', () async {
    final DailyOutcome right = await guest.daily.guess(
      versionId: choice,
      action: DailyAction.answer,
      choiceId: 'c2',
    );
    expect(right.record.correct, isTrue);
    expect(right.reveals.keys, unorderedEquals(<String>['de', 'en']));
    expect(right.reveals['en']!.correctChoiceId, 'c2');

    final DailyOutcome near = await guest.daily.guess(
      versionId: estimate,
      action: DailyAction.answer,
      number: 50.5,
    );
    expect(near.record.correct, isFalse);
    expect(near.record.near, isTrue);
    expect(near.record.number, 50.5);
    expect(near.reveals['de']!.expectedNumber, 42.5);

    final DailyOutcome read = await guest.daily.guess(
      versionId: cityQuiz,
      action: DailyAction.read,
    );
    expect(read.record.correct, isNull);
    expect(read.record.cityId, world().city.id.value);
  });

  test('ein Konto antwortet einmal, die erste Antwort gilt', () async {
    final String operation = newOperationId();
    final DateTime recorded = DateTime.now().subtract(const Duration(days: 1));
    Future<DailyOutcome> send(String operationId, String choiceId) =>
        emil.daily.submit(
          versionId: choice,
          action: DailyAction.answer,
          operationId: operationId,
          choiceId: choiceId,
          recordedAt: recorded,
        );
    final DailyOutcome first = await send(operation, 'c1');
    expect(first.record.correct, isFalse);
    expect(first.reveals['de']!.title, 'Titel');
    expect((await send(operation, 'c1')).record.choiceId, 'c1');
    expect((await send(newOperationId(), 'c2')).record.choiceId, 'c1');

    await emil.daily.submit(
      versionId: estimate,
      action: DailyAction.answer,
      operationId: newOperationId(),
      number: 42.5,
    );
    await emil.daily.submit(
      versionId: cityQuiz,
      action: DailyAction.skip,
      operationId: newOperationId(),
    );

    final List<DailyEntry> history = await emil.daily.history(
      languageCode: 'en',
    );
    expect(history.map((DailyEntry e) => e.question.versionId), <String>[
      cityQuiz,
      estimate,
      choice,
    ]);
    expect(history[1].record!.correct, isTrue);
    expect(history[1].record!.number, 42.5);
    expect(history[1].reveal!.title, 'Title');

    final DailyFeed feed = await emil.daily.feed(languageCode: 'de');
    expect(feed.answered, hasLength(3));
    expect(
      feed.next.map((DailyQuestion q) => q.versionId),
      isNot(contains(choice)),
    );
  });

  test('ein anderes Konto hat davon nichts', () async {
    expect(await world().editor.daily.history(languageCode: 'de'), isEmpty);
  });

  test('die Zeitzone des Handys wird die des Kontos', () async {
    expect(
      (await emil.daily.feed(languageCode: 'de')).timezone,
      'Europe/Berlin',
    );
    Future<int> set(String zone, int version) => emil.daily.setTimezone(
      zone: zone,
      expectedVersion: version,
      operationId: newOperationId(),
    );
    expect(await set('America/New_York', 0), 1);
    expect(
      (await emil.daily.feed(languageCode: 'de')).timezone,
      'America/New_York',
    );
    await expectLater(
      set('Asia/Tokyo', 0),
      throwsA(isA<DailyVersionConflict>()),
    );
    // So nennen ältere Android-Geräte ihre Zone.
    expect(await set('Asia/Calcutta', 1), 2);
    await expectLater(
      set('Mond/Krater', 2),
      throwsA(isA<DailyInputRejected>()),
    );
  });

  test('was nicht passt, lehnt der Server verständlich ab', () async {
    await expectLater(
      emil.daily.submit(
        versionId: newOperationId(),
        action: DailyAction.read,
        operationId: newOperationId(),
      ),
      throwsA(isA<DailyStoryGone>()),
    );
    await expectLater(
      guest.daily.guess(
        versionId: estimate,
        action: DailyAction.answer,
        number: 101,
      ),
      throwsA(isA<DailyInputRejected>()),
    );
    await expectLater(
      emil.daily.guess(versionId: choice, action: DailyAction.read),
      throwsA(isA<DailyWrongIdentity>()),
    );
    await expectLater(
      guest.daily.submit(
        versionId: choice,
        action: DailyAction.read,
        operationId: newOperationId(),
      ),
      throwsA(isA<DailyWrongIdentity>()),
    );
    // Ohne Rolle entsteht kein Inhalt, auch nicht am Adapter vorbei.
    await expectLater(
      emil.command('publish_daily_version', <String, Object?>{
        'p_version': choice,
        'p_expected_version': 1,
        'p_reason': 'Serververtrag',
      }),
      throwsA(
        isA<PostgrestException>().having(
          (PostgrestException e) => e.code,
          'code',
          '42501',
        ),
      ),
    );
  });
}

/// Sucht [versionId] im Feed. Frühere Läufe haben eigene Fragen hinterlassen,
/// deshalb blättert die Suche mit den schon gesehenen weiter.
Future<DailyQuestion> _find(
  Device device,
  String versionId,
  String language,
) async {
  final Set<String> seen = <String>{};
  while (true) {
    final DailyFeed feed = await device.daily.feed(
      languageCode: language,
      exclude: seen,
    );
    for (final DailyQuestion question in feed.next) {
      if (question.versionId == versionId) {
        return question;
      }
    }
    final int before = seen.length;
    seen.addAll(feed.next.map((DailyQuestion q) => q.storyId));
    if (seen.length == before) {
      fail('Die Frage $versionId steht nicht im Feed.');
    }
  }
}

Map<String, Object?> _choices(String format, int count) => <String, Object?>{
  'format': format,
  'solution': <String, Object?>{'correct_choice_id': 'c$count'},
  'options': <Object?>[
    for (int n = 1; n <= count; n++)
      <String, Object?>{
        'id': 'c$n',
        'position': n,
        'de': 'Wahl $n',
        'en': 'Choice $n',
      },
  ],
};

/// Legt eine Geschichte des Tages an und veröffentlicht sie. Liefert die Fassung.
Future<String> _publish(
  World world,
  String key,
  Map<String, Object?> document,
) async {
  final Map<String, Object?> draft = await world.editor.command(
    'save_daily_draft',
    <String, Object?>{
      'p_key': 'p113-${world.run}-$key',
      'p_expected_version': 0,
      'p_reason': 'Serververtrag',
      'p_document': <String, Object?>{
        ...document,
        'appeal': 5,
        'texts': <Object?>[
          <String, Object?>{
            'language': 'de',
            'teaser': 'Anreißer',
            'question': 'Frage',
            'title': 'Titel',
            'body': 'Text',
            'source': 'Quelle',
            'unit': 'Meter',
            'answer_label': 'Antwort',
          },
          <String, Object?>{
            'language': 'en',
            'teaser': 'Teaser',
            'question': 'Question',
            'title': 'Title',
            'body': 'Body',
            'source': 'Source',
            'unit': 'metres',
            'answer_label': 'Answer',
          },
        ],
      },
    },
  );
  final String version = draft['version_id']! as String;
  await world.editor.command('publish_daily_version', <String, Object?>{
    'p_version': version,
    'p_expected_version': 1,
    'p_reason': 'Serververtrag',
  });
  return version;
}
