/// Wo zuletzt gelesen wurde: die Seite und die Stelle darauf (P123, E-80).
final class LastRead {
  /// Erzeugt den Stand für [factId], [offset] Pixel weit gelesen.
  const LastRead(this.factId, {this.offset = 0});

  /// Der Fakt auf der Seite.
  final int factId;

  /// Wie weit die Seite geschoben war.
  final double offset;

  @override
  bool operator ==(Object other) =>
      other is LastRead && other.factId == factId && other.offset == offset;

  @override
  int get hashCode => Object.hash(factId, offset);

  @override
  String toString() => 'LastRead($factId, $offset)';
}
