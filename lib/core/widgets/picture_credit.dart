import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Öffnet eine Adresse und sagt, ob es geklappt hat. `core` kennt den
/// Link-Dienst nicht, der Aufrufer gibt `linkOpenerProvider` hinein.
typedef OpenLink = Future<bool> Function(Uri address);

/// Wem ein Bild gehört und unter welcher Lizenz es steht, fertig in der
/// Sprache der App (P95, F1).
///
/// Alles darf fehlen. Der Nachweis sagt dann, dass es fehlt, und erfindet
/// nichts.
@immutable
final class PictureCredit {
  /// Erzeugt den Nachweis.
  const PictureCredit({
    this.title,
    this.author,
    this.editor,
    this.requestedLine,
    this.licenseName,
    this.licenseUrl,
    this.licenseLabel,
    this.changes,
    this.sourceLabel,
    this.sourceUrl,
    this.originalUrl,
  });

  /// Titel des Werks.
  final String? title;

  /// Urheber, in seiner eigenen Schreibweise.
  final String? author;

  /// Wer das Bild vor uns bearbeitet hat.
  final String? editor;

  /// Die Zeile, die der Urheber wörtlich verlangt. Sie ersetzt Titel und
  /// Urheber.
  final String? requestedLine;

  /// Kurzname der Lizenz, etwa `CC BY-SA 4.0` oder „gemeinfrei“.
  final String? licenseName;

  /// Der Lizenztext.
  final Uri? licenseUrl;

  /// Beschriftung des Links zur Lizenz, sonst „Lizenz: [licenseName]“.
  final String? licenseLabel;

  /// Was an dem Bild geändert ist.
  final String? changes;

  /// Beschriftung des Links zu [sourceUrl], etwa „Quelle: Wikimedia Commons“.
  final String? sourceLabel;

  /// Die Fundstelle.
  final Uri? sourceUrl;

  /// Die erste Veröffentlichung bei Flickr.
  final Uri? originalUrl;

  /// Urheber und Lizenz in einer Zeile, für das Schild und unter einem Bild.
  String shortLine(AppStrings strings) => switch ((author, licenseName)) {
    // „©“ nur, wenn gar keine Lizenz dabeisteht (E-410).
    (final String author, null) => '© $author',
    (final String? author, final String? license) => <String>[
      author ?? strings.text('pictureCredit.noAuthor'),
      ?license,
    ].join(' · '),
  };
}

/// Urheber und Lizenz als Schild auf dem Bild. Ein Tipp öffnet den ganzen
/// Nachweis.
class PictureCreditBadge extends ConsumerWidget {
  /// Erzeugt das Schild zu [credit].
  const PictureCreditBadge({
    required this.credit,
    required this.onOpenLink,
    this.holdsBackSource = false,
    this.maxLines,
    super.key,
  });

  /// Der Nachweis.
  final PictureCredit credit;

  /// Öffnet Quelle und Lizenz.
  final OpenLink onOpenLink;

  /// Ob Titel und Quelle erst nach einer Warnung erscheinen: bei einem Rätsel,
  /// das noch offen ist (E-413).
  final bool holdsBackSource;

  /// Höchstens so viele Zeilen. Für Bildschirmleser bleibt der Text ganz.
  final int? maxLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String short = credit.shortLine(strings);
    void open() => unawaited(
      showPictureCredit(
        context,
        credit: credit,
        onOpenLink: onOpenLink,
        holdsBackSource: holdsBackSource,
      ),
    );
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: strings.text(
        'cityintro.credit.label',
        params: <String, String>{'credit': short},
      ),
      hint: strings.text('cityintro.credit.hint'),
      onTap: open,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        // 48 für den Finger, sichtbar ist nur das Schild in der Ecke.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(
            alignment: Alignment.bottomRight,
            widthFactor: 1,
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.all(8),
              // Auf dunklem Grund: die Quelle schreibt den Nachweis im hellen
              // Aussehen cremefarben auf einen cremefarbenen Auslauf.
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Color(0x99000000),
                  borderRadius: BorderRadius.all(Radius.circular(6)),
                ),
                child: Padding(
                  // Oben und unten 4 statt 2 (P67): mit 2 lag der Rand des
                  // Schilds so knapp an der Schrift, dass die Kontrastprüfung
                  // neben dem Schild maß, auf dem Bild selbst (`#4A7FA5`,
                  // 4,0 : 1). Auf dem Schild steht die Schrift auch über
                  // reinem Weiß noch bei 5,3 : 1.
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    short,
                    textAlign: TextAlign.end,
                    maxLines: maxLines,
                    overflow: maxLines == null ? null : TextOverflow.ellipsis,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 11,
                      color: const Color(0xFFFDF5E8),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Öffnet den ganzen Nachweis als Blatt.
Future<void> showPictureCredit(
  BuildContext context, {
  required PictureCredit credit,
  required OpenLink onOpenLink,
  bool holdsBackSource = false,
}) => showModalBottomSheet<void>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (BuildContext context) => _PictureCreditSheet(
    credit: credit,
    onOpenLink: onOpenLink,
    holdsBackSource: holdsBackSource,
  ),
);

class _PictureCreditSheet extends ConsumerStatefulWidget {
  const _PictureCreditSheet({
    required this.credit,
    required this.onOpenLink,
    required this.holdsBackSource,
  });

  final PictureCredit credit;
  final OpenLink onOpenLink;
  final bool holdsBackSource;

  @override
  ConsumerState<_PictureCreditSheet> createState() =>
      _PictureCreditSheetState();
}

class _PictureCreditSheetState extends ConsumerState<_PictureCreditSheet> {
  late bool _heldBack = widget.holdsBackSource;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String title = strings.text('cityintro.credit.title');
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                title,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            PictureAttribution(
              credit: _heldBack
                  ? PictureCredit(
                      author: widget.credit.author,
                      licenseName: widget.credit.licenseName,
                      licenseUrl: widget.credit.licenseUrl,
                      licenseLabel: widget.credit.licenseLabel,
                    )
                  : widget.credit,
              onOpenLink: widget.onOpenLink,
            ),
            if (_heldBack) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                strings.text('pictureCredit.mayReveal'),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  height: 1.4,
                  color: colors.ink,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _heldBack = false),
                  style: _buttonStyle(colors, left: true),
                  child: Text(strings.text('pictureCredit.showAnyway')),
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                // `context.pop()` und nicht `Navigator.pop`: ADR-004.
                onPressed: () => context.pop(),
                style: _buttonStyle(colors),
                child: Text(strings.text('common.close')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static ButtonStyle _buttonStyle(FactColors colors, {bool left = false}) =>
      TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: left ? EdgeInsets.zero : null,
        foregroundColor: colors.ink,
        textStyle: FactTypography.heading.copyWith(fontSize: 15),
      );
}

/// Der vollständige Nachweis: Titel, Urheber, Änderungen und die Links zu
/// Fundstelle und Lizenz.
///
/// Geöffnet wird nur auf Tipp. Geht kein Browser auf, steht die Adresse direkt
/// darunter: eine `SnackBar` läge hinter dem Blatt.
class PictureAttribution extends ConsumerStatefulWidget {
  /// Erzeugt den Nachweis zu [credit].
  const PictureAttribution({
    required this.credit,
    required this.onOpenLink,
    super.key,
  });

  /// Was dasteht.
  final PictureCredit credit;

  /// Öffnet die Links.
  final OpenLink onOpenLink;

  @override
  ConsumerState<PictureAttribution> createState() => _PictureAttributionState();
}

class _PictureAttributionState extends ConsumerState<PictureAttribution> {
  /// Die Adresse, die sich nicht öffnen ließ.
  Uri? _failed;

  Future<void> _open(Uri address) async {
    final bool opened = await widget.onOpenLink(address);
    if (!mounted) return;
    setState(() => _failed = opened ? null : address);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final PictureCredit credit = widget.credit;
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 14,
      height: 1.4,
      color: colors.ink2,
    );
    final String? license =
        credit.licenseLabel ??
        switch (credit.licenseName) {
          final String name => strings.text(
            'cityintro.credit.license',
            params: <String, String>{'name': name},
          ),
          null => null,
        };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          _creditLine(credit, strings),
          style: body.copyWith(color: colors.ink),
        ),
        if (credit.changes case final String changes) ...<Widget>[
          const SizedBox(height: 4),
          Text(changes, style: body),
        ],
        if (license == null || credit.licenseUrl == null) ...<Widget>[
          const SizedBox(height: 4),
          Text(license ?? strings.text('pictureCredit.noLicense'), style: body),
        ],
        Wrap(
          spacing: 20,
          children: <Widget>[
            if (credit.sourceUrl case final Uri source)
              _link(
                credit.sourceLabel ??
                    strings.text(
                      'pictureCredit.source',
                      params: <String, String>{'name': source.host},
                    ),
                source,
              ),
            if (credit.originalUrl case final Uri original)
              _link(strings.text('cityintro.credit.original'), original),
            if ((license, credit.licenseUrl) case (
              final String label,
              final Uri address,
            ))
              _link(label, address),
          ],
        ),
        if (_failed case final Uri address)
          Semantics(
            liveRegion: true,
            child: Text(
              strings.text(
                'cityintro.credit.openFailed',
                params: <String, String>{'address': '$address'},
              ),
              style: body.copyWith(color: colors.redText),
            ),
          ),
      ],
    );
  }

  static String _creditLine(PictureCredit credit, AppStrings strings) {
    if (credit.requestedLine case final String wanted) {
      return wanted;
    }
    final String line = switch ((credit.title, credit.author)) {
      (final String title, final String author) => strings.text(
        'cityintro.credit.titleBy',
        params: <String, String>{'title': title, 'author': author},
      ),
      (null, final String author) => strings.text(
        'pictureCredit.author',
        params: <String, String>{'author': author},
      ),
      (final String title, null) => strings.text(
        'pictureCredit.titleOnly',
        params: <String, String>{'title': title},
      ),
      (null, null) => strings.text('pictureCredit.noAuthor'),
    };
    return switch (credit.editor) {
      final String editor =>
        '$line, ${strings.text('cityintro.credit.editedBy', params: <String, String>{'editor': editor})}',
      null => line,
    };
  }

  Widget _link(String label, Uri address) => TextButton(
    onPressed: () => unawaited(_open(address)),
    style: TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: EdgeInsets.zero,
      alignment: Alignment.centerLeft,
      foregroundColor: context.factColors.ink,
      textStyle: FactTypography.bodyText.copyWith(
        fontSize: 14,
        decoration: TextDecoration.underline,
      ),
    ),
    // Innen, wie beim Link zur Datenschutzerklärung im Profil: der Knopf fasst
    // seine Kinder zu einem Knoten zusammen.
    child: Semantics(link: true, child: Text(label)),
  );
}
