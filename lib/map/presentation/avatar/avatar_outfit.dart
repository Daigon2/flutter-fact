/// Was die 3D-Figur trägt, P44c.
///
/// Der Karten-Host kennt keine Kiosk-Teile (Regel 18): er bekommt nur Modell
/// und Farben, und `lib/app/` übersetzt die angezogenen Teile aus
/// `progression` in diese Form. Die Modelle sind die, die
/// `assets/avatar/tourist-character.js` bauen kann (`setOutfit`), und
/// `index.html` prüft sie dort noch einmal.
///
/// ## Kein freier Text geht hinaus
///
/// Wie bei Aufnähern und Drehung (`avatar_bridge.dart`): Modelle sind ein
/// `enum` mit festen Namen, Farben ganze Zahlen `0xRRGGBB`. Was außerhalb
/// liegt, fällt hier heraus, bevor eine Zeichenkette entsteht.
library;

import 'package:flutter/foundation.dart';

/// Die Plätze an der Figur, an denen ein Teil hängt. Das Hemd ist nur eine
/// Farbe und steht deshalb nicht hier.
enum AvatarOutfitSlot {
  /// Kopf: Kappe, Mütze, Hüte, Kranz.
  head,

  /// Augen: Sonnenbrille.
  eyes,

  /// Rücken: färbt den Rucksack der Figur um.
  back,

  /// Hals: färbt den Schal der Figur um.
  neck,

  /// Mantel.
  coat,
}

/// Die Modelle, die `tourist-character.js` kennt, je mit ihrem Platz.
enum AvatarOutfitModel {
  /// Schirmmütze.
  cap(AvatarOutfitSlot.head),

  /// Strickmütze mit Bommel.
  beanie(AvatarOutfitSlot.head),

  /// Sonnenhut, auch der Strohhut.
  sunhat(AvatarOutfitSlot.head),

  /// Trachtenhut mit Gamsbart.
  tracht(AvatarOutfitSlot.head),

  /// Lorbeerkranz.
  laurel(AvatarOutfitSlot.head),

  /// Schiffermütze.
  skipper(AvatarOutfitSlot.head),

  /// Dreispitz.
  tricorn(AvatarOutfitSlot.head),

  /// Sonnenbrille.
  sunglasses(AvatarOutfitSlot.eyes),

  /// Rucksack.
  backpack(AvatarOutfitSlot.back),

  /// Schal.
  scarf(AvatarOutfitSlot.neck),

  /// Entdecker-Mantel.
  coat(AvatarOutfitSlot.coat);

  const AvatarOutfitModel(this.slot);

  /// Wo das Modell sitzt.
  final AvatarOutfitSlot slot;

  /// Der Name in `tourist-character.js`.
  String get jsName => name;
}

/// Ein Teil an der Figur: Modell, Farbe, zweite Farbe (Schal, Bommel).
@immutable
final class AvatarOutfitPiece {
  /// Erzeugt das Teil.
  const AvatarOutfitPiece(this.model, this.color, {this.color2});

  /// Welches Modell.
  final AvatarOutfitModel model;

  /// Hauptfarbe `0xRRGGBB`.
  final int color;

  /// Zweite Farbe `0xRRGGBB`, `null` für die abgeleitete.
  final int? color2;

  @override
  bool operator ==(Object other) =>
      other is AvatarOutfitPiece &&
      other.model == model &&
      other.color == color &&
      other.color2 == color2;

  @override
  int get hashCode => Object.hash(model, color, color2);

  @override
  String toString() => 'AvatarOutfitPiece(${model.jsName}, $color, $color2)';
}

/// Alles, was die Figur trägt. Ein fehlender Platz trägt den Standard der
/// Figur (Entdeckerhut, eigener Rucksack und Schal, Hemd in ihrer Farbe).
@immutable
final class AvatarOutfit {
  /// Erzeugt die Kleidung. [shirt] ist eine Farbe `0xRRGGBB`.
  const AvatarOutfit({
    this.shirt,
    this.pieces = const <AvatarOutfitSlot, AvatarOutfitPiece>{},
  });

  /// Nichts gekauft oder nichts angezogen.
  static const AvatarOutfit none = AvatarOutfit();

  /// Hemdfarbe, `null` für die der Figur.
  final int? shirt;

  /// Die Teile je Platz.
  final Map<AvatarOutfitSlot, AvatarOutfitPiece> pieces;

  @override
  bool operator ==(Object other) =>
      other is AvatarOutfit &&
      other.shirt == shirt &&
      mapEquals(other.pieces, pieces);

  @override
  int get hashCode => Object.hash(
    shirt,
    Object.hashAllUnordered(
      pieces.entries.map(
        (MapEntry<AvatarOutfitSlot, AvatarOutfitPiece> e) =>
            Object.hash(e.key, e.value),
      ),
    ),
  );

  @override
  String toString() => 'AvatarOutfit(shirt: $shirt, $pieces)';
}

bool _isColor(int? value) => value != null && value >= 0 && value <= 0xFFFFFF;

String _hex(int value) => '0x${value.toRadixString(16).padLeft(6, '0')}';

/// Das Objekt für `FactAvatar.setOutfit(...)`, als JavaScript-Literal.
///
/// Jeder Platz steht darin, ein leerer als `null`: `setOutfit` nimmt die
/// ganze Kleidung und legt ab, was fehlt. Ein Teil auf dem falschen Platz
/// oder mit einer Farbe außerhalb von `0xRRGGBB` fällt heraus.
String avatarOutfitLiteral(AvatarOutfit outfit) {
  final int? shirt = outfit.shirt;
  final List<String> fields = <String>[
    'shirt: ${_isColor(shirt) ? _hex(shirt!) : 'null'}',
  ];
  for (final AvatarOutfitSlot slot in AvatarOutfitSlot.values) {
    final AvatarOutfitPiece? piece = outfit.pieces[slot];
    final int? color2 = piece?.color2;
    final String value =
        piece == null || piece.model.slot != slot || !_isColor(piece.color)
        ? 'null'
        : "{model: '${piece.model.jsName}', color: ${_hex(piece.color)}, "
              'color2: ${_isColor(color2) ? _hex(color2!) : 'null'}}';
    fields.add('${slot.name}: $value');
  }
  return '{${fields.join(', ')}}';
}
