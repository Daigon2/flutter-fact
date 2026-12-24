import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob es den Namen an der Geschichte überhaupt zu wählen gibt (P111): der Server
/// kann es, und das Konto hat einen Benutzernamen. Ist der nur noch nicht
/// geladen, gilt ja.
///
/// Fehlt die Auskunft des Servers, entscheidet [isChosen]: ein eingeschalteter
/// Name muss immer zu sehen und auszuschalten sein.
bool canChooseStoryName(WidgetRef ref, {required bool isChosen}) =>
    (ref.watch(storyNameKnownProvider) ?? isChosen) &&
    switch (ref.watch(creatorUsernameProvider)) {
      AsyncData<String?>(:final String? value) => value != null,
      _ => true,
    };

/// Der Schalter „Mit meinem Namen“, und was er bedeutet.
///
/// Das Schildchen darunter zeigt, was später an der Geschichte steht. Es wechselt
/// mit dem Schalter, damit man die Wirkung sieht, ohne nach oben zu blättern.
class StoryNameCard extends ConsumerWidget {
  /// Erzeugt ihn.
  const StoryNameCard({
    required this.isShown,
    required this.onChanged,
    required this.detail,
    required this.warnsOfBlock,
    this.isHidden = false,
    this.trouble,
    this.onRetry,
    super.key,
  });

  /// Wo der Schalter steht.
  final bool isShown;

  /// Ob trotz eingeschaltetem Schalter niemand den Namen sieht (E-313), weil er
  /// nicht mehr erlaubt ist. Dann steht der Grund dabei (J118).
  final bool isHidden;

  /// Umlegen, `null` solange es nicht geht.
  final ValueChanged<bool>? onChanged;

  /// Wer den Namen sieht und wann er sich ändern lässt.
  final String detail;

  /// Ob die Folge eines Blocks dabeisteht: wer eine benannte Geschichte
  /// blockiert, verliert auch die unbenannten derselben Person und kann sie ihr
  /// damit zuordnen (`p108-creator-server.md`, Abschnitt 5).
  final bool warnsOfBlock;

  /// Was schiefging.
  final String? trouble;

  /// Noch einmal versuchen.
  final VoidCallback? onRetry;

  /// Der Schalter.
  static const Key switchKey = Key('story-name-switch');

  /// „Nochmal versuchen“.
  static const Key retryKey = Key('story-name-retry');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String? name = ref.watch(creatorUsernameProvider).value;
    final ValueChanged<bool>? onChanged = this.onChanged;
    final bool isNamed = isShown && !isHidden;
    return Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        side: BorderSide(color: colors.border2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MergeSemantics(
            child: InkWell(
              onTap: onChanged == null ? null : () => onChanged(!isShown),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 10, 0),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: KeepWordsWhole(
                        child: Text(
                          strings.text('creator.byline.label'),
                          style: FactTypography.heading.copyWith(
                            fontSize: 16,
                            height: 1.25,
                            color: colors.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      key: switchKey,
                      value: isShown,
                      activeTrackColor: colors.red,
                      onChanged: onChanged,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Die Stellung sagt schon der Schalter an, außer sie täuscht.
                ExcludeSemantics(
                  excluding: !isHidden,
                  child: _resizing(
                    context,
                    AnimatedSwitcher(
                      duration: creatorMotion(context, 200),
                      switchInCurve: creatorCurve,
                      layoutBuilder: (Widget? now, List<Widget> before) =>
                          Stack(
                            alignment: AlignmentDirectional.topStart,
                            children: <Widget>[...before, ?now],
                          ),
                      child: _Nameplate(
                        key: ValueKey<bool>(isNamed),
                        isNamed: isNamed,
                        text: !isNamed
                            ? strings.text('creator.byline.off')
                            : name == null
                            ? strings.text('creator.byline.onUnnamed')
                            : strings.text(
                                'fact.toldBy',
                                params: <String, String>{'name': name},
                              ),
                      ),
                    ),
                  ),
                ),
                if (isHidden) ...<Widget>[
                  const SizedBox(height: 8),
                  KeepWordsWhole(
                    child: Text(
                      strings.text('creator.byline.blocked'),
                      style: creatorText(
                        colors,
                        13,
                      ).copyWith(color: colors.ink),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                KeepWordsWhole(
                  child: Text(detail, style: creatorText(colors, 13)),
                ),
                if (warnsOfBlock) ...<Widget>[
                  const SizedBox(height: 6),
                  KeepWordsWhole(
                    child: Text(
                      strings.text('creator.byline.block'),
                      style: creatorText(colors, 13),
                    ),
                  ),
                ],
                if (trouble case final String trouble) ...<Widget>[
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: KeepWordsWhole(
                      child: Text(
                        trouble,
                        style: creatorText(
                          colors,
                        ).copyWith(color: colors.redText),
                      ),
                    ),
                  ),
                ],
                if (onRetry case final VoidCallback onRetry)
                  TextButton(
                    key: retryKey,
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      foregroundColor: colors.redText,
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      textStyle: FactTypography.emphasis.copyWith(fontSize: 14),
                    ),
                    child: KeepWordsWhole(
                      child: Text(strings.text('creator.locationRetry')),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Mit Dauer null verträgt [AnimatedSize] keine neue Breite, etwa beim Drehen
  /// eines Tablets (P143).
  static Widget _resizing(BuildContext context, Widget child) =>
      MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: creatorMotion(context, 200),
          curve: creatorCurve,
          alignment: AlignmentDirectional.topStart,
          child: child,
        );
}

/// Das Schildchen: so steht es später an der Geschichte.
class _Nameplate extends StatelessWidget {
  const _Nameplate({required this.text, required this.isNamed, super.key});

  final String text;
  final bool isNamed;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isNamed ? colors.redText.withAlpha(0x14) : null,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(
          color: isNamed ? colors.redText.withAlpha(0x55) : colors.border2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: KeepWordsWhole(
          child: Text(
            text,
            style: FactTypography.heading.copyWith(
              fontSize: 14,
              height: 1.3,
              color: isNamed ? colors.ink : colors.ink2,
            ),
          ),
        ),
      ),
    );
  }
}

/// Was eine Freigabe bringt, mit dem Betrag des Servers. Gebucht wird dort, die
/// App verspricht nur, was er sagt.
class StoryCoins extends ConsumerWidget {
  /// Erzeugt die Zeile.
  const StoryCoins(this.coins, {super.key});

  /// Der Betrag, größer als 0.
  final int coins;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      // In der Höhe der ersten Zeile, auch bei großer Schrift.
      ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.textScalerOf(context).scale(14) * 1.45,
        ),
        child: const Center(
          widthFactor: 1,
          heightFactor: 1,
          child: ExcludeSemantics(child: _Coin()),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: KeepWordsWhole(
          child: Text(
            ref.watch(appStringsProvider).plural('creator.coins', coins),
            style: creatorText(context.factColors),
          ),
        ),
      ),
    ],
  );
}

/// Die Münze der Karte (`MapCoinPill`): dort steht, was hier versprochen wird.
class _Coin extends StatelessWidget {
  const _Coin();

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment(-0.574, -0.819),
        end: Alignment(0.574, 0.819),
        colors: <Color>[Color(0xFFFFE066), Color(0xFFF5C518)],
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(color: Color(0xFFC49A0A), offset: Offset(0, 2)),
      ],
    ),
    child: KeepWordsWhole(
      child: Text(
        '!',
        style: FactTypography.emphasis.copyWith(
          fontSize: 11,
          color: const Color(0xFF7A5C00),
        ),
        textScaler: TextScaler.noScaling,
      ),
    ),
  );
}
