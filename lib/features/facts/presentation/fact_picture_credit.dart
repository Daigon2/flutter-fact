import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';

/// Der Nachweis zum Bild im Kopf der Akte (F1, E-410), oder `null`, wenn der
/// Server nichts dazu sagt.
PictureCredit? factPictureCreditOf(FactMedia media, AppStrings strings) {
  final String? author = switch (media.attribution?.trim()) {
    // Die Pipeline schreibt das, wenn sie keinen Urheber findet.
    null || '' || 'Wikimedia Commons' || 'Wikimedia' => null,
    final String name => name,
  };
  final String? license = switch (media.license?.trim()) {
    null || '' || 'unknown' => null,
    final String name => name,
  };
  final Uri? source = webAddressOf(media.sourceUrl);
  if (author == null && license == null && source == null) {
    return null;
  }
  return PictureCredit(
    author: author,
    licenseName: license == null ? null : licenseNameIn(license, strings),
    licenseUrl: license == null ? null : licenseAddressOf(license),
    // `BoxFit.cover` und die Vorschau.
    changes: strings.text('cityintro.credit.changes'),
    sourceLabel: source == null ? null : sourceLabelOf(source, strings),
    sourceUrl: source,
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
  return PictureCredit(
    title: picture.title,
    author: picture.author,
    licenseName: switch (picture.license) {
      final String license => licenseNameIn(license, strings),
      null => null,
    },
    licenseUrl: switch ((picture.licenseUrl, picture.license)) {
      (final Uri address, _) => address,
      (null, final String license) => licenseAddressOf(license),
      _ => null,
    },
    changes: changes.isEmpty ? null : changes,
    sourceLabel: switch (picture.sourceUrl) {
      final Uri source => sourceLabelOf(source, strings),
      null => null,
    },
    sourceUrl: picture.sourceUrl,
  );
}

/// Der Kurzname einer Lizenz, „gemeinfrei“ in der Sprache der App.
String licenseNameIn(String license, AppStrings strings) =>
    license.toLowerCase().startsWith('public domain')
    ? strings.text('cityintro.credit.publicDomain')
    : license;

/// Der Lizenztext zu einem Kurznamen von Creative Commons, sonst `null`.
///
/// `hint_media` nennt nur den Namen. Ohne Fassungsnummer lässt sich die
/// Adresse nicht sagen, und geraten wird sie nicht.
Uri? licenseAddressOf(String license) {
  if (license == 'CC0' || license == 'CC0 1.0') {
    return Uri.parse('https://creativecommons.org/publicdomain/zero/1.0/');
  }
  final RegExpMatch? match = _creativeCommons.firstMatch(license);
  if (match == null) {
    return null;
  }
  final String kind = match.group(1)!.toLowerCase();
  final String version = match.group(2)!;
  final String country = switch (match.group(3)) {
    final String code => '${code.toLowerCase()}/',
    null => '',
  };
  return Uri.parse(
    'https://creativecommons.org/licenses/$kind/$version/$country',
  );
}

final RegExp _creativeCommons = RegExp(
  r'^CC (BY(?:-NC)?(?:-SA|-ND)?) (\d\.\d)(?: ([a-zA-Z]{2}))?$',
);

/// „Quelle: …“ mit dem Namen der Seite statt ihrer Adresse.
String sourceLabelOf(Uri source, AppStrings strings) => strings.text(
  'pictureCredit.source',
  params: <String, String>{
    'name': switch (source.host) {
      'commons.wikimedia.org' => 'Wikimedia Commons',
      final String host when host.endsWith('wikipedia.org') => 'Wikipedia',
      final String host when host.startsWith('www.') => host.substring(4),
      final String host => host,
    },
  },
);

/// [address] als Webadresse, `null` für alles, was keine ist.
Uri? webAddressOf(String? address) {
  final Uri? uri = Uri.tryParse(address?.trim() ?? '');
  return uri != null &&
          uri.host.isNotEmpty &&
          (uri.isScheme('https') || uri.isScheme('http'))
      ? uri
      : null;
}
