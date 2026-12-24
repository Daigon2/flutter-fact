/// Die Stadtbilder, die mit der App kommen, und ihre Nachweise (P95).
///
/// Von Hand gepflegt und nicht erzeugt: drei der 16 Bilder sind andere als in
/// der PWA, und die kennt zu keinem Bild Titel, Fundstelle oder Lizenzadresse.
/// Der Generator schreibt an jede Karte nur die Kennung des Bildes
/// (`CityIntroCard.pictureId`). `city_pictures_test.dart` ist rot, sobald eine
/// Karte hier oder in `assets/city/` nichts findet.
///
/// Ein Bild tauschen: Datei ersetzen (1080 Pixel breit) und den Eintrag hier
/// ganz neu schreiben, nie nur eins von beiden.
library;

import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';

const List<CityPicture> _pictures = <CityPicture>[
  CityPicture(
    id: 'muenchen_1',
    title: 'Munich - View from Alter Peter',
    author: 'Andrew Parlette',
    license: CityPictureLicense.ccBy20,
    source:
        'https://commons.wikimedia.org/wiki/File:Munich_-_View_from_Alter_Peter.jpg',
    original: 'https://www.flickr.com/photos/aparlette/54013229929/',
  ),
  CityPicture(
    id: 'muenchen_2',
    title: 'Isar Museumsinsel Ludwigsbruecke Muellersches Volksbad-1',
    author: 'Rufus46',
    license: CityPictureLicense.ccBySa30,
    source:
        'https://commons.wikimedia.org/wiki/File:Isar_Museumsinsel_Ludwigsbruecke_Muellersches_Volksbad-1.jpg',
  ),
  CityPicture(
    id: 'muenchen_3',
    title: 'München Odeonsplatz Ludwigstraße September 2020 1',
    // Mit Punkt: der Name gehört so geschrieben.
    author: 'Kajebi II.',
    license: CityPictureLicense.ccBySa40,
    source:
        'https://commons.wikimedia.org/wiki/File:M%C3%BCnchen_Odeonsplatz_Ludwigstra%C3%9Fe_September_2020_1.jpg',
    numberPlatesObscured: true,
  ),
  CityPicture(
    id: 'muenchen_4',
    title: 'Olympiapark München im Frühjahr mit Olympiaturm',
    author: 'Ursula Jaeger',
    license: CityPictureLicense.ccBySa40,
    source:
        'https://commons.wikimedia.org/wiki/File:Olympiapark_M%C3%BCnchen_im_Fr%C3%BChjahr_mit_Olympiaturm.jpg',
  ),
  CityPicture(
    id: 'muenchen_5',
    title: 'Stream in Englischer Garten, Munich - DSC07187',
    author: 'Daderot',
    license: CityPictureLicense.publicDomain,
    source:
        'https://commons.wikimedia.org/wiki/File:Stream_in_Englischer_Garten,_Munich_-_DSC07187.JPG',
  ),
  CityPicture(
    id: 'rom_1',
    title: 'A Panoramic View from Castel Sant’Angelo',
    author: 'JiansheRdN',
    license: CityPictureLicense.cc0,
    source:
        'https://commons.wikimedia.org/wiki/File:A_Panoramic_View_from_Castel_Sant%27Angelo.jpg',
  ),
  CityPicture(
    id: 'regensburg_1',
    showsWholeCity: false,
    title: 'Regensburg danube night jan25',
    author: 'Noahidsmith',
    license: CityPictureLicense.ccBySa40,
    source:
        'https://commons.wikimedia.org/wiki/File:Regensburg_danube_night_jan25.jpg',
  ),
  CityPicture(
    id: 'weimar_1',
    showsWholeCity: false,
    title: 'Stadtschloss weimar bastille ilmpark 2025',
    author: 'Thuringius',
    license: CityPictureLicense.cc0,
    source:
        'https://commons.wikimedia.org/wiki/File:Stadtschloss_weimar_bastille_ilmpark_2025.jpg',
  ),
  CityPicture(
    id: 'goettingen_1',
    showsWholeCity: false,
    title: 'Goettingen Marktplatz Oct06 Antilived',
    author: 'Daniel Schwen',
    editor: 'Antilived',
    license: CityPictureLicense.ccBy25,
    source:
        'https://commons.wikimedia.org/wiki/File:Goettingen_Marktplatz_Oct06_Antilived.jpg',
  ),
  CityPicture(
    id: 'nuernberg_1',
    title: 'Nürnberger Burg im Herbst 2013',
    author: 'DALIBRI',
    license: CityPictureLicense.ccBySa30,
    source:
        'https://commons.wikimedia.org/wiki/File:N%C3%BCrnberger_Burg_im_Herbst_2013.jpg',
  ),
  CityPicture(
    id: 'passau_1',
    title: 'Dreiflüsseeck-Passau-Aerial (P1140080E)',
    author: 'Hgmichna',
    license: CityPictureLicense.cc0,
    source:
        'https://commons.wikimedia.org/wiki/File:Dreifl%C3%BCsseeck-Passau-Aerial_(P1140080E).jpg',
  ),
  CityPicture(
    id: 'wien_1',
    title: 'Wien, Stephansdom, Blick vom Südturm -- 2018 -- 3271-3',
    author: 'Dietmar Rabich',
    requestedCredit:
        'Dietmar Rabich / Wikimedia Commons / „Wien, Stephansdom, Blick vom '
        'Südturm -- 2018 -- 3271-3“ / CC BY-SA 4.0',
    license: CityPictureLicense.ccBySa40,
    source:
        'https://commons.wikimedia.org/wiki/File:Wien,_Stephansdom,_Blick_vom_S%C3%BCdturm_--_2018_--_3271-3.jpg',
  ),
  CityPicture(
    id: 'salzburg_1',
    title: 'Salzburg (48489551981)',
    author: 'Jorge Franganillo',
    license: CityPictureLicense.ccBy20,
    source:
        'https://commons.wikimedia.org/wiki/File:Salzburg_(48489551981).jpg',
  ),
  CityPicture(
    id: 'heidelberg_1',
    title: 'Königstuhl, Heidelberg, U-17',
    author: 'Jörg Braukmann',
    license: CityPictureLicense.ccBySa40,
    source:
        'https://commons.wikimedia.org/wiki/File:K%C3%B6nigstuhl,_Heidelberg,_U-17.jpg',
  ),
  CityPicture(
    id: 'bologna_1',
    title: 'Torri di Bologna, Bologna',
    author: 'Fabio Ciminelli',
    license: CityPictureLicense.ccBySa40,
    source:
        'https://commons.wikimedia.org/wiki/File:Torri_di_Bologna,_Bologna.jpg',
  ),
  CityPicture(
    id: 'piran_1',
    title: 'Piran, Slovenia, Viewpoint',
    author: 'Etienne O. Dallaire',
    license: CityPictureLicense.ccBy40,
    source:
        'https://commons.wikimedia.org/wiki/File:Piran,_Slovenia,_Viewpoint.jpg',
  ),
];

/// Jedes Stadtbild unter seiner Kennung.
final Map<String, CityPicture> cityPicturesById =
    Map<String, CityPicture>.unmodifiable(<String, CityPicture>{
      for (final CityPicture picture in _pictures) picture.id: picture,
    });

/// Das eigene Bild der [card], oder `null`.
CityPicture? cityPictureOf(CityIntroCard card) =>
    cityPicturesById[card.pictureId];

/// Ob das Intro der Stadt [picture] auf Karten ohne eigenes Bild eingefärbt
/// zeigt.
bool isTintedInIntro(CityPicture picture) {
  final CityIntro? intro = cityIntrosBySlug[picture.citySlug];
  return intro != null &&
      picture.license.allowsTint &&
      intro.welcome.pictureId == picture.id &&
      intro.cards.any((CityIntroCard card) => card.pictureId == null);
}
