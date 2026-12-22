/// Die Geschichten auf den Store-Bildern (P87).
///
/// **Nur Belegtes.** Jede Angabe hier steht in zwei öffentlichen Quellen, die
/// `docs/rebuild/p87-screenshots.md` mit Adresse und Abrufdatum nennt. Wer
/// einen Satz ändert, prüft ihn dort nach. Keine Verbrechen, keine lebenden
/// Personen, keine Zitate außer der Inschrift am Siegestor.
///
/// Das sind Beispiele für die Bilder und keine Redaktionsinhalte: nichts davon
/// wandert in die Datenbank.
library;

import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';

/// Kennung der einen Stadt, die zum Start freigeschaltet ist.
const CityId storeCityId = CityId('store-muenchen');

const FactCity _city = FactCity(
  'München',
  id: storeCityId,
  serverSlug: 'muenchen',
);

/// Die Geschichte, die das Bild „Akte“ zeigt.
const FactId storyFactId = FactId(1);

/// Die Geschichte mit dem Rätsel auf dem Bild „Rätsel“.
const FactId puzzleFactId = FactId(4);

/// Die Kennung dieses Rätsels.
const String storePuzzleId = 'store-puzzle-4';

/// Was die Spielfigur auf den Bildern schon gesammelt hat.
const List<int> storeCollectedIds = <int>[2, 4, 5, 7, 8, 9];

/// Eine Geschichte in beiden Sprachen.
Fact _story({
  required int id,
  required String category,
  required double latitude,
  required double longitude,
  required FactText de,
  required FactText en,
}) => Fact(
  id: FactId(id),
  number: '$id',
  categoryId: category,
  city: _city,
  coordinates: FactCoordinates(latitude: latitude, longitude: longitude),
  content: de,
  translations: <String, FactText>{'en': en},
  isApproved: true,
  // Die Jagd zählt nur Orte mit Rätsel. Die Frage selbst holt die App erst
  // beim Öffnen, siehe [storePuzzles].
  puzzles: <FactPuzzle>[
    FactPuzzle(
      id: 'store-puzzle-$id',
      versionId: 'store-puzzle-$id-v1',
      question: de.title!,
      difficulty: PuzzleDifficulty.leicht,
    ),
  ],
);

/// Alle Geschichten der Bilder.
final List<Fact> storeStories = List<Fact>.unmodifiable(<Fact>[
  _story(
    id: 1,
    category: 'hist',
    latitude: 48.14833,
    longitude: 11.57,
    de: const FactText(
      title: 'Die Narbe der Alten Pinakothek',
      place: 'Alte Pinakothek, Maxvorstadt',
      hook: 'Warum fehlt hier der Schmuck?',
      body:
          'Geh ein paar Schritte zurück und schau dir die lange Fassade an. In '
          'der Mitte fehlt der Schmuck, dort sitzen schlichte Ziegel ohne '
          'Putz. Im Zweiten Weltkrieg haben Bomben das Museum schwer '
          'getroffen. [1] Der Architekt Hans Döllgast hat die Lücke bis 1957 '
          'geschlossen und sie trotzdem sichtbar gelassen. [2]',
      bodyBackground:
          'Die Gemälde waren da längst in Sicherheit, man hatte sie vorher '
          'ausgelagert. [1]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: 'The Scar on the Alte Pinakothek',
      place: 'Alte Pinakothek, Maxvorstadt',
      hook: 'Why is the ornament missing here?',
      body:
          'Take a few steps back and look at the long façade. In the middle '
          'the ornament is missing, and there is only plain, bare brick. '
          'Bombs hit the museum hard in the Second World War. [1] The '
          'architect Hans Döllgast had closed the gap by 1957, and he left it '
          'visible all the same. [2]',
      bodyBackground:
          'The paintings were safe by then. They had been moved out '
          'beforehand. [1]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
  _story(
    id: 2,
    category: 'nat',
    latitude: 48.1525,
    longitude: 11.5921,
    de: const FactText(
      title: 'Ein Turm mit Vorbild in London',
      place: 'Chinesischer Turm, Englischer Garten',
      hook: 'Das Original steht in London',
      body:
          'Der Chinesische Turm hat sein Vorbild in London: die Pagode in Kew '
          'Gardens, doppelt so hoch wie er. [1] Er ist aus Holz und mehrmals '
          'abgebrannt. So wie jetzt steht er seit 1952. [2]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: 'A Tower Modelled on London',
      place: 'Chinese Tower, English Garden',
      hook: 'The original stands in London',
      body:
          'The Chinese Tower was modelled on the pagoda in London’s Kew '
          'Gardens, which is twice as tall. [1] It is made of wood and has '
          'burned down several times. The tower you see today dates from '
          '1952. [2]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
  _story(
    id: 3,
    category: 'kult',
    latitude: 48.13755,
    longitude: 11.57575,
    de: const FactText(
      title: 'Ein Ritterturnier am Rathaus',
      place: 'Neues Rathaus, Marienplatz',
      hook: 'Wer gewinnt da oben jeden Tag?',
      body:
          'Oben im Glockenspiel reiten zwei Ritter gegeneinander, und jeden '
          'Tag gewinnt der Bayer. Die Szene erinnert an eine Hochzeit von '
          '1568, damals gab es auf dem Marienplatz wirklich ein Turnier. [1] '
          'Dazu läuten 43 Glocken. [2]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: 'A Joust at the Town Hall',
      place: 'New Town Hall, Marienplatz',
      hook: 'Who wins up there every day?',
      body:
          'Up in the Glockenspiel two knights ride at each other, and the '
          'Bavarian wins every day. The scene recalls a wedding in 1568, when '
          'there really was a joust on Marienplatz. [1] The music comes from '
          '43 bells. [2]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
  _story(
    id: 4,
    category: 'kirche',
    latitude: 48.13861,
    longitude: 11.57389,
    de: const FactText(
      title: 'Die ungleichen Türme',
      place: 'Frauenkirche, Altstadt',
      hook: 'Schau dir die Türme genau an',
      body:
          'Gleich hoch sind die beiden Türme der Frauenkirche nicht. Der '
          'Nordturm misst 98,57 Meter, der Südturm 98,45. [1] Die runden '
          'Hauben bekamen sie erst um 1525. [2]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: 'The Uneven Towers',
      place: 'Frauenkirche, Old Town',
      hook: 'Take a close look at the towers',
      body:
          'The two towers of the Frauenkirche are not the same height. The '
          'north tower measures 98.57 metres, the south tower 98.45. [1] They '
          'only got their round caps around 1525. [2]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
  _story(
    id: 5,
    category: 'hist',
    latitude: 48.15222,
    longitude: 11.58194,
    de: const FactText(
      title: 'Ein Siegestor, das zum Frieden mahnt',
      place: 'Siegestor, Ludwigstraße',
      hook: 'Lies die Inschrift auf der Südseite',
      body:
          'Gebaut wurde das Tor für einen Sieg, im Zweiten Weltkrieg wurde es '
          'schwer beschädigt. Seit dem Wiederaufbau steht auf der Südseite: '
          'Dem Sieg geweiht, vom Krieg zerstört, zum Frieden mahnend. [1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: 'A Victory Gate That Calls for Peace',
      place: 'Siegestor, Ludwigstrasse',
      hook: 'Read the words on the south side',
      body:
          'The gate was built for a victory and badly damaged in the Second '
          'World War. Since it was rebuilt, the south side has said: '
          'dedicated to victory, destroyed by war, a reminder of peace. '
          '[1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
  _story(
    id: 6,
    category: 'geo',
    latitude: 48.13528,
    longitude: 11.57611,
    de: const FactText(
      title: 'Ein Markt zieht um',
      place: 'Viktualienmarkt, Altstadt',
      hook: 'Früher stand der Markt woanders',
      body:
          'Der Markt lag früher auf dem heutigen Marienplatz, bis es dort zu '
          'eng wurde. Am 2. Mai 1807 ließ König Max I. Joseph einen Teil '
          'davon hierher verlegen. [1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: 'A Market on the Move',
      place: 'Viktualienmarkt, Old Town',
      hook: 'The market used to be elsewhere',
      body:
          'The market used to be on what is now Marienplatz, until it got too '
          'crowded there. On 2 May 1807 King Max I Joseph had part of it '
          'moved here. [1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
  _story(
    id: 7,
    category: 'arch',
    latitude: 48.14139,
    longitude: 11.59694,
    de: const FactText(
      title: 'Der Engel ist eine Göttin',
      place: 'Friedensengel, Bogenhausen',
      hook: 'Das ist gar kein Engel',
      body:
          'Der Friedensengel ist eigentlich die griechische Siegesgöttin '
          'Nike, nachgebildet nach einer antiken Statue. Eingeweiht wurde er '
          '1899. Mit Säule ist das Denkmal 38 Meter hoch. [1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: 'The Angel Is a Goddess',
      place: 'Angel of Peace, Bogenhausen',
      hook: 'This is not an angel at all',
      body:
          'The Angel of Peace is really Nike, the Greek goddess of victory, '
          'modelled on an ancient statue. It was unveiled in 1899. Column '
          'included, the monument is 38 metres high. [1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
  _story(
    id: 8,
    category: 'arch',
    latitude: 48.1321,
    longitude: 11.58833,
    de: const FactText(
      title: 'Ein Bad als Geschenk',
      place: 'Müller’sches Volksbad, Au',
      hook: 'Ein Ingenieur schenkt der Stadt ein Bad',
      body:
          'Der Ingenieur Karl Müller hat der Stadt dieses Bad ermöglicht, mit '
          'einer Bedingung: Es sollte für Leute ohne Geld sein. 1901 machte '
          'es auf. [1][2]',
      source: 'Stadtwerke München · Wikipedia',
    ),
    en: const FactText(
      title: 'A Swimming Pool as a Gift',
      place: 'Müller’sches Volksbad, Au',
      hook: 'An engineer gives the city a pool',
      body:
          'The engineer Karl Müller made this pool possible, on one '
          'condition: it had to be for people without money. It opened in '
          '1901. [1][2]',
      source: 'Stadtwerke München · Wikipedia',
    ),
  ),
  _story(
    id: 9,
    category: 'kult',
    latitude: 48.13645,
    longitude: 11.57593,
    de: const FactText(
      title: '306 Stufen auf den Alten Peter',
      place: 'St. Peter, Altstadt',
      hook: 'Hast du Lust auf 306 Stufen?',
      body:
          'St. Peter ist die älteste Pfarrkirche der Stadt. Wer auf den Turm '
          'will, geht rund 300 Stufen zu Fuß, genau sind es 306. Bei gutem '
          'Wetter siehst du von oben die Alpen. [1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
    en: const FactText(
      title: '306 Steps up Old Peter',
      place: 'St. Peter’s, Old Town',
      hook: 'Do you fancy 306 steps?',
      body:
          'St. Peter’s is the oldest parish church in the city. To get up the '
          'tower you walk about 300 steps, 306 to be exact. On a clear day '
          'you can see the Alps from the top. [1][2]',
      source: 'muenchen.de · Wikipedia',
    ),
  ),
]);

/// Das Rätsel zu [puzzleFactId], je Sprache. Lösung: der Nordturm.
Puzzle storePuzzle(String languageCode) {
  final bool german = languageCode == 'de';
  return Puzzle(
    id: storePuzzleId,
    versionId: '$storePuzzleId-v1',
    languageCode: languageCode,
    type: 'perspektive',
    difficulty: PuzzleDifficulty.leicht,
    question: german
        ? 'Welcher Turm der Frauenkirche ist höher?'
        : 'Which tower of the Frauenkirche is taller?',
    choices: <PuzzleChoice>[
      PuzzleChoice(id: 'a', label: german ? 'Der Südturm' : 'The south tower'),
      PuzzleChoice(id: 'b', label: german ? 'Der Nordturm' : 'The north tower'),
      PuzzleChoice(
        id: 'c',
        label: german ? 'Beide sind gleich hoch' : 'They are the same height',
      ),
    ],
  );
}

/// Die Frage der Geschichte des Tages, je Sprache. Lösung: stimmt.
DailyQuestion storeDailyQuestion(String languageCode) {
  final bool german = languageCode == 'de';
  return DailyQuestion(
    storyId: 'store-daily',
    versionId: 'store-daily-v1',
    format: DailyFormat.trueFalse,
    cityId: storeCityId.value,
    teaser: german
        ? 'Ein Turm mit Verwandtschaft in London'
        : 'A tower with a relative in London',
    question: german
        ? 'Der Chinesische Turm in München hat ein Vorbild in London. Stimmt '
              'das?'
        : 'Munich’s Chinese Tower was modelled on a tower in London. Is that '
              'true?',
    choices: <DailyChoice>[
      DailyChoice(id: 'yes', label: german ? 'Stimmt' : 'True'),
      DailyChoice(id: 'no', label: german ? 'Stimmt nicht' : 'False'),
    ],
  );
}

/// Die Auflösung dazu, je Sprache.
DailyReveal storeDailyReveal(String languageCode) {
  final bool german = languageCode == 'de';
  final Fact fact = storeStories[1];
  final FactText text = fact.contentFor(languageCode);
  return DailyReveal(
    title: text.title!,
    body: german
        ? 'Der Chinesische Turm hat sein Vorbild in London: die Pagode in Kew '
              'Gardens, doppelt so hoch wie er. Er ist aus Holz und mehrmals '
              'abgebrannt. So wie jetzt steht er seit 1952.'
        : 'The Chinese Tower was modelled on the pagoda in London’s Kew '
              'Gardens, which is twice as tall. It is made of wood and has '
              'burned down several times. The tower you see today dates from '
              '1952.',
    source: 'muenchen.de, Wikipedia',
    correctChoiceId: 'yes',
    cityId: storeCityId.value,
    factId: fact.id.value,
  );
}
