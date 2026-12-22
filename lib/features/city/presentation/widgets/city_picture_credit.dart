import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Wo die App ein Bild einfärbt, für den Hinweis auf Änderungen.
enum CityPictureTint {
  /// Hier nicht.
  none,

  /// Auf der Karte, zu der der Nachweis gehört.
  here,

  /// Auf manchen Karten der Stadt, für die Liste aller Nachweise.
  onSomeCards,
}

/// Der kurze Nachweis auf dem Bild: Urheber und Lizenz.
String cityPictureShortCredit(CityPicture picture, AppStrings strings) =>
    '${picture.author} · '
    '${picture.license == CityPictureLicense.publicDomain ? strings.text('cityintro.credit.publicDomain') : picture.license.shortName}';

/// Der kurze Nachweis als Schild auf dem Bild. Ein Tipp öffnet den ganzen
/// (P95).
class CityPictureCreditBadge extends ConsumerWidget {
  /// Erzeugt das Schild zu [picture].
  const CityPictureCreditBadge({
    required this.picture,
    required this.tint,
    super.key,
  });

  /// Das Bild, auf dem das Schild liegt.
  final CityPicture picture;

  /// Ob die Karte es einfärbt.
  final CityPictureTint tint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String credit = cityPictureShortCredit(picture, strings);
    void open() =>
        unawaited(showCityPictureCredit(context, picture: picture, tint: tint));
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: strings.text(
        'cityintro.credit.label',
        params: <String, String>{'credit': credit},
      ),
      hint: strings.text('cityintro.credit.hint'),
      onTap: open,
      child: GestureDetector(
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
                    credit,
                    textAlign: TextAlign.end,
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

/// Öffnet den ganzen Nachweis zu [picture] als Blatt.
Future<void> showCityPictureCredit(
  BuildContext context, {
  required CityPicture picture,
  required CityPictureTint tint,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (BuildContext context) =>
      _CityPictureCreditSheet(picture: picture, tint: tint),
);

class _CityPictureCreditSheet extends ConsumerWidget {
  const _CityPictureCreditSheet({required this.picture, required this.tint});

  final CityPicture picture;
  final CityPictureTint tint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            CityPictureAttribution(picture: picture, tint: tint),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                // `context.pop()` und nicht `Navigator.pop`: ADR-004.
                onPressed: () => context.pop(),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: colors.ink,
                  textStyle: FactTypography.heading.copyWith(fontSize: 15),
                ),
                child: Text(strings.text('common.close')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Der vollständige Nachweis: Titel, Urheber, Änderungen und die Links zu
/// Fundstelle und Lizenz.
///
/// Geöffnet wird nur auf Tipp. Geht kein Browser auf, steht die Adresse direkt
/// darunter: eine `SnackBar` läge hinter dem Blatt.
class CityPictureAttribution extends ConsumerStatefulWidget {
  /// Erzeugt den Nachweis zu [picture].
  const CityPictureAttribution({
    required this.picture,
    required this.tint,
    super.key,
  });

  /// Das Bild.
  final CityPicture picture;

  /// Ob und wo die App es einfärbt.
  final CityPictureTint tint;

  @override
  ConsumerState<CityPictureAttribution> createState() =>
      _CityPictureAttributionState();
}

class _CityPictureAttributionState
    extends ConsumerState<CityPictureAttribution> {
  /// Die Adresse, die sich nicht öffnen ließ.
  Uri? _failed;

  Future<void> _open(Uri address) async {
    final LinkOpener links = ref.read(linkOpenerProvider);
    final bool opened = await links.open(address);
    if (!mounted) return;
    setState(() => _failed = opened ? null : address);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final CityPicture picture = widget.picture;
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 14,
      height: 1.4,
      color: colors.ink2,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(_credit(strings), style: body.copyWith(color: colors.ink)),
        const SizedBox(height: 4),
        Text(_changes(strings), style: body),
        Wrap(
          spacing: 20,
          children: <Widget>[
            _link(strings.text('cityintro.credit.source'), picture.sourceUri),
            if (picture.originalUri case final Uri original)
              _link(strings.text('cityintro.credit.original'), original),
            _link(
              picture.license == CityPictureLicense.publicDomain
                  ? strings.text('cityintro.credit.publicDomainLink')
                  : strings.text(
                      'cityintro.credit.license',
                      params: <String, String>{
                        'name': picture.license.shortName,
                      },
                    ),
              picture.licenseUri,
            ),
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

  String _credit(AppStrings strings) {
    final CityPicture picture = widget.picture;
    if (picture.requestedCredit case final String wanted) {
      return wanted;
    }
    final String line = strings.text(
      'cityintro.credit.titleBy',
      params: <String, String>{
        'title': picture.title,
        'author': picture.author,
      },
    );
    return switch (picture.editor) {
      final String editor =>
        '$line, ${strings.text('cityintro.credit.editedBy', params: <String, String>{'editor': editor})}',
      null => line,
    };
  }

  String _changes(AppStrings strings) => <String>[
    strings.text('cityintro.credit.changes'),
    if (widget.picture.numberPlatesObscured)
      strings.text('cityintro.credit.changesPlates'),
    ...switch (widget.tint) {
      CityPictureTint.none => const <String>[],
      CityPictureTint.here => <String>[
        strings.text('cityintro.credit.changesTint'),
      ],
      CityPictureTint.onSomeCards => <String>[
        strings.text('cityintro.credit.changesTintSome'),
      ],
    },
  ].join(', ');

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
