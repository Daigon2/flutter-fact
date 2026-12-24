/// Was der Server heute mit einer eigenen Geschichte kann (P111).
final class StoryTerms {
  /// Erzeugt die Angaben.
  const StoryTerms({
    required this.canShowName,
    required this.approvalCoins,
    this.takesPlaceName = false,
  });

  /// Nichts davon: für Gäste, ohne Antwort und bei einem Server vor P108.
  static const StoryTerms none = StoryTerms(
    canShowName: false,
    approvalCoins: 0,
  );

  /// Ob er den eigenen Benutzernamen an die Geschichte schreibt.
  final bool canShowName;

  /// Münzen, wenn jemand anderes sie freigibt; 0 heißt, es gibt keine.
  final int approvalCoins;

  /// Ob er den Namen der gewählten Stelle annimmt (P121). Ein Server davor
  /// könnte eine Geschichte mit dem Feld nie freigeben.
  final bool takesPlaceName;

  @override
  bool operator ==(Object other) =>
      other is StoryTerms &&
      other.canShowName == canShowName &&
      other.approvalCoins == approvalCoins &&
      other.takesPlaceName == takesPlaceName;

  @override
  int get hashCode => Object.hash(canShowName, approvalCoins, takesPlaceName);
}
