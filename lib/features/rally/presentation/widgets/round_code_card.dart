import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/route_ticket.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Platz für das Bild zum Scannen (J144). Es gibt noch keins, deshalb
/// bleibt er ohne [picture] leer. Der Grund ist immer hell, auch im dunklen
/// Theme, sonst liest keine Kamera das Bild.
class RoundCodePicture extends StatelessWidget {
  /// Erzeugt den Platz.
  const RoundCodePicture({this.picture, super.key});

  /// Das Bild.
  final Widget? picture;

  @override
  Widget build(BuildContext context) {
    final Widget? picture = this.picture;
    if (picture == null) {
      return const SizedBox.shrink();
    }
    return Center(
      child: Container(
        width: 190,
        height: 190,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          color: Color(0xFFFFFFFF),
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
        child: picture,
      ),
    );
  }
}

/// Der Code, groß zum Vorlesen, dazu Teilen und Kopieren.
class RoundCodeCard extends ConsumerStatefulWidget {
  /// Erzeugt die Karte.
  const RoundCodeCard({
    required this.invite,
    required this.title,
    this.text,
    this.shareText,
    this.shareLabel,
    this.picture,
    super.key,
  });

  /// Der Code selbst, antippen kopiert.
  static const Key codeKey = Key('round-code');

  /// „Teilen“.
  static const Key shareKey = Key('round-code-share');

  /// „Kopieren“.
  static const Key copyKey = Key('round-code-copy');

  /// Womit eingeladen wird.
  final RoundInvite invite;

  /// Die Überschrift.
  final String title;

  /// Der Satz darunter. Ohne Angabe, wie man beitritt.
  final String? text;

  /// Was „Teilen“ verschickt. Ohne Angabe die Einladung zum Mitspielen.
  final String? shareText;

  /// Was auf „Teilen“ steht.
  final String? shareLabel;

  /// Das Bild zum Scannen, wenn es eins gibt.
  final Widget? picture;

  @override
  ConsumerState<RoundCodeCard> createState() => _RoundCodeCardState();
}

class _RoundCodeCardState extends ConsumerState<RoundCodeCard> {
  final GlobalKey _shareButton = GlobalKey();

  /// Was das Kopieren oder Teilen ergeben hat.
  String? _said;

  @override
  void didUpdateWidget(RoundCodeCard old) {
    super.didUpdateWidget(old);
    if (old.invite.code != widget.invite.code) {
      _said = null;
    }
  }

  void _say(String? key) {
    if (mounted) {
      setState(() {
        _said = key == null ? null : ref.read(appStringsProvider).text(key);
      });
    }
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.invite.code.value));
      _say('rally.quick.lobby.codeCopied');
    } on Exception {
      // Kein Zugriff auf die Zwischenablage. Der Code steht ja da.
      _say('round.room.copyFailed');
    }
  }

  Future<void> _share() async {
    final RenderObject? box = _shareButton.currentContext?.findRenderObject();
    final ShareOutcome outcome = await ref
        .read(linkSharerProvider)
        .share(
          ShareMessage(
            text:
                widget.shareText ??
                ref
                    .read(appStringsProvider)
                    .text(
                      'round.room.shareText',
                      params: <String, String>{
                        'code': widget.invite.code.value,
                      },
                    ),
            link: widget.invite.link,
            // Auf dem iPad zeigt das Menü auf den Knopf.
            origin: box is RenderBox && box.hasSize
                ? box.localToGlobal(Offset.zero) & box.size
                : null,
          ),
        );
    _say(switch (outcome) {
      ShareOutcome.opened => null,
      ShareOutcome.copied => 'round.room.shareCopied',
      ShareOutcome.failed => 'round.room.copyFailed',
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String code = widget.invite.code.value;
    void copy() => reportDetached(_copy(), origin: 'rally.code.copy');
    return RouteTicket(
      title: widget.title,
      text:
          widget.text ??
          strings.text(
            widget.picture == null
                ? 'round.room.howJoin'
                : 'round.room.howJoinPicture',
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          RoundCodePicture(picture: widget.picture),
          Semantics(
            container: true,
            button: true,
            // Buchstabiert, sonst liest der Vorleser ein erfundenes Wort.
            label: strings.text(
              'rally.quick.lobby.codeAria',
              params: <String, String>{'code': code.split('').join(' ')},
            ),
            excludeSemantics: true,
            onTap: copy,
            child: TapArea(
              key: RoundCodeCard.codeKey,
              behavior: HitTestBehavior.opaque,
              onTap: copy,
              child: Center(child: _CodeTiles(code)),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              KeyedSubtree(
                key: _shareButton,
                child: TicketButton(
                  key: RoundCodeCard.shareKey,
                  label:
                      widget.shareLabel ??
                      strings.text('rally.quick.lobby.share'),
                  isFilled: true,
                  onPressed: () =>
                      reportDetached(_share(), origin: 'rally.code.share'),
                ),
              ),
              TicketButton(
                key: RoundCodeCard.copyKey,
                label: strings.text('rally.quick.lobby.copy'),
                onPressed: copy,
              ),
            ],
          ),
          if (_said case final String said)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                liveRegion: true,
                child: WholeWordText(
                  said,
                  textAlign: TextAlign.center,
                  style: roundText(context.factColors, color: RouteTicket.ink),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fünf Schilder wie auf einer Anzeigetafel. Sie bleiben immer in einer Zeile.
class _CodeTiles extends StatelessWidget {
  const _CodeTiles(this.code);

  final String code;

  @override
  Widget build(BuildContext context) {
    final double size = MediaQuery.textScalerOf(context).scale(32);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: size * 0.2,
        children: <Widget>[
          for (final String character in code.split(''))
            Container(
              width: size * 1.45,
              height: size * 1.9,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color.fromRGBO(245, 197, 24, 0.1),
                borderRadius: BorderRadius.circular(size * 0.34),
                border: Border.all(
                  color: const Color.fromRGBO(245, 197, 24, 0.55),
                  width: 1.5,
                ),
              ),
              child: Text(
                character,
                textScaler: TextScaler.noScaling,
                style: FactTypography.mono.copyWith(
                  fontSize: size,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: RouteTicket.gold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
