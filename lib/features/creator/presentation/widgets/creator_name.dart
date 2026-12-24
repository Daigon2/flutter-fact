import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Titel, dazu freiwillig Quelle und Kategorie (P107).
///
/// Die Kategorien stehen als Strauß untereinander, alle auf einmal. Eine
/// Reihe zum Wischen verriet nur am Rand, dass es mehr als fünf sind.
class CreatorName extends ConsumerWidget {
  /// Erzeugt den Schritt.
  const CreatorName({
    required this.title,
    required this.source,
    required this.onEdit,
    required this.onBack,
    required this.onClose,
    required this.onNext,
    super.key,
  });

  /// Der Titel.
  final TextEditingController title;

  /// Die Quelle.
  final TextEditingController source;

  /// Ändert den Entwurf.
  final void Function(StoryDraft Function(StoryDraft draft) change) onEdit;

  /// Zurück zum Text.
  final VoidCallback onBack;

  /// Den Creator verlassen.
  final VoidCallback onClose;

  /// Zur Vorschau.
  final VoidCallback onNext;

  /// Titelfeld.
  static const Key titleKey = Key('creator-title');

  /// Quellenfeld.
  static const Key sourceKey = Key('creator-source');

  /// „Ansehen“.
  static const Key nextKey = Key('creator-next');

  /// Eine Sprache der Geschichte.
  static Key languageKey(String code) => Key('creator-language-$code');

  /// Ein Ballon aus dem Strauß.
  static Key categoryKey(String id) => Key('creator-category-$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final StoryDraft draft = ref.watch(creatorDraftProvider);
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bool hasTitle = draft.title.trim().isNotEmpty;
    return ColoredBox(
      color: colors.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(height: safe.top),
          CreatorTopBar(
            backLabel: strings.text('common.back'),
            closeLabel: strings.text('common.close'),
            onBack: onBack,
            onClose: onClose,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ExcludeSemantics(
                    child: KeepWordsWhole(
                      child: Text(
                        strings.text('creator.name.question'),
                        style: creatorQuestion(colors),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _title(strings, colors, isEmpty: draft.title.isEmpty),
                  const SizedBox(height: 26),
                  ExcludeSemantics(
                    child: Text.rich(
                      TextSpan(
                        text: '${strings.text('creator.name.source')} ',
                        children: <InlineSpan>[
                          TextSpan(
                            text: strings.text('creator.name.optional'),
                            style: creatorText(colors),
                          ),
                        ],
                      ),
                      style: creatorQuestion(colors),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _source(strings, colors),
                  const SizedBox(height: 8),
                  KeepWordsWhole(
                    child: Text(
                      strings.text('creator.name.sourceShown'),
                      style: creatorText(colors, 13),
                    ),
                  ),
                  const SizedBox(height: 26),
                  _Language(
                    selected:
                        draft.languageCode ??
                        ref.watch(appLanguageProvider).code,
                    onTap: (String code) =>
                        onEdit((StoryDraft d) => d.inLanguage(code)),
                  ),
                  const SizedBox(height: 34),
                  Semantics(
                    header: true,
                    child: KeepWordsWhole(
                      child: Text(
                        strings.text('creator.name.balloon'),
                        textAlign: TextAlign.center,
                        style: creatorQuestion(
                          colors,
                        ).copyWith(fontSize: 17, color: colors.ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  KeepWordsWhole(
                    child: Text(
                      strings.text('creator.name.balloonOpen'),
                      textAlign: TextAlign.center,
                      style: creatorText(colors),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Bunch(
                    selected: draft.categoryId,
                    onTap: (String id) {
                      unawaited(HapticFeedback.selectionClick());
                      onEdit(
                        (StoryDraft d) => d.categoryId == id
                            ? d.copyWith(clearCategory: true)
                            : d.copyWith(categoryId: id),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          // Beim Tippen klein wie „Weiter“ beim Schreiben, damit Platz für den
          // Text bleibt.
          if (keyboard > 0)
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, keyboard + 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: hasTitle
                        ? const SizedBox.shrink()
                        // Wie beim Schreiben: neben der Tastatur ist für mehr
                        // kein Platz (E-666).
                        : MediaQuery.withClampedTextScaling(
                            maxScaleFactor: creatorHeadingMaxScale,
                            child: KeepWordsWhole(
                              child: Text(
                                strings.text('creator.name.missing'),
                                style: creatorText(colors),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  CreatorNextButton(
                    key: nextKey,
                    label: strings.text('creator.name.look'),
                    onPressed: hasTitle ? onNext : null,
                  ),
                ],
              ),
            )
          else
            _Foot(
              hint: hasTitle ? null : strings.text('creator.name.missing'),
              child: Opacity(
                opacity: hasTitle ? 1 : 0.45,
                child: PrimaryButton(
                  key: nextKey,
                  label: strings.text('creator.name.look'),
                  onPressed: hasTitle ? onNext : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _title(
    AppStrings strings,
    FactColors colors, {
    required bool isEmpty,
  }) => Semantics(
    label: strings.text('creator.name.question'),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: creatorHeadingMaxScale,
      child: Builder(
        builder: (BuildContext context) => TextField(
          key: titleKey,
          controller: title,
          autofocus: isEmpty && !MediaQuery.accessibleNavigationOf(context),
          onChanged: (String text) =>
              onEdit((StoryDraft d) => d.copyWith(title: text)),
          maxLines: null,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: <TextInputFormatter>[
            LengthLimitingTextInputFormatter(creatorMaxTitle),
            // Ein eingefügter Umbruch gehört nicht in einen Titel.
            FilteringTextInputFormatter.deny(
              RegExp(r'[\r\n]'),
              replacementString: ' ',
            ),
          ],
          style: creatorHeading(colors, 34),
          decoration: InputDecoration(
            hintText: strings.text('creator.name.placeholder'),
            hintMaxLines: 3,
            maintainHintSize: false,
            hintStyle: creatorHeading(
              colors,
              34,
            ).copyWith(color: colors.ink3Text),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
          ),
        ),
      ),
    ),
  );

  Widget _source(AppStrings strings, FactColors colors) => Semantics(
    label:
        '${strings.text('creator.name.source')} '
        '${strings.text('creator.name.optional')}',
    child: TextField(
      key: sourceKey,
      controller: source,
      onChanged: (String text) =>
          onEdit((StoryDraft d) => d.copyWith(source: text)),
      maxLines: null,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.done,
      textCapitalization: TextCapitalization.sentences,
      style: FactTypography.bodyEmphasis.copyWith(
        fontSize: 17,
        height: 1.4,
        color: colors.ink,
      ),
      decoration: InputDecoration(
        hintText: strings.text('creator.name.sourcePlaceholder'),
        hintMaxLines: 3,
        maintainHintSize: false,
        hintStyle: FactTypography.bodyText.copyWith(
          fontSize: 17,
          height: 1.4,
          color: colors.ink3Text,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: UnderlineInputBorder(
          borderSide: BorderSide(color: colors.border2),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: colors.border2),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: colors.red, width: 2),
        ),
      ),
    ),
  );
}

/// In welcher Sprache die Geschichte steht (P121, E-663). Vorgewählt ist die der
/// App; geraten wird nichts.
class _Language extends ConsumerWidget {
  const _Language({required this.selected, required this.onTap});

  final String selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        KeepWordsWhole(
          child: Text(
            strings.text('creator.name.language'),
            style: creatorQuestion(colors),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final AppLanguage language in AppLanguage.values)
              Semantics(
                key: CreatorName.languageKey(language.code),
                container: true,
                inMutuallyExclusiveGroup: true,
                checked: language.code == selected,
                child: Material(
                  color: language.code == selected
                      ? colors.ink
                      : colors.surface3,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onTap(language.code),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 6,
                        ),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: KeepWordsWhole(
                            child: Text(
                              strings.text('lang.${language.code}'),
                              style: FactTypography.heading.copyWith(
                                fontSize: 14,
                                color: language.code == selected
                                    ? colors.bg
                                    : colors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Der Fuß mit dem Knopf, darüber höchstens ein Satz.
class _Foot extends StatelessWidget {
  const _Foot({required this.hint, required this.child});

  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          math.max(MediaQuery.paddingOf(context).bottom, 12) + 8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (hint case final String text) ...<Widget>[
              KeepWordsWhole(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: creatorText(colors),
                ),
              ),
              const SizedBox(height: 10),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Der Strauß: ein Ballon je Kategorie in versetzten Höhen, bei großer Schrift Kapseln.
class _Bunch extends ConsumerWidget {
  const _Bunch({required this.selected, required this.onTap});

  final String? selected;
  final ValueChanged<String> onTap;

  /// Um so viel hängt ein Ballon tiefer, je Spalte.
  static const List<double> _drop = <double>[14, 0, 22, 6];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    if (hasCreatorLargeText(context)) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: <Widget>[
          for (final String id in creatorCategoryIds)
            _Capsule(
              key: CreatorName.categoryKey(id),
              category: FactCategory.ofId(id),
              label: strings.text(FactCategory.ofId(id).nameKey),
              isSelected: id == selected,
              onTap: () => onTap(id),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final int columns = box.maxWidth >= 320 ? 4 : 3;
        return Column(
          children: <Widget>[
            for (int row = 0; row < creatorCategoryIds.length; row += columns)
              // Die letzte Reihe ist nicht voll und steht dann in der Mitte.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final (int column, String id)
                      in creatorCategoryIds.skip(row).take(columns).indexed)
                    SizedBox(
                      width: box.maxWidth / columns,
                      child: _Picked(
                        key: CreatorName.categoryKey(id),
                        category: FactCategory.ofId(id),
                        label: strings.text(FactCategory.ofId(id).nameKey),
                        isSelected: id == selected,
                        drop: _drop[column],
                        onTap: () => onTap(id),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Ein Ballon aus dem Strauß mit seinem Namen an der Schnur.
class _Picked extends StatelessWidget {
  const _Picked({
    required this.category,
    required this.label,
    required this.isSelected,
    required this.drop,
    required this.onTap,
    super.key,
  });

  final FactCategory category;
  final String label;
  final bool isSelected;
  final double drop;
  final VoidCallback onTap;

  /// Höhe einer Zelle, mit Platz für zwei Zeilen Name und die Schnur.
  static const double _height = 134;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: _height,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: isSelected ? 1 : 0),
            duration: creatorMotion(context, 200),
            curve: creatorCurve,
            builder: (BuildContext context, double t, _) {
              final CreatorBalloon balloon = CreatorBalloon(
                headSize: 44 + 12 * t,
                category: category,
                isGlowing: isSelected,
                hasGround: false,
              );
              // Der Kopf wächst nach oben, der Name bleibt stehen.
              final double headBottom = drop + 62;
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: <Widget>[
                  Positioned(
                    top: headBottom - balloon.headY - balloon.headSize / 2,
                    child: ExcludeSemantics(child: balloon),
                  ),
                  Positioned(
                    top: headBottom + 7,
                    // Zwischen zwei Namen bleibt Luft. Nur ein einzelnes langes
                    // Wort darf hinaus, sonst bräche es mittendrin um.
                    left: label.contains(' ') ? 3 : -8,
                    right: label.contains(' ') ? 3 : -8,
                    child: Center(
                      child: _NameTag(
                        label: label,
                        isSelected: isSelected,
                        colors: colors,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NameTag extends StatelessWidget {
  const _NameTag({
    required this.label,
    required this.isSelected,
    required this.colors,
  });

  final String label;
  final bool isSelected;
  final FactColors colors;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: isSelected ? colors.ink : colors.surface3,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      child: KeepWordsWhole(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: FactTypography.heading.copyWith(
            fontSize: 11,
            height: 1.15,
            color: isSelected ? colors.bg : colors.ink,
          ),
        ),
      ),
    ),
  );
}

class _Capsule extends StatelessWidget {
  const _Capsule({
    required this.category,
    required this.label,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  final FactCategory category;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      child: Material(
        color: isSelected ? colors.ink : colors.surface3,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ExcludeSemantics(
                    child: MediaQuery.withNoTextScaling(
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(category.colorArgb),
                        ),
                        child: KeepWordsWhole(
                          child: Text(
                            category.emoji,
                            style: const TextStyle(fontSize: 18, height: 1),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Ein Name trennt sich nicht mitten im Wort, lieber wird er
                  // etwas kleiner.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: KeepWordsWhole(
                        child: Text(
                          label,
                          style: FactTypography.heading.copyWith(
                            fontSize: 14,
                            color: isSelected ? colors.bg : colors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
