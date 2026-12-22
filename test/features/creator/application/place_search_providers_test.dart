import 'dart:async';

import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Warten, Abbrechen und die Reihenfolge der Antworten (P107).
///
/// `testWidgets` nur wegen der gestellten Uhr; gebaut wird nichts.
void main() {
  late _FakeSearch service;
  late ProviderContainer container;
  late PlaceSuggestions suggestions;

  setUp(() {
    service = _FakeSearch();
    container = ProviderContainer(
      overrides: [placeSearchProvider.overrideWithValue(service)],
    );
    container.listen(placeSuggestionsProvider, (_, _) {});
    suggestions = container.read(placeSuggestionsProvider.notifier);
  });
  tearDown(() => container.dispose());

  PlaceSearchState state() => container.read(placeSuggestionsProvider);
  void type(String text) => suggestions.type(text, languageCode: 'de');
  FoundPlace place(String name) => FoundPlace(
    name: name,
    detail: '',
    kind: FoundPlaceKind.spot,
    latitude: 48,
    longitude: 11,
  );

  testWidgets('vor dem dritten Zeichen geht nichts hinaus', (tester) async {
    expect(state().status, PlaceSearchStatus.idle);
    type('M');
    type('Mü');
    await tester.pump(const Duration(seconds: 5));
    expect(service.calls, isEmpty);
    expect(state().status, PlaceSearchStatus.idle);
  });

  testWidgets('ein Wort ist eine Anfrage, erst nach der Pause', (tester) async {
    for (final String text in <String>['Mün', 'Münc', 'Münch', 'München']) {
      type(text);
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(state().status, PlaceSearchStatus.searching);
    expect(service.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 199));
    expect(service.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(service.texts, <String>['München']);
    service.calls.single.answer(<FoundPlace>[place('München')]);
    await tester.pump();
    expect(state().status, PlaceSearchStatus.found);
    expect(state().places.single.name, 'München');
  });

  testWidgets('eine überholte Antwort gewinnt nie, auch wenn der Abbruch nicht '
      'griff', (tester) async {
    type('Andechs');
    await tester.pump(placeSearchDebounce);
    type('Andernach');
    await tester.pump(placeSearchDebounce);
    final _FakeCall first = service.calls[0];
    final _FakeCall second = service.calls[1];
    expect(first.wasCancelled, isTrue);
    expect(second.wasCancelled, isFalse);

    second.answer(<FoundPlace>[place('Andernach')]);
    await tester.pump();
    first.answer(<FoundPlace>[place('Andechs')]);
    await tester.pump();
    expect(state().places.single.name, 'Andernach');
  });

  testWidgets('ein überholter Fehler auch nicht', (tester) async {
    type('Andechs');
    await tester.pump(placeSearchDebounce);
    type('Andernach');
    service.calls.single.fail(PlaceSearchFailureKind.offline);
    await tester.pump();
    expect(state().status, PlaceSearchStatus.searching);
    suggestions.clear();
  });

  testWidgets('beim Weitertippen bleiben die alten Treffer stehen', (
    tester,
  ) async {
    type('Ande');
    await tester.pump(placeSearchDebounce);
    service.calls.single.answer(<FoundPlace>[place('Andechs')]);
    await tester.pump();
    type('Andec');
    expect(state().status, PlaceSearchStatus.searching);
    expect(state().places.single.name, 'Andechs');
    suggestions.clear();
  });

  testWidgets('leeren bricht ab, und eine späte Antwort öffnet die Liste nicht '
      'wieder', (tester) async {
    type('Andechs');
    await tester.pump(placeSearchDebounce);
    type('');
    expect(service.calls.single.wasCancelled, isTrue);
    service.calls.single.answer(<FoundPlace>[place('Andechs')]);
    await tester.pump();
    expect(state().status, PlaceSearchStatus.idle);
    expect(state().places, isEmpty);

    // Auch in der Pause vor der Anfrage.
    type('Andechs');
    suggestions.clear();
    await tester.pump(const Duration(seconds: 1));
    expect(service.calls, hasLength(1));
  });

  testWidgets('derselbe Text fragt nicht zweimal, auch nicht nach einem '
      'Umweg', (tester) async {
    type('Andechs');
    await tester.pump(placeSearchDebounce);
    type('Andechs ');
    expect(service.calls.single.wasCancelled, isFalse);
    service.calls.single.answer(<FoundPlace>[place('Andechs')]);
    await tester.pump();
    type('Andechsx');
    type('Andechs');
    expect(state().status, PlaceSearchStatus.found);
    expect(state().places.single.name, 'Andechs');
    await tester.pump(const Duration(seconds: 1));
    expect(service.calls, hasLength(1));
  });

  testWidgets('die Antworten überleben die Seite, aber nicht unbegrenzt', (
    tester,
  ) async {
    Future<void> ask(String text) async {
      type(text);
      await tester.pump(placeSearchDebounce);
    }

    await ask('Andechs');
    service.calls.single.answer(<FoundPlace>[place('Andechs')]);
    await tester.pump();
    container.invalidate(placeSuggestionsProvider);
    suggestions = container.read(placeSuggestionsProvider.notifier);
    await ask('Andechs');
    expect(state().places.single.name, 'Andechs');
    expect(service.calls, hasLength(1));

    for (int i = 0; i < placeSearchMemory; i++) {
      await ask('Straße $i');
      service.calls.last.answer(const <FoundPlace>[]);
      await tester.pump();
    }
    expect(container.read(placeSearchMemoryProvider), hasLength(40));
    await ask('Andechs');
    expect(service.texts.last, 'Andechs');
    suggestions.clear();
  });

  testWidgets('ohne Anbieter passiert beim Tippen nichts', (tester) async {
    final ProviderContainer none = ProviderContainer();
    addTearDown(none.dispose);
    none.listen(placeSuggestionsProvider, (_, _) {});
    none
        .read(placeSuggestionsProvider.notifier)
        .type('Andechs', languageCode: 'de');
    await tester.pump(const Duration(seconds: 1));
    expect(none.read(placeSuggestionsProvider).status, PlaceSearchStatus.idle);
  });

  testWidgets('nichts gefunden, kein Netz und kein Dienst sind '
      'unterscheidbar, der nächste Versuch wartet nicht', (tester) async {
    type('Andechs');
    await tester.pump(placeSearchDebounce);
    service.calls.last.fail(PlaceSearchFailureKind.offline);
    await tester.pump();
    expect(state().status, PlaceSearchStatus.offline);

    suggestions.retry();
    expect(state().status, PlaceSearchStatus.searching);
    expect(service.texts, <String>['Andechs', 'Andechs']);
    service.calls.last.fail(PlaceSearchFailureKind.unavailable);
    await tester.pump();
    expect(state().status, PlaceSearchStatus.unavailable);

    suggestions.retry();
    service.calls.last.answer(const <FoundPlace>[]);
    await tester.pump();
    expect(state().status, PlaceSearchStatus.nothing);

    // Leer heißt leer: dann gibt es nichts zu wiederholen.
    suggestions.clear();
    suggestions.retry();
    expect(service.calls, hasLength(3));
    expect(state().status, PlaceSearchStatus.idle);
  });

  testWidgets('mit der Seite endet die Suche', (tester) async {
    type('Andechs');
    await tester.pump(placeSearchDebounce);
    container.dispose();
    expect(service.calls.single.wasCancelled, isTrue);
    service.calls.single.answer(<FoundPlace>[place('Andechs')]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sprache und Kartenausschnitt kommen an, grob', (tester) async {
    suggestions.type(
      'Hauptstraße',
      languageCode: 'en',
      mapCenter: (latitude: 48.13716, longitude: 11.57549),
    );
    await tester.pump(placeSearchDebounce);
    expect(service.queries.single.languageCode, 'en');
    expect(service.queries.single.near, (latitude: 48.1, longitude: 11.6));
  });
}

class _FakeSearch implements PlaceSearch {
  final List<PlaceQuery> queries = <PlaceQuery>[];
  final List<_FakeCall> calls = <_FakeCall>[];

  List<String> get texts => <String>[for (final q in queries) q.text];

  @override
  PlaceSearchCall find(PlaceQuery query) {
    queries.add(query);
    final _FakeCall call = _FakeCall();
    calls.add(call);
    return call;
  }
}

/// Merkt sich den Abbruch, antwortet aber trotzdem noch: so verhält sich ein
/// Dienst, dessen Antwort schon unterwegs war.
class _FakeCall implements PlaceSearchCall {
  final Completer<List<FoundPlace>> _done = Completer<List<FoundPlace>>();
  bool wasCancelled = false;

  void answer(List<FoundPlace> places) => _done.complete(places);

  void fail(PlaceSearchFailureKind kind) =>
      _done.completeError(PlaceSearchFailure(kind));

  @override
  Future<List<FoundPlace>> get places => _done.future;

  @override
  void cancel() => wasCancelled = true;
}
