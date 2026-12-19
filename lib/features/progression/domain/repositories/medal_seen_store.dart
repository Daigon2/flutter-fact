/// Merkt je Konto, welche Medaillenstufen schon gemeldet sind (P62), wie
/// `seen_medals` in `storage.jsx:191`.
///
/// Am Gerät und nicht auf dem Server: der Hinweis ist eine Anzeige, keine
/// Belohnung. Auf einem zweiten Gerät beginnt der Merkzettel still beim
/// dortigen Stand (`checkMedalRankUps`).
abstract interface class MedalSeenStore {
  /// Die gemerkten Stufen von [account], `null`, wenn es noch keine gibt.
  Map<String, int>? read(String account);

  /// Ersetzt die gemerkten Stufen von [account]. Scheitert still.
  Future<void> write(String account, Map<String, int> marks);
}

/// Ein Merkzettel nur im Speicher, für Tests und als Vorgabe.
final class InMemoryMedalSeenStore implements MedalSeenStore {
  /// Erzeugt den Merkzettel.
  InMemoryMedalSeenStore([Map<String, Map<String, int>>? initial])
    : _marks = <String, Map<String, int>>{...?initial};

  final Map<String, Map<String, int>> _marks;

  @override
  Map<String, int>? read(String account) => _marks[account];

  @override
  Future<void> write(String account, Map<String, int> marks) async {
    _marks[account] = Map<String, int>.of(marks);
  }
}
