import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Ab dieser kürzesten Seite ist ein Fenster ein Tablet (P143), wie bei Android
/// (`sw600dp`). Kein Handy kommt heran, auch quer nicht, und ein geteilter
/// Bildschirm mit weniger zählt als Handy.
const double bigScreenFrom = 600;

/// Um so viel ist Schrift auf einem Tablet größer: Es liegt weiter weg als ein
/// Handy.
const double bigScreenTextFactor = 1.2;

/// So breit werden Formulare, Tab-Leiste und Karten höchstens.
const double narrowColumn = 520;

/// Was links und rechts übrig bleibt, wenn etwas in einem Fenster von [width]
/// höchstens [maxWidth] breit ist. Auf einem Handy immer 0.
double sideRoom(double width, {double maxWidth = narrowColumn}) =>
    math.max(0, (width - maxWidth) / 2);

/// Ob [size] ein großes Fenster ist.
bool isBigScreen(Size size) => size.shortestSide >= bigScreenFrom;
