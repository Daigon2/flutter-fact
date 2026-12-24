/// Der Mini-Player, `02_Frontend/app/mini-player.jsx` (P131b).
///
/// ## Was anders ist als in der Quelle
///
/// - **„Noch einmal“ und „nächste“ als Knöpfe**, wenn das Reisebuch vorliest.
///   In der Quelle gibt es beides nur als Geste und auf dem Sperrbildschirm
///   (`audio-player.jsx:203-205`), beides hat die App nicht (J158, P131g).
/// - **Am Ende bleibt er im Reisebuch stehen.** Sonst gäbe es „nächste“ nur,
///   solange die Geschichte noch läuft.
/// - **Er sagt, wenn keine Stimme kommt.** Die Quelle schreibt eine Zeile in
///   die Konsole.
/// - Bei wenig Platz oder großer Schrift steht der Titel über den Knöpfen
///   statt daneben, wo von ihm zwei Buchstaben blieben.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Titel, Anhalten und Schließen der Geschichte, die gerade läuft. Ohne
/// Geschichte ein leeres Widget ohne Höhe.
class StoryPlayerBar extends ConsumerWidget {
  /// Erzeugt den Mini-Player.
  const StoryPlayerBar({super.key});

  /// Die Kennungen für Tests.
  static const Key barKey = Key('story-player');

  /// Anhalten, fortsetzen, von vorn.
  static const Key toggleKey = Key('story-player-toggle');

  /// Noch einmal von vorn, nur im Reisebuch.
  static const Key againKey = Key('story-player-again');

  /// Nächste Geschichte, nur im Reisebuch.
  static const Key nextKey = Key('story-player-next');

  /// Beenden.
  static const Key closeKey = Key('story-player-close');

  /// `minHeight: 56`.
  static const double minHeight = 56;

  /// `width: calc(100vw - 16px)`.
  static const double sideInset = 8;

  /// Abstand zu dem, was darunter liegt.
  static const double bottomGap = 6;

  /// Die Quelle hat 44, die App verlangt 48.
  static const double buttonSize = 48;

  /// So viel Breite braucht der Titel neben den Knöpfen, bei Schriftgröße 1.
  static const double minTitleWidth = 96;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactSpeechStatus story = ref.watch(factSpeechProvider);
    if (!story.isOpen) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool failed = story.state == SpeechState.failed;

    return Padding(
      padding: const EdgeInsets.fromLTRB(sideInset, 0, sideInset, bottomGap),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        // Die Quelle nennt den ganzen Bereich „Abspielen“.
        label: strings.text('audio.listen'),
        child: DecoratedBox(
          key: barKey,
          decoration: BoxDecoration(
            color: dark ? const Color(0xF2141414) : const Color(0xF5FFFFFF),
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x2E000000),
                offset: Offset(0, 8),
                blurRadius: 24,
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: _layout(
                context,
                title: failed
                    ? _failure(context, strings, colors)
                    : _title(story.title, colors),
                buttons: _buttons(ref, story, strings, colors),
                titleNeedsRow: failed,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(
    BuildContext context, {
    required Widget title,
    required List<Widget> buttons,
    required bool titleNeedsRow,
  }) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final double beside = constraints.maxWidth - buttons.length * buttonSize;
      final double wanted = MediaQuery.textScalerOf(
        context,
      ).scale(titleNeedsRow ? 2 * minTitleWidth : minTitleWidth);
      if (beside >= wanted) {
        // Anhalten steht links vom Titel, der Rest rechts, wie in der Quelle.
        final bool leads = buttons.length > 1;
        return Row(
          children: <Widget>[
            if (leads) buttons.first,
            const SizedBox(width: 8),
            Expanded(child: title),
            const SizedBox(width: 4),
            ...leads ? buttons.skip(1) : buttons,
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 2), child: title),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: buttons,
          ),
        ],
      );
    },
  );

  Widget _title(String title, FactColors colors) => Text(
    title.isEmpty ? '…' : title,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: FactTypography.heading.copyWith(
      fontSize: 15,
      height: 1.2,
      letterSpacing: -0.075,
      color: colors.ink,
    ),
  );

  Widget _failure(
    BuildContext context,
    AppStrings strings,
    FactColors colors,
  ) => ConstrainedBox(
    // Bei großer Schrift auf einem kleinen Gerät nimmt der Satz sonst die
    // Seite ein, über der er steht.
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.3,
    ),
    child: SingleChildScrollView(
      child: Semantics(
        // Von selbst vorgelesen: die Meldung ersetzt eine Stimme, die
        // ausbleibt.
        liveRegion: true,
        child: WholeWordText(
          strings.text('audio.player.noVoice'),
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            height: 1.35,
            color: colors.ink,
          ),
        ),
      ),
    ),
  );

  List<Widget> _buttons(
    WidgetRef ref,
    FactSpeechStatus story,
    AppStrings strings,
    FactColors colors,
  ) {
    final FactSpeechNotifier notifier = ref.read(factSpeechProvider.notifier);
    void run(Future<void> work) =>
        reportDetached(work, origin: 'facts.story_player');

    final Widget close = _PlayerButton(
      key: closeKey,
      icon: Icons.close_rounded,
      label: strings.text('audio.miniplayer.close'),
      color: colors.ink,
      onTap: () => run(notifier.stop()),
    );
    if (story.state == SpeechState.failed) {
      return <Widget>[close];
    }
    final bool speaking = story.state == SpeechState.speaking;
    return <Widget>[
      _PlayerButton(
        key: toggleKey,
        icon: speaking ? Icons.pause_rounded : Icons.play_arrow_rounded,
        label: strings.text(
          speaking ? 'audio.miniplayer.pause' : 'audio.miniplayer.play',
        ),
        color: const Color(0xFFFFFFFF),
        fill: colors.redFill,
        onTap: () => run(switch (story.state) {
          SpeechState.speaking => notifier.pause(),
          SpeechState.paused => notifier.resume(),
          _ => notifier.again(),
        }),
      ),
      if (story.inBook) ...<Widget>[
        _PlayerButton(
          key: againKey,
          icon: Icons.replay_rounded,
          label: strings.text('audio.player.again'),
          color: colors.ink,
          onTap: () => run(notifier.again()),
        ),
        _PlayerButton(
          key: nextKey,
          icon: Icons.skip_next_rounded,
          label: strings.text('audio.player.next'),
          color: colors.ink,
          // Nach der letzten Geschichte der Stadt bleibt er stehen und ist
          // aus, damit die übrigen Knöpfe nicht unter dem Finger wegrutschen.
          onTap: story.hasNext ? () => run(notifier.next()) : null,
        ),
      ],
      close,
    ];
  }
}

class _PlayerButton extends StatelessWidget {
  const _PlayerButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.fill,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color color;

  /// Die runde Fläche dahinter, 44 wie in der Quelle, oder keine.
  final Color? fill;

  /// `null` heißt aus.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: StoryPlayerBar.buttonSize,
          child: Center(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
              child: Icon(
                icon,
                size: 26,
                color: enabled ? color : color.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
