import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Die Lese-Serie als eigene Karte, `screen-profil.jsx:1751-1758` (P123).
///
/// Die Flamme schwebt wie in der Quelle (`float`, 5 Pixel in 2 s), aber nur
/// zweimal, wenn die Seite aufgeht. Die Quelle lässt sie endlos schweben: was
/// von selbst startet und länger als 5 s läuft, braucht einen Ausschalter
/// (WCAG 2.2.2). Mit „weniger Bewegung“ steht sie still.
class ProfileStreakCard extends StatefulWidget {
  /// Erzeugt die Karte.
  const ProfileStreakCard({
    required this.strings,
    required this.days,
    super.key,
  });

  /// Schlüssel der Karte, für Tests.
  static const Key surfaceKey = Key('profile-streak');

  /// Die Texte in der gewählten Sprache.
  final AppStrings strings;

  /// Tage in Folge mit einer gelesenen Geschichte.
  final int days;

  @override
  State<ProfileStreakCard> createState() => _ProfileStreakCardState();
}

class _ProfileStreakCardState extends State<ProfileStreakCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  late final Animation<double> _lift =
      TweenSequence<double>(<TweenSequenceItem<double>>[
        TweenSequenceItem<double>(
          tween: Tween<double>(
            begin: 0,
            end: -5,
          ).chain(CurveTween(curve: Curves.easeInOut)),
          weight: 1,
        ),
        TweenSequenceItem<double>(
          tween: Tween<double>(
            begin: -5,
            end: 0,
          ).chain(CurveTween(curve: Curves.easeInOut)),
          weight: 1,
        ),
      ]).animate(_float);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _float.reset();
    } else if (!_started) {
      _started = true;
      unawaited(_float.repeat(count: 2).orCancel.catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Container(
      key: ProfileStreakCard.surfaceKey,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: <Widget>[
          AnimatedBuilder(
            animation: _lift,
            builder: (BuildContext context, Widget? child) =>
                Transform.translate(
                  offset: Offset(0, _lift.value),
                  child: child,
                ),
            child: const ExcludeSemantics(
              child: Text(
                '🔥',
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontSize: 30),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                WholeWordText(
                  widget.strings.plural('profil.streakN', widget.days),
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 16,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                WholeWordText(
                  widget.strings.text('profil.streakSub'),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 13,
                    height: 1.4,
                    color: colors.ink3Text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
