/// Wie hoch das Blatt „Entdecken“ in jeder Stufe steht (P173, S3).
library;

import 'dart:math' as math;

import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';

/// Die Höhen auf einem Bildschirm, gemessen ab seinem unteren Rand. Die Maße
/// sind vorläufig, bis die Skizze freigegeben ist.
final class SheetHeights {
  /// Rechnet sie aus. [topInset] ist die Statusleiste, [bottomInset] die
  /// Tab-Leiste samt Systemrand.
  factory SheetHeights({
    required double height,
    required double topInset,
    required double bottomInset,
  }) {
    final double full = math.min(height, math.max(1, height - topInset));
    final double medium = math.min(
      full,
      math.max(height * mediumShare, mediumLeast),
    );
    return SheetHeights._(
      height,
      math.min(medium, bottomInset + smallRoom),
      medium,
      full,
    );
  }

  const SheetHeights._(this.height, this._small, this._medium, this._full);

  /// Klein: so viel Platz über der Leiste, für die Pille.
  static const double smallRoom = 60;

  /// Mittel: dieser Anteil des Bildschirms.
  static const double mediumShare = 0.44;

  /// Mittel: niedriger nie, sonst ist die erste Karte angeschnitten.
  static const double mediumLeast = 331;

  /// Schneller losgelassen entscheidet die Richtung, in Punkten je Sekunde.
  static const double flingSpeed = 300;

  /// Näher beieinander sind zwei Stufen dieselbe.
  static const double _apart = 1;

  /// Die Höhe des Bildschirms.
  final double height;

  final double _small;
  final double _medium;
  final double _full;

  /// Die Höhe der Stufe [stage].
  double of(SheetStage stage) => switch (stage) {
    SheetStage.small => _small,
    SheetStage.medium => _medium,
    SheetStage.full => _full,
  };

  /// Die Stufen, die es hier wirklich gibt, von unten nach oben. Quer ist
  /// „mittel“ schon „voll“.
  List<SheetStage> get stages => <SheetStage>[
    SheetStage.small,
    if (_medium - _small >= _apart && _full - _medium >= _apart)
      SheetStage.medium,
    if (_full - _small >= _apart) SheetStage.full,
  ];

  /// Die Stufe, in der [wanted] hier steht.
  SheetStage shown(SheetStage wanted) {
    final List<SheetStage> all = stages;
    if (all.contains(wanted)) {
      return wanted;
    }
    return _medium - _small >= _apart ? all.last : SheetStage.small;
  }

  /// Die nächste Stufe über [stage], `null` ganz oben.
  SheetStage? larger(SheetStage stage) =>
      stages.where((SheetStage s) => s.index > stage.index).firstOrNull;

  /// Die nächste Stufe unter [stage], `null` ganz unten.
  SheetStage? smaller(SheetStage stage) =>
      stages.where((SheetStage s) => s.index < stage.index).lastOrNull;

  /// Die Stufe, auf der ein [height] hohes Blatt steht, `null` dazwischen.
  SheetStage? at(double height) => stages
      .where((SheetStage s) => (of(s) - height).abs() < _apart / 2)
      .firstOrNull;

  /// Wohin ein in [height] losgelassenes Blatt fährt. [velocity] zählt nach
  /// oben.
  SheetStage restingAt(double height, {double velocity = 0}) {
    final List<SheetStage> all = stages;
    if (velocity > flingSpeed) {
      return all.where((SheetStage s) => of(s) > height).firstOrNull ??
          all.last;
    }
    if (velocity < -flingSpeed) {
      return all.where((SheetStage s) => of(s) < height).lastOrNull ??
          all.first;
    }
    return all.reduce(
      (SheetStage a, SheetStage b) =>
          (of(b) - height).abs() < (of(a) - height).abs() ? b : a,
    );
  }
}
