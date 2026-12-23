import 'dart:math' as math;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Ein aufklappbarer Bereich im Profil, `ProfSection`
/// (`screen-profil.jsx:1280-1306`), P40.
///
/// Anfangs zu, wie in der Quelle (`defaultOpen = false`). Die PWA merkt sich
/// den Zustand zusätzlich am Gerät, „reine Bequemlichkeit“; hier gilt er,
/// solange die Seite lebt.
class ProfileSection extends StatefulWidget {
  /// Erzeugt den Bereich.
  const ProfileSection({
    required this.icon,
    required this.title,
    required this.child,
    super.key,
  });

  /// `minHeight: 58` der Kopfzeile.
  static const double headerMinHeight = 58;

  /// Symbol links, reine Zierde.
  final String icon;

  /// Überschrift des Bereichs.
  final String title;

  /// Inhalt, nur im Baum, solange der Bereich offen ist.
  final Widget child;

  @override
  State<ProfileSection> createState() => _ProfileSectionState();
}

class _ProfileSectionState extends State<ProfileSection> {
  bool _open = false;

  void _toggle() => setState(() => _open = !_open);

  /// Die Überschrift. Passt ein einzelnes Wort nicht in die Zeile
  /// („Leaderboard“ bei doppelter Schrift auf 320 Pixeln), wird sie gerade so
  /// viel kleiner, dass es ganz bleibt.
  Widget _title(FactColors colors) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final TextStyle style = FactTypography.emphasis.copyWith(
        fontSize: 16,
        color: colors.ink,
      );
      final double word = longestWordWidth(context, widget.title, style);
      final double share = math.min(1, constraints.maxWidth / word);
      return Text(
        widget.title,
        style: share == 1
            ? style
            : style.copyWith(fontSize: (16 * share * 10).floorToDouble() / 10),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.fromBorderSide(BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            button: true,
            expanded: _open,
            label: widget.title,
            container: true,
            excludeSemantics: true,
            onTap: _toggle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: ProfileSection.headerMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 28,
                        child: Text(
                          widget.icon,
                          textAlign: TextAlign.center,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(fontSize: 20, color: colors.ink),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _title(colors)),
                      const SizedBox(width: 12),
                      // `rotate(180deg)` beim Öffnen. Ohne Animation, wenn das
                      // System Bewegung abschaltet.
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.expand_more,
                          size: 20,
                          color: colors.ink3Text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}
