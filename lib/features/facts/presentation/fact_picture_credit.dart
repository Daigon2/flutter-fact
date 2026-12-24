import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/core/widgets/picture_credit_labels.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';

/// Der Nachweis zum Bild im Kopf der Akte (F1, E-410), oder `null`, wenn der
/// Server nichts dazu sagt.
PictureCredit? factPictureCreditOf(FactMedia media, AppStrings strings) {
  final Uri? source = webAddressOf(media.sourceUrl);
  if (media.author == null && media.licenseName == null && source == null) {
    return null;
  }
  return pictureCreditOf(
    strings,
    title: media.title,
    author: media.author,
    license: media.licenseName,
    licenseUrl: webAddressOf(media.licenseUrl),
    sourceUrl: source,
    changes: <String>[
      ?media
          .textFor(
            strings.language.code,
            fallbackLanguageCode: AppLanguage.fallback.code,
          )
          .changes,
      // `BoxFit.cover` und die Vorschau.
      strings.text('cityintro.credit.changes'),
    ].join(', '),
  );
}

/// Der Nachweis zu einem Damals- oder Heute-Bild (F2). [cropped], wenn die App
/// es auf einen fremden Rahmen beschneidet.
PictureCredit placePictureCreditOf(
  PlacePicture picture,
  AppStrings strings, {
  bool cropped = false,
}) {
  final String changes = <String>[
    ?picture.textIn(strings.language.code).changes,
    if (cropped) strings.text('cityintro.credit.changes'),
  ].join(', ');
  return pictureCreditOf(
    strings,
    title: picture.title,
    author: picture.author,
    license: picture.license,
    licenseUrl: picture.licenseUrl,
    sourceUrl: picture.sourceUrl,
    changes: changes.isEmpty ? null : changes,
  );
}
