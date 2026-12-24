import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Das bunte Kopfband des Profils, `screen-profil.jsx:1614-1636` (P123):
/// Überschrift links, Knopf für das Design rechts.
///
/// ## Zwei Abweichungen, beide gemessen oder entschieden
///
/// * **Das Gold beginnt erst hinter der Schrift.** Die Quelle zieht den
///   Verlauf `#E8380D` nach `#F5C518` unter der weißen Schrift durch; am
///   Ende von „Mein Profil“ bleiben davon rund 2,8 : 1 (J47). Hier steht die
///   Schrift auf `#DC360D` (4,6 : 1), und der Verlauf läuft von ihrem Ende
///   bis in die rechte untere Ecke. Wo sie endet, wird gemessen: bei großer
///   Schrift und auf schmalen Telefonen rückt das Gold weiter nach rechts.
/// * **Keine Passnummer.** Die Quelle rechnet `#1234` aus der Konto-ID, und
///   die wiederholt sich (J52).
class ProfileHeaderBand extends StatelessWidget {
  /// Erzeugt das Band.
  const ProfileHeaderBand({
    required this.strings,
    required this.isDark,
    required this.onToggleTheme,
    super.key,
  });

  /// Schlüssel der gefärbten Fläche, für Tests.
  static const Key surfaceKey = Key('profile-header-band');

  /// Schlüssel des Design-Knopfs, für Tests.
  static const Key themeToggleKey = Key('profile-theme-toggle');

  /// Grund der weißen Schrift, dasselbe Rot wie die Hauptknöpfe.
  static const Color textGround = Color(0xFFDC360D);

  /// Das Gold am Ende des Verlaufs.
  static const Color gold = Color(0xFFF5C518);

  /// Die Texte in der gewählten Sprache.
  final AppStrings strings;

  /// Ob gerade das dunkle Design gilt.
  final bool isDark;

  /// Der Knopf für das Design.
  final VoidCallback onToggleTheme;

  static const Color _white = Color(0xFFFFFFFF);
  static const EdgeInsets _padding = EdgeInsets.fromLTRB(18, 16, 16, 14);

  /// 48 statt 44 der Quelle, wie überall seit J46.
  static const double _buttonSize = 48;
  static const double _gap = 8;
  static const double _titleGap = 2;

  static final TextStyle _kicker = FactTypography.mono.copyWith(
    fontSize: 11,
    letterSpacing: 0.5,
    color: _white,
  );

  static final TextStyle _title = FactTypography.displayTitle.copyWith(
    fontSize: 26,
    height: 1.1,
    color: _white,
  );

  static Size _measure(
    BuildContext context,
    String text,
    TextStyle style,
    double maxWidth,
  ) {
    TextStyle drawn = DefaultTextStyle.of(context).style.merge(style);
    if (MediaQuery.boldTextOf(context)) {
      drawn = drawn.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: drawn),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    final Size size = painter.size;
    painter.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final String kicker = strings.text('profil.passport').toUpperCase();
      final String title = strings.text('profil.myProfile');
      final double width = constraints.maxWidth;
      final double room = math.max(
        0,
        width - _padding.horizontal - _gap - _buttonSize,
      );
      final Size kickerSize = _measure(context, kicker, _kicker, room);
      final Size titleSize = _measure(context, title, _title, room);
      final double textHeight =
          kickerSize.height + _titleGap + titleSize.height;
      final Size box = Size(
        width,
        _padding.vertical + math.max(textHeight, _buttonSize),
      );
      // Bei `135deg` liegt ein Punkt (x, y) an der Stelle
      // (x + y) / (Breite + Höhe) des Verlaufs.
      final double textEnd =
          (_padding.left +
              math.max(kickerSize.width, titleSize.width) +
              _padding.top +
              textHeight) /
          (box.width + box.height);
      final ({Alignment begin, Alignment end}) ends = cssLinearGradientEnds(
        angleDegrees: 135,
        box: box,
      );
      return DecoratedBox(
        key: surfaceKey,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          gradient: LinearGradient(
            begin: ends.begin,
            end: ends.end,
            colors: const <Color>[textGround, textGround, gold],
            stops: <double>[0, math.min(textEnd, 1), 1],
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x4DE8380D),
              offset: Offset(0, 8),
              blurRadius: 24,
            ),
          ],
        ),
        child: Stack(
          children: <Widget>[
            // `[[88,10,28],[92,40,18],[80,28,12]]`, `:1620-1622`.
            for (final (double left, double top, double size)
                in const <(double, double, double)>[
                  (0.88, 0.10, 28),
                  (0.92, 0.40, 18),
                  (0.80, 0.28, 12),
                ])
              Positioned(
                left: box.width * left,
                top: box.height * top,
                child: _Bubble(size: size),
              ),
            Padding(
              padding: _padding,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        WholeWordText(kicker, style: _kicker),
                        const SizedBox(height: _titleGap),
                        Semantics(
                          header: true,
                          child: WholeWordText(title, style: _title),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: _gap),
                  _themeToggle(),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  /// `screen-profil.jsx:1631-1635`. Die Quelle sagt nur „Design“; hier sagt
  /// der Knopf auch, welches gerade gilt.
  ///
  /// Heller Grund und rotes Zeichen statt 🌙 auf Glas: der gelbe Mond ging im
  /// goldenen Ende des Verlaufs unter (P121, E-518).
  Widget _themeToggle() => Semantics(
    key: themeToggleKey,
    container: true,
    button: true,
    label: strings.text('profil.theme'),
    value: strings.text(isDark ? 'profil.themeDark' : 'profil.themeLight'),
    onTap: onToggleTheme,
    excludeSemantics: true,
    child: Material(
      color: const Color(0xF2FFFFFF),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggleTheme,
        child: SizedBox.square(
          dimension: _buttonSize,
          child: Center(
            child: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 22,
              color: textGround,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0x26FFFFFF),
    ),
  );
}
