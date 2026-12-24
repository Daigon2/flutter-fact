import 'package:fact_app/features/editorial/domain/story_work.dart';

/// Die halbe Arbeit der Redaktion am Gerät, je Konto (P141).
abstract interface class StoryWorkStore {
  /// Alles von [account].
  Map<String, StoryWork> read(String account);

  /// Ersetzt alles von [account]. Leer heißt weg.
  Future<void> write(String account, Map<String, StoryWork> works);
}

/// Der Standard: hält bis zum Ende der App.
final class InMemoryStoryWorkStore implements StoryWorkStore {
  final Map<String, Map<String, StoryWork>> _works =
      <String, Map<String, StoryWork>>{};

  @override
  Map<String, StoryWork> read(String account) =>
      Map<String, StoryWork>.of(_works[account] ?? const <String, StoryWork>{});

  @override
  Future<void> write(String account, Map<String, StoryWork> works) async =>
      _works[account] = Map<String, StoryWork>.of(works);
}
