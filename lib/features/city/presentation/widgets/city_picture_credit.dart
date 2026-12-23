import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo die App ein Bild einfärbt, für den Hinweis auf Änderungen.
enum CityPictureTint {
  /// Hier nicht.
  none,

  /// Auf der Karte, zu der der Nachweis gehört.
  here,

  /// Auf manchen Karten der Stadt, für die Liste aller Nachweise.
  onSomeCards,
}

/// Der Nachweis zu [picture] in der Sprache von [strings].
PictureCredit cityPictureCreditOf(
  CityPicture picture,
  AppStrings strings, {
  required CityPictureTint tint,
}) {
  final bool publicDomain = picture.license == CityPictureLicense.publicDomain;
  return PictureCredit(
    title: picture.title,
    author: picture.author,
    editor: picture.editor,
    requestedLine: picture.requestedCredit,
    licenseName: publicDomain
        ? strings.text('cityintro.credit.publicDomain')
        : picture.license.shortName,
    licenseLabel: publicDomain
        ? strings.text('cityintro.credit.publicDomainLink')
        : null,
    licenseUrl: picture.licenseUri,
    changes: <String>[
      strings.text('cityintro.credit.changes'),
      if (picture.numberPlatesObscured)
        strings.text('cityintro.credit.changesPlates'),
      ...switch (tint) {
        CityPictureTint.none => const <String>[],
        CityPictureTint.here => <String>[
          strings.text('cityintro.credit.changesTint'),
        ],
        CityPictureTint.onSomeCards => <String>[
          strings.text('cityintro.credit.changesTintSome'),
        ],
      },
    ].join(', '),
    sourceLabel: strings.text('cityintro.credit.source'),
    sourceUrl: picture.sourceUri,
    originalUrl: picture.originalUri,
  );
}

/// Der kurze Nachweis zu einem Stadtbild als Schild auf dem Bild (P95). Ein
/// Tipp öffnet den ganzen.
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
  Widget build(BuildContext context, WidgetRef ref) => PictureCreditBadge(
    credit: cityPictureCreditOf(
      picture,
      ref.watch(appStringsProvider),
      tint: tint,
    ),
    onOpenLink: ref.watch(linkOpenerProvider).open,
  );
}

/// Der vollständige Nachweis zu einem Stadtbild, für die Liste aller
/// Nachweise.
class CityPictureAttribution extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) => PictureAttribution(
    credit: cityPictureCreditOf(
      picture,
      ref.watch(appStringsProvider),
      tint: tint,
    ),
    onOpenLink: ref.watch(linkOpenerProvider).open,
  );
}
