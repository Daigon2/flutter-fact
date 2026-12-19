import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/notifiers/creator_position_provider.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Breite und Länge mit Himmelsrichtung, vier Nachkommastellen.
///
/// Die Quelle schreibt immer „° N“ und „° E“ (`screen-creator.jsx:304`), auch
/// südlich des Äquators und westlich von Greenwich; dort stünde ein Minus vor
/// „N“ (E-176).
String creatorCoordinates(double latitude, double longitude) =>
    '${latitude.abs().toStringAsFixed(4)}° ${latitude < 0 ? 'S' : 'N'} · '
    '${longitude.abs().toStringAsFixed(4)}° ${longitude < 0 ? 'W' : 'E'}';

/// Eine eigene Geschichte schreiben, `screen-creator.jsx` (P66).
///
/// Ohne Foto (D23) in drei Schritten statt vier: Ort und Wissen, Quelle,
/// Vorschau (J58). Ohne Konto zeigt die Seite den Weg zur Anmeldung, wie das
/// Konto-Blatt der Quelle (`app.jsx:864-866`); einreichen kann nur ein Konto
/// (`private.command_begin` verlangt es).
///
/// Die Wege nach außen kommen als Rückrufe aus `app_routes.dart` (Regel 27).
class CreatorPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const CreatorPage({
    required this.onClose,
    required this.onSignIn,
    required this.onShowStories,
    super.key,
  });

  /// Schließen.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  /// Nach dem Einreichen zu „Meine Geschichten“.
  final VoidCallback onShowStories;

  /// Der Knopf „Weiter“ und „Einreichen“.
  static const Key nextKey = Key('creator-next');

  /// Der Knopf „Zurück“ zwischen den Schritten.
  static const Key backKey = Key('creator-back');

  /// Titelfeld.
  static const Key titleKey = Key('creator-title');

  /// Textfeld.
  static const Key bodyKey = Key('creator-body');

  /// Quellenfeld.
  static const Key sourceKey = Key('creator-source');

  /// Ein Kategorie-Chip.
  static Key categoryKey(String id) => Key('creator-category-$id');

  @override
  ConsumerState<CreatorPage> createState() => _CreatorPageState();
}

class _CreatorPageState extends ConsumerState<CreatorPage> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late final TextEditingController _source;
  SubmissionFailureKind? _failure;

  @override
  void initState() {
    super.initState();
    final StoryDraft draft = ref.read(creatorDraftProvider);
    _title = TextEditingController(text: draft.title);
    _body = TextEditingController(text: draft.body);
    _source = TextEditingController(text: draft.source);
    // Ein früheres „Eingereicht“ gilt nicht für diesen Besuch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(creatorSubmitProvider.notifier).reset();
      }
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _source.dispose();
    super.dispose();
  }

  void _edit(StoryDraft Function(StoryDraft draft) change) {
    setState(() => _failure = null);
    unawaited(ref.read(creatorDraftProvider.notifier).edit(change));
  }

  Future<void> _submit(CreatorFix fix) async {
    final SubmissionFailureKind? failure = await ref
        .read(creatorSubmitProvider.notifier)
        .submit(
          latitude: fix.latitude,
          longitude: fix.longitude,
          languageCode: ref.read(appLanguageProvider).code,
        );
    if (mounted) {
      setState(() => _failure = failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool signedIn = ref.watch(creatorAccountProvider) != null;
    final bool done =
        ref.watch(creatorSubmitProvider) == CreatorSubmitStatus.done;
    final StoryDraft draft = ref.watch(creatorDraftProvider);
    return Material(
      color: colors.bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: widget.onClose,
                tooltip: strings.text('creator.back'),
                icon: Icon(Icons.close, color: colors.ink),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _banner(strings, step: signedIn && !done ? draft.step : 0),
                    const SizedBox(height: 16),
                    if (!signedIn)
                      ..._guest(strings, colors)
                    else if (done)
                      ..._done(strings, colors)
                    else
                      ..._step(strings, colors, draft),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Das violette Band der Quelle (`screen-creator.jsx:233-251`), dunkler,
  /// damit die weiße Schrift 4,5 : 1 hält.
  Widget _banner(AppStrings strings, {required int step}) {
    final List<String> names = strings.hasTextList('creator.steps')
        ? strings.textList('creator.steps')
        : const <String>[];
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(20)),
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF7C3AC0), Color(0xFF6B2FA8)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (step > 0)
            Text(
              '${strings.text('creator.stepLabel')} $step/3'
                      '${step < names.length ? ' · ${names[step]}' : ''}'
                  .toUpperCase(),
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                letterSpacing: 0.2,
                color: Colors.white,
              ),
            ),
          Text(
            strings.text('creator.header'),
            style: FactTypography.heading.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 26,
              height: 1.1,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _guest(AppStrings strings, FactColors colors) => <Widget>[
    Text(strings.text('profil.creatorNeedsAccount'), style: _bodyStyle(colors)),
    const SizedBox(height: 20),
    PrimaryButton(
      label: strings.text('profil.signInOrCreate'),
      onPressed: widget.onSignIn,
    ),
  ];

  List<Widget> _done(AppStrings strings, FactColors colors) => <Widget>[
    Text(
      strings.text('creator.submittedThanks'),
      style: FactTypography.heading.copyWith(
        fontWeight: FontWeight.w900,
        fontSize: 18,
        height: 1.3,
        color: colors.ink,
      ),
    ),
    const SizedBox(height: 8),
    Text(strings.text('creator.reviewPending'), style: _bodyStyle(colors)),
    const SizedBox(height: 20),
    PrimaryButton(
      key: CreatorPage.nextKey,
      label: strings.text('wallet.myStoriesLabel'),
      onPressed: widget.onShowStories,
    ),
  ];

  List<Widget> _step(AppStrings strings, FactColors colors, StoryDraft draft) {
    final AsyncValue<CreatorFix> fix = ref.watch(creatorPositionProvider);
    switch (draft.step) {
      case 2:
        return <Widget>[
          _label(strings.text('creator.sourceLabel'), colors),
          _field(
            key: CreatorPage.sourceKey,
            controller: _source,
            hint: strings.text('creator.sourcePlaceholder'),
            label: strings.text('creator.sourceLabel'),
            colors: colors,
            onChanged: (String v) => _edit((d) => d.copyWith(source: v)),
          ),
          const SizedBox(height: 6),
          Text(strings.text('creator.sourceNote'), style: _smallStyle(colors)),
          const SizedBox(height: 20),
          _nav(
            strings,
            label: strings.text('creator.toPreview'),
            onNext: () => _edit((d) => d.copyWith(step: 3)),
            onBack: () => _edit((d) => d.copyWith(step: 1)),
          ),
        ];
      case 3:
        final CreatorFix? at = fix.value;
        final bool ready =
            at != null &&
            draft.problemAt(
                  languageCode: ref.watch(appLanguageProvider).code,
                  latitude: at.latitude,
                  longitude: at.longitude,
                  cityId: ref
                      .watch(creatorCityAtProvider)(at.latitude, at.longitude)
                      ?.cityId,
                ) ==
                null;
        final bool sending =
            ref.watch(creatorSubmitProvider) == CreatorSubmitStatus.sending;
        return <Widget>[
          _preview(strings, colors, draft, at),
          const SizedBox(height: 14),
          if (at == null) ...<Widget>[
            _location(strings, colors, fix),
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              border: Border.all(color: colors.border),
            ),
            child: Text(
              strings.text('creator.reviewPending'),
              style: _bodyStyle(colors),
            ),
          ),
          if (_failure != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              strings.text(
                _failure == SubmissionFailureKind.invalid
                    ? 'creator.tooLong'
                    : 'creator.submitFailed',
              ),
              style: _bodyStyle(colors).copyWith(color: colors.redText),
            ),
          ],
          const SizedBox(height: 20),
          _nav(
            strings,
            label: strings.text(
              sending ? 'creator.submitting' : 'creator.submit',
            ),
            onNext: ready && !sending ? () => unawaited(_submit(at)) : null,
            onBack: sending ? null : () => _edit((d) => d.copyWith(step: 2)),
          ),
        ];
      default:
        final StoryDraftProblem? problem = draft.problem;
        final bool typed = draft.title.isNotEmpty || draft.body.isNotEmpty;
        return <Widget>[
          _location(strings, colors, fix),
          const SizedBox(height: 16),
          _label(strings.text('creator.titleLabel'), colors),
          _field(
            key: CreatorPage.titleKey,
            controller: _title,
            hint: strings.text('creator.titlePlaceholder'),
            label: strings.text('creator.titleLabel'),
            colors: colors,
            maxLength: creatorMaxTitle,
            onChanged: (String v) => _edit((d) => d.copyWith(title: v)),
          ),
          const SizedBox(height: 14),
          _label(strings.text('creator.categoryLabel'), colors),
          _categories(strings, colors, draft.categoryId),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _label(strings.text('creator.bodyLabel'), colors),
              ),
              Text(
                '${draft.bodyLength >= creatorMinBody ? '✓ ' : ''}'
                '${strings.text('creator.bodyCounter', params: <String, String>{'n': '${draft.bodyLength}', 'min': '$creatorMinBody'})}',
                style: FactTypography.mono.copyWith(
                  fontSize: 11,
                  color: colors.ink2,
                ),
              ),
            ],
          ),
          _field(
            key: CreatorPage.bodyKey,
            controller: _body,
            hint: strings.text('creator.bodyPlaceholder'),
            label: strings.text('creator.bodyLabel'),
            colors: colors,
            lines: 6,
            onChanged: (String v) => _edit((d) => d.copyWith(body: v)),
          ),
          if (problem != null && typed) ...<Widget>[
            const SizedBox(height: 8),
            Text(_problemText(strings, problem), style: _smallStyle(colors)),
          ],
          const SizedBox(height: 20),
          _nav(
            strings,
            label: strings.text('creator.next'),
            onNext: problem == null
                ? () => _edit((d) => d.copyWith(step: 2))
                : null,
          ),
        ];
    }
  }

  static String _problemText(AppStrings strings, StoryDraftProblem problem) =>
      switch (problem) {
        StoryDraftProblem.title => strings.text('creator.errTitle'),
        StoryDraftProblem.category => strings.text('creator.errCategory'),
        StoryDraftProblem.body => strings.text(
          'creator.errBody',
          params: <String, String>{'min': '$creatorMinBody'},
        ),
        StoryDraftProblem.tooLong => strings.text('creator.tooLong'),
      };

  Widget _nav(
    AppStrings strings, {
    required String label,
    required VoidCallback? onNext,
    VoidCallback? onBack,
  }) => Row(
    children: <Widget>[
      if (onBack != null ||
          ref.watch(creatorDraftProvider).step > 1) ...<Widget>[
        OutlinedButton(
          key: CreatorPage.backKey,
          onPressed: onBack,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 52),
            foregroundColor: context.factColors.ink,
            side: BorderSide(color: context.factColors.border2),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
          ),
          child: Text('← ${strings.text('creator.back')}'),
        ),
        const SizedBox(width: 10),
      ],
      Expanded(
        child: PrimaryButton(
          key: CreatorPage.nextKey,
          label: label,
          onPressed: onNext,
        ),
      ),
    ],
  );

  Widget _location(
    AppStrings strings,
    FactColors colors,
    AsyncValue<CreatorFix> fix,
  ) {
    final CreatorFix? at = fix.value;
    final String heading = at != null
        ? strings.text('creator.locationFound')
        : fix.hasError
        ? strings.text('creator.locationUnavailable')
        : strings.text('creator.locationSearching');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(
          color: fix.hasError && at == null ? colors.red : colors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            heading.toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              letterSpacing: 0.15,
              color: colors.ink2,
            ),
          ),
          const SizedBox(height: 3),
          if (at != null) ...<Widget>[
            Text(
              ref
                      .watch(creatorCityAtProvider)(at.latitude, at.longitude)
                      ?.name ??
                  strings.text('creator.locationYours'),
              style: FactTypography.heading.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${creatorCoordinates(at.latitude, at.longitude)} · '
              '±${at.accuracyInMeters.round()} m',
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                color: colors.ink3Text,
              ),
            ),
          ] else if (fix.hasError) ...<Widget>[
            Text(
              strings.text('creator.locationUnavailableBody'),
              style: _bodyStyle(colors),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () =>
                  unawaited(ref.read(creatorPositionProvider.notifier).retry()),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.border2),
              ),
              child: Text(strings.text('creator.locationRetry')),
            ),
          ] else
            Text(
              strings.text('creator.locationRequesting'),
              style: _bodyStyle(colors),
            ),
        ],
      ),
    );
  }

  /// Kategorie Pflicht, ein zweiter Tipp nimmt sie zurück
  /// (`screen-creator.jsx:420-440`). Gewählt mit Rand und Tönung in der
  /// Kategoriefarbe; Schrift bleibt dunkel, weil Weiß auf Gelb oder Hellblau
  /// unter 4,5 : 1 fällt.
  Widget _categories(AppStrings strings, FactColors colors, String? selected) =>
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final String id in creatorCategoryIds)
            _chip(strings, colors, FactCategory.ofId(id), id == selected),
        ],
      );

  Widget _chip(
    AppStrings strings,
    FactColors colors,
    FactCategory category,
    bool selected,
  ) {
    final Color tone = Color(category.colorArgb);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: InkWell(
        key: CreatorPage.categoryKey(category.id),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        onTap: () => _edit(
          (d) => selected
              ? d.copyWith(clearCategory: true)
              : d.copyWith(categoryId: category.id),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
                    tone.withValues(alpha: 0.14),
                    colors.surface2,
                  )
                : colors.surface2,
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            border: Border.all(
              color: selected ? tone : colors.border,
              width: selected ? 2 : 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ExcludeSemantics(child: Text(category.emoji)),
              const SizedBox(width: 6),
              Text(
                strings.text(category.nameKey),
                style: FactTypography.heading.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: colors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview(
    AppStrings strings,
    FactColors colors,
    StoryDraft draft,
    CreatorFix? at,
  ) {
    final String? categoryId = draft.categoryId;
    final FactCategory? category = categoryId == null
        ? null
        : FactCategory.ofId(categoryId);
    final String source = draft.source.trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (category != null)
            Text(
              '${category.emoji} ${strings.text(category.nameKey).toUpperCase()}',
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                letterSpacing: 0.2,
                color: colors.ink2,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            draft.title.trim().isEmpty
                ? strings.text('creator.unnamedFact')
                : draft.title.trim(),
            style: FactTypography.heading.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 20,
              height: 1.2,
              color: colors.ink,
            ),
          ),
          if (draft.body.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(draft.body.trim(), style: _bodyStyle(colors)),
          ],
          if (at != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '${ref.watch(creatorCityAtProvider)(at.latitude, at.longitude)?.name ?? strings.text('creator.locationYours')}'
              ' · ${creatorCoordinates(at.latitude, at.longitude)}',
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                color: colors.ink3Text,
              ),
            ),
          ],
          if (source.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              strings.text(
                'creator.sourcePrefix',
                params: <String, String>{'source': source},
              ),
              style: _smallStyle(colors),
            ),
          ],
        ],
      ),
    );
  }

  Widget _label(String text, FactColors colors) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: FactTypography.heading.copyWith(
        fontWeight: FontWeight.w800,
        fontSize: 14,
        color: colors.ink,
      ),
    ),
  );

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String hint,
    required String label,
    required FactColors colors,
    required ValueChanged<String> onChanged,
    int lines = 1,
    int? maxLength,
  }) => Semantics(
    label: label,
    child: TextField(
      key: key,
      controller: controller,
      onChanged: onChanged,
      minLines: lines,
      maxLines: lines == 1 ? 1 : null,
      maxLength: maxLength,
      style: FactTypography.bodyText.copyWith(fontSize: 16, color: colors.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: FactTypography.bodyText.copyWith(
          fontSize: 16,
          color: colors.ink3Text,
        ),
        counterText: '',
        filled: true,
        fillColor: colors.surface2,
        border: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: colors.border),
        ),
      ),
    ),
  );

  static TextStyle _bodyStyle(FactColors colors) => FactTypography.bodyText
      .copyWith(fontSize: 15, height: 1.5, color: colors.ink2);

  static TextStyle _smallStyle(FactColors colors) => FactTypography.bodyText
      .copyWith(fontSize: 13, height: 1.45, color: colors.ink2);
}
