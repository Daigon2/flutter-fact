import 'dart:convert';

import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Ort einer eigenen Geschichte und sein Platz im Entwurf (P99).
void main() {
  const StoryPlace rome = StoryPlace(latitude: 41.9028, longitude: 12.4964);
  final StoryDraft ready = StoryDraft(
    title: 'Titel',
    body: 'x' * 80,
    categoryId: 'hist',
  );

  test('der Name bleibt am Gerät und geht nicht hinaus', () {
    const StoryPlace named = StoryPlace(
      latitude: 41.9028,
      longitude: 12.4964,
      name: 'Via Nazionale',
    );
    expect(StoryPlace.fromJson(named.toJson()), named);
    expect(named.isSameSpot(rome), isTrue);
    expect(named, isNot(rome));
    expect(
      jsonEncode(ready.copyWith(place: named).payload(languageCode: 'de')),
      isNot(contains('Nazionale')),
    );
  });

  test('ein Entwurf nur mit Ort ist nicht leer', () {
    expect(const StoryDraft().isEmpty, isTrue);
    expect(const StoryDraft(place: rome).isEmpty, isFalse);
  });

  test('der Ort übersteht den Gerätespeicher', () {
    final StoryDraft draft = ready.copyWith(place: rome, step: StoryStep.title);
    final Object? stored = jsonDecode(jsonEncode(draft.toJson()));
    expect(StoryDraft.fromJson(stored! as Map<String, Object?>), draft);
    expect(draft, isNot(ready.copyWith(step: StoryStep.title)));
  });

  test('ein Entwurf von vor P99 lädt ohne Ort, der Rest bleibt', () {
    final StoryDraft old = StoryDraft.fromJson(<String, Object?>{
      'step': 2,
      'title': 'Alt',
      'body': 'x' * 80,
      'category_id': 'hist',
      'source': '',
      'attempt': null,
    });
    expect(old.place, isNull);
    expect(old.title, 'Alt');
    // Ohne Ort beginnt es beim Ort, der Text wartet.
    expect(old.step, StoryStep.place);
    expect(old.problem, StoryDraftProblem.place);
  });

  test('ein Entwurf mit Ort von vor P107 geht dort weiter, wo er war', () {
    for (final (int before, StoryStep now) in <(int, StoryStep)>[
      (1, StoryStep.write),
      (2, StoryStep.title),
      (3, StoryStep.preview),
    ]) {
      expect(
        StoryDraft.fromJson(<String, Object?>{
          'step': before,
          'title': 'Alt',
          'place': rome.toJson(),
        }).step,
        now,
      );
    }
  });

  test('ein unlesbarer Ort kostet nur den Ort', () {
    for (final Object? broken in <Object?>[
      'Rom',
      <String, Object?>{'latitude': 'x', 'longitude': 12},
      <String, Object?>{'latitude': 91, 'longitude': 12},
      <String, Object?>{'latitude': 41, 'longitude': 181},
      <String, Object?>{'latitude': 41},
    ]) {
      final StoryDraft draft = StoryDraft.fromJson(<String, Object?>{
        'title': 'Alt',
        'place': broken,
      });
      expect(draft.place, isNull, reason: '$broken');
      expect(draft.title, 'Alt');
    }
  });

  test('ganze Zahlen aus dem Speicher sind auch ein Ort', () {
    expect(
      StoryPlace.fromJson(<String, Object?>{'latitude': 41, 'longitude': -3}),
      const StoryPlace(latitude: 41, longitude: -3),
    );
  });

  test('von der Karte: sechs Stellen und eine Länge, die es gibt', () {
    expect(
      StoryPlace.picked(latitude: 41.90281234567, longitude: 12.49649876543),
      const StoryPlace(latitude: 41.902812, longitude: 12.496499),
    );
    expect(
      StoryPlace.picked(latitude: -17.7, longitude: 181.5),
      const StoryPlace(latitude: -17.7, longitude: -178.5),
    );
    expect(
      StoryPlace.picked(latitude: 10, longitude: -190),
      const StoryPlace(latitude: 10, longitude: 170),
    );
  });

  test('die Nutzlast trägt den Ort in den Feldern des Servers, sonst nichts '
      'Neues', () {
    final Map<String, Object?> payload = ready
        .copyWith(place: rome)
        .payload(languageCode: 'de');
    // `approve_new_fact_submission` lehnt jedes andere Feld ab
    // (`20261222110000_editor_contracts.sql:283`).
    expect(payload.keys, <String>[
      'category_id',
      'latitude',
      'longitude',
      'texts',
      'sources',
    ]);
    expect(payload['latitude'], 41.9028);
    expect(payload['longitude'], 12.4964);
  });

  test('die Koordinaten stehen in keiner Ausgabe', () {
    expect('$rome', isNot(contains('41')));
  });
}
