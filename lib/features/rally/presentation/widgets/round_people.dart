import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/color_symbol.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';

/// Der Name auf dem Bildschirm. Ein gelöschtes Konto hat keinen mehr.
String roundNameOf(RoundMember member, AppStrings strings) =>
    member.name ?? strings.text('round.room.someone');

/// Wer schon da ist.
class RoundPeople extends StatelessWidget {
  /// Erzeugt die Liste.
  const RoundPeople({
    required this.present,
    required this.strings,
    this.newest,
    this.onMore,
    super.key,
  });

  /// „Mehr“ neben [member].
  static Key moreKey(RoundMember member) =>
      Key('round-more-${member.id.value}');

  /// Alle, die da sind.
  final List<RoundMember> present;

  /// Die Texte.
  final AppStrings strings;

  /// Wer gerade dazugekommen ist. Wird angesagt.
  final String? newest;

  /// Öffnet, was man mit dieser Person tun kann. `null`: nichts.
  final ValueChanged<RoundMember>? onMore;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return RoundCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: RoundKicker(
              strings.text(
                'rally.quick.lobby.whoIn',
                params: <String, String>{'n': '${present.length}'},
              ),
              color: colors.ink2,
            ),
          ),
          const SizedBox(height: 6),
          for (final (int place, RoundMember member) in present.indexed)
            _Person(
              key: ValueKey<String>(member.id.value),
              member: member,
              place: place,
              strings: strings,
              onMore: member.isMe || onMore == null
                  ? null
                  : () => onMore!(member),
            ),
          if (present.length == 1 || newest != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: WholeWordText(
                  newest == null
                      ? strings.text('round.room.nobody')
                      : strings.text(
                          'round.room.joined',
                          params: <String, String>{'name': newest!},
                        ),
                  style: roundText(colors),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({
    required this.member,
    required this.place,
    required this.strings,
    required this.onMore,
    super.key,
  });

  final RoundMember member;
  final int place;
  final AppStrings strings;
  final VoidCallback? onMore;

  /// Dunkel genug für weiße Schrift.
  static const List<Color> _faces = <Color>[
    Color(0xFFB3260A),
    Color(0xFF1F5FA8),
    Color(0xFF2E6B3A),
    Color(0xFF6B3FA0),
    Color(0xFF8A4B00),
    Color(0xFF9C2D63),
    Color(0xFF0F6B6B),
    Color(0xFF4A4A8A),
  ];

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String name = roundNameOf(member, strings);
    final String role = <String>[
      if (member.isMe) strings.text('rally.play.you'),
      if (member.isLead) strings.text('rally.quick.lobby.host'),
    ].join(' · ');
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      builder: (BuildContext context, double shown, Widget? child) =>
          Transform.scale(
            alignment: Alignment.centerLeft,
            scale: 0.9 + 0.1 * shown,
            child: child,
          ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          spacing: 12,
          children: <Widget>[
            ExcludeSemantics(
              child: Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _faces[place % _faces.length],
                ),
                child: Text(
                  name.characters.first.toUpperCase(),
                  textScaler: TextScaler.noScaling,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 17,
                    height: 1,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
              ),
            ),
            Expanded(
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Ein langer Name endet mit „…“. Bei größter Schrift
                    // bliebe sonst selbst von „Mia“ nicht viel übrig.
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 2,
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: roundHeading(colors, 16),
                      ),
                    ),
                    if (role.isNotEmpty)
                      Row(
                        spacing: 5,
                        children: <Widget>[
                          if (member.isLead)
                            ColorSymbol(
                              PlaySymbols.star,
                              size: MediaQuery.textScalerOf(context).scale(16),
                            ),
                          Expanded(
                            child: WholeWordText(
                              role,
                              style: roundText(colors, size: 13),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            if (onMore case final VoidCallback onMore)
              IconButton(
                key: RoundPeople.moreKey(member),
                onPressed: onMore,
                tooltip: strings.text(
                  'round.room.more',
                  params: <String, String>{'name': name},
                ),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(Icons.more_horiz, color: colors.ink2),
              ),
          ],
        ),
      ),
    );
  }
}
