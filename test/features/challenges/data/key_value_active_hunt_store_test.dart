import 'dart:convert';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/active_hunt_fixtures.dart';
import '../../../support/recording_diagnostic_sink.dart';

/// Der persistente Speicher der laufenden Jagd.
///
/// Der einzige der fünf, bei dem das flüchtige Verhalten nicht unbequem, sondern
/// falsch war: es kostete einen Spielstand. ADR-007 schließt genau das als
/// Produktvorgabe aus.
void main() {
  /// Eine gültige Jagd an der [stationOrdinal]-ten Station.
  ///
  /// Über `ActiveHunt.tryFrom`, weil der Konstruktor privat ist. Genau daran
  /// hängt, dass `writeActiveHunt` ohne `try` auskommt.
  ActiveHunt huntAt(int stationOrdinal) => ActiveHunt.tryFrom(
    stationOrdinal: stationOrdinal,
    stationCount: 7,
    stationTitle: 'Station $stationOrdinal',
    stationLatitude: 48.1467,
    stationLongitude: 11.5661,
    stations: pendingHuntStations(7),
    startedAt: activeHuntStartedAt,
    // Gesetzt und nicht `null`, damit der Rundlauf durch `jsonEncode` und
    // `jsonDecode` eine **echte** Stufe trägt. Mit `null` wäre der Schlüssel im
    // JSON zwar da, aber leer, und der Weg über `PuzzleDifficulty.fromCode`
    // beim Wiederherstellen bliebe in jedem Test dieser Datei ungeprüft.
    difficulty: PuzzleDifficulty.mittel,
    duration: HuntDuration.sixty,
  )!;

  test('ohne gespeicherte Jagd bleibt es null', () {
    final RecordingDiagnosticSink sink = RecordingDiagnosticSink();

    final ActiveHunt? restored = KeyValueActiveHuntStore(
      InMemoryKeyValueStore(),
      sink: sink,
    ).readActiveHunt();

    expect(restored, isNull);
    // **Und ohne Meldung.** Keine laufende Jagd ist der Normalzustand jedes
    // Nutzers. Wer ihn meldet, füllt die Senke bei jedem Start mit einer
    // Nichtmeldung und macht die echten unauffindbar.
    expect(sink.events, isEmpty);
  });

  test('eine geschriebene Jagd übersteht einen neuen Speicher', () async {
    // Das ist die Aussage, um die es hier geht, und sie ist absichtlich über
    // **zwei** Speicher-Objekte auf demselben Gerätespeicher gebaut: ein
    // Objekt, das seinen eigenen Zustand hält, käme durch einen Test mit nur
    // einem durch, und genau das tat die flüchtige Umsetzung.
    final KeyValueStore preferences = InMemoryKeyValueStore();
    await KeyValueActiveHuntStore(preferences).writeActiveHunt(huntAt(3));

    final ActiveHunt? restored = KeyValueActiveHuntStore(
      preferences,
    ).readActiveHunt();

    expect(restored, huntAt(3));
  });

  test('ein zweiter Schreibvorgang ersetzt den ersten', () async {
    // Drei und nicht zwei, wie im Vertragstest: bei zwei sind „der letzte
    // gewinnt" und „der erste bleibt" bei leerem Anfangszustand nicht
    // unterscheidbar.
    final KeyValueStore preferences = InMemoryKeyValueStore();
    final KeyValueActiveHuntStore store = KeyValueActiveHuntStore(preferences);

    await store.writeActiveHunt(huntAt(1));
    await store.writeActiveHunt(huntAt(2));
    await store.writeActiveHunt(huntAt(3));

    expect(store.readActiveHunt(), huntAt(3));
  });

  test('geschrieben wird unter den Schlüssel der Quelle', () async {
    final KeyValueStore preferences = InMemoryKeyValueStore();

    await KeyValueActiveHuntStore(preferences).writeActiveHunt(huntAt(3));

    expect(preferences.readString('fact_active_challenge'), isNotNull);
  });

  test('geschrieben wird die Nutzlast der Domäne, als JSON', () async {
    // Nicht bloß „irgendetwas steht da". Ohne diese Zusicherung käme eine
    // Umsetzung durch, die ein eigenes Format erfindet, und dann gäbe es zwei
    // Orte, an denen die Form der Jagd definiert ist.
    final KeyValueStore preferences = InMemoryKeyValueStore();

    await KeyValueActiveHuntStore(preferences).writeActiveHunt(huntAt(3));

    expect(
      jsonDecode(preferences.readString(KeyValueActiveHuntStore.storageKey)!),
      huntAt(3).toPayload(),
    );
  });

  test('löschen macht den Speicher leer', () async {
    final KeyValueStore preferences = InMemoryKeyValueStore();
    final KeyValueActiveHuntStore store = KeyValueActiveHuntStore(preferences);
    await store.writeActiveHunt(huntAt(3));

    await store.clearActiveHunt();

    expect(store.readActiveHunt(), isNull);
    expect(preferences.readString(KeyValueActiveHuntStore.storageKey), isNull);
  });

  test('löschen ohne gespeicherte Jagd ist erlaubt', () async {
    final KeyValueActiveHuntStore store = KeyValueActiveHuntStore(
      InMemoryKeyValueStore(),
    );

    await store.clearActiveHunt();

    expect(store.readActiveHunt(), isNull);
  });

  test('eine Zeichenkette, die kein JSON ist, wird verworfen und gemeldet', () {
    // Der Defekt des Gerätespeichers, nicht der Nutzlast. Der Vertrag erlaubt
    // dafür ausdrücklich ein `try`, und der Rückgabewert muss `null` sein und
    // keine Ausnahme: gelesen wird beim Start, vor dem ersten Bild.
    final RecordingDiagnosticSink sink = RecordingDiagnosticSink();
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueActiveHuntStore.storageKey: 'kein json',
    });

    final ActiveHunt? restored = KeyValueActiveHuntStore(
      preferences,
      sink: sink,
    ).readActiveHunt();

    expect(restored, isNull);
    expect(sink.events.map((DiagnosticEvent event) => event.name), <String>[
      KeyValueActiveHuntStore.discardedEventName,
    ]);
  });

  test('gültiges JSON mit falscher Form wird verworfen und gemeldet', () {
    // Der zweite Weg zu `null`, und er läuft durch dieselbe eine Meldung. Die
    // Prüfung selbst steht in `ActiveHunt.tryFromPayload`; dieser Test hält
    // fest, dass die Umsetzung sie **benutzt** statt eine eigene zu haben.
    final RecordingDiagnosticSink sink = RecordingDiagnosticSink();
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueActiveHuntStore.storageKey: jsonEncode(<String, Object>{
        'v': ActiveHunt.payloadVersion,
        'stationOrdinal': 3,
      }),
    });

    final ActiveHunt? restored = KeyValueActiveHuntStore(
      preferences,
      sink: sink,
    ).readActiveHunt();

    expect(restored, isNull);
    expect(sink.events.map((DiagnosticEvent event) => event.name), <String>[
      KeyValueActiveHuntStore.discardedEventName,
    ]);
  });

  test('eine Nutzlast der falschen Fassung wird verworfen', () {
    // Der Fall, für den `payloadVersion` überhaupt da ist, und er ist am
    // 31.08.2026 eingetreten: das Hinweis-Feld ist von einer Anzahl auf Indizes
    // umgestellt worden, die Schwierigkeitsstufe kam dazu, und die Fassung
    // steht seither auf 2. Jede Jagd, die vorher gespeichert wurde, läuft
    // genau durch diesen Zweig.
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueActiveHuntStore.storageKey: jsonEncode(<String, Object?>{
        ...huntAt(3).toPayload(),
        'v': ActiveHunt.payloadVersion + 1,
      }),
    });

    expect(KeyValueActiveHuntStore(preferences).readActiveHunt(), isNull);
  });

  test('ohne eigene Senke wird nichts ausgegeben und nichts geworfen', () {
    // Die Vorgabe ist die stumme Senke. Ein Speicher, der ohne Senke wirft
    // oder druckt, verstieße gegen Gate 9 und gegen den Vertrag der Senke.
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueActiveHuntStore.storageKey: 'kein json',
    });

    expect(KeyValueActiveHuntStore(preferences).readActiveHunt(), isNull);
  });

  test('P21b: eine verworfene Nutzlast wird auch gelöscht', () async {
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueActiveHuntStore.storageKey: jsonEncode(<String, Object?>{
        ...huntAt(3).toPayload(),
        'v': 2,
      }),
    });

    expect(KeyValueActiveHuntStore(preferences).readActiveHunt(), isNull);
    await pumpEventQueue();

    expect(preferences.readString(KeyValueActiveHuntStore.storageKey), isNull);
  });

  test('P21b: eine lesbare Nutzlast bleibt beim Lesen liegen', () async {
    final KeyValueStore preferences = InMemoryKeyValueStore();
    await KeyValueActiveHuntStore(preferences).writeActiveHunt(huntAt(3));

    KeyValueActiveHuntStore(preferences).readActiveHunt();
    await pumpEventQueue();

    expect(
      preferences.readString(KeyValueActiveHuntStore.storageKey),
      isNotNull,
    );
  });

  test('P21b: jedes Konto hat seinen eigenen Schlüssel', () async {
    final KeyValueStore preferences = InMemoryKeyValueStore();
    await KeyValueActiveHuntStore(
      preferences,
      account: 'a',
    ).writeActiveHunt(huntAt(2));

    expect(KeyValueActiveHuntStore(preferences).readActiveHunt(), isNull);
    expect(
      KeyValueActiveHuntStore(preferences, account: 'b').readActiveHunt(),
      isNull,
    );
    expect(
      KeyValueActiveHuntStore(preferences, account: 'a').readActiveHunt(),
      huntAt(2),
    );
    expect(
      preferences.readString('fact_active_challenge.a'),
      isNotNull,
      reason: 'Schlüssel wie bei der Sammlung: Basis, Punkt, Konto',
    );
    await KeyValueActiveHuntStore(preferences, account: 'a').clearActiveHunt();
    expect(preferences.readString('fact_active_challenge.a'), isNull);
  });
}
