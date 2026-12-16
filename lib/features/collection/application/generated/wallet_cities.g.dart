// ERZEUGT von tool/generate_curated_data.dart aus
// 02_Frontend/app/wallet-colors.jsx. Nicht von Hand bearbeiten.
//
// Drift prüfen: dart run tool/generate_curated_data.dart --check
// Neu erzeugen: dart run tool/generate_curated_data.dart

/// Ein Text in beiden Grundsprachen.
typedef WalletCityText = ({String de, String en});

/// Die Ausstattung eines Bandes im Bücherregal, wörtlich wie in der Quelle.
///
/// `key` ist der Quellschlüssel, kleingeschrieben und **mit** Umlaut
/// (`münchen`). Er ist hier absichtlich nicht auf die Vergleichsform gebracht:
/// diese Datei schreibt ab, sie normalisiert nicht. Wer einen Fakt einem Band
/// zuordnet, geht über `collection/domain/library_city_key.dart`, und dort
/// steht auch, warum die Zuordnung nicht so läuft wie in der Quelle.
typedef WalletCityRecord = ({
  String key,
  WalletCityText name,
  String initial,
  int bandNo,
  WalletCityText region,
  String color,
  String colorDk,
  String colorLt,
  String accent,
});

/// Alle Städte mit eigener Palette, Reihenfolge wie im Quellobjekt.
///
/// Für das Regal gilt [walletCityOrder], auch wenn beide heute gleich sind.
const List<WalletCityRecord> walletCityRecords = <WalletCityRecord>[
  (
    key: 'münchen',
    name: (de: 'München', en: 'Munich'),
    initial: 'M',
    bandNo: 1,
    region: (de: 'Bayern · Hauptstadt', en: 'Bavaria · Capital'),
    color: '#1E5FAD',
    colorDk: '#0D3A6B',
    colorLt: '#3B82F6',
    accent: '#3B82F6',
  ),
  (
    key: 'rom',
    name: (de: 'Rom', en: 'Rome'),
    initial: 'R',
    bandNo: 2,
    region: (de: 'Italien · Latium', en: 'Italy · Lazio'),
    color: '#B04A18',
    colorDk: '#7A2E0A',
    colorLt: '#F97316',
    accent: '#F97316',
  ),
  (
    key: 'regensburg',
    name: (de: 'Regensburg', en: 'Regensburg'),
    initial: 'R',
    bandNo: 3,
    region: (de: 'Bayern · Oberpfalz', en: 'Bavaria · Upper Palatinate'),
    color: '#B03018',
    colorDk: '#7A1E0E',
    colorLt: '#E8380D',
    accent: '#E8380D',
  ),
  (
    key: 'passau',
    name: (de: 'Passau', en: 'Passau'),
    initial: 'P',
    bandNo: 4,
    region: (de: 'Bayern · Dreiflüsseeck', en: 'Bavaria · Three Rivers'),
    color: '#1A7C6A',
    colorDk: '#0F4A40',
    colorLt: '#00C2A8',
    accent: '#00C2A8',
  ),
  (
    key: 'weimar',
    name: (de: 'Weimar', en: 'Weimar'),
    initial: 'W',
    bandNo: 5,
    region: (de: 'Thüringen · Klassik', en: 'Thuringia · Classicism'),
    color: '#9A7C10',
    colorDk: '#6A5500',
    colorLt: '#F5C518',
    accent: '#F5C518',
  ),
  (
    key: 'piran',
    name: (de: 'Piran', en: 'Piran'),
    initial: 'P',
    bandNo: 6,
    region: (de: 'Slowenien · Adria', en: 'Slovenia · Adriatic'),
    color: '#1F6FA0',
    colorDk: '#0F3F5E',
    colorLt: '#38BDF8',
    accent: '#38BDF8',
  ),
  (
    key: 'göttingen',
    name: (de: 'Göttingen', en: 'Göttingen'),
    initial: 'G',
    bandNo: 7,
    region: (
      de: 'Niedersachsen · Universitätsstadt',
      en: 'Lower Saxony · University town',
    ),
    color: '#6B3FA0',
    colorDk: '#40225F',
    colorLt: '#A855F7',
    accent: '#A855F7',
  ),
  (
    key: 'bologna',
    name: (de: 'Bologna', en: 'Bologna'),
    initial: 'B',
    bandNo: 8,
    region: (de: 'Italien · Emilia-Romagna', en: 'Italy · Emilia-Romagna'),
    color: '#A3352B',
    colorDk: '#6B1D16',
    colorLt: '#F0624F',
    accent: '#F0624F',
  ),
  (
    key: 'salzburg',
    name: (de: 'Salzburg', en: 'Salzburg'),
    initial: 'S',
    bandNo: 9,
    region: (de: 'Österreich · Salzach', en: 'Austria · Salzach'),
    color: '#2E7D4F',
    colorDk: '#1A4D30',
    colorLt: '#34D399',
    accent: '#34D399',
  ),
  (
    key: 'heidelberg',
    name: (de: 'Heidelberg', en: 'Heidelberg'),
    initial: 'H',
    bandNo: 10,
    region: (
      de: 'Baden-Württemberg · Neckar',
      en: 'Baden-Württemberg · Neckar',
    ),
    color: '#8C3A4E',
    colorDk: '#5A2232',
    colorLt: '#E06C8A',
    accent: '#E06C8A',
  ),
  (
    key: 'nürnberg',
    name: (de: 'Nürnberg', en: 'Nuremberg'),
    initial: 'N',
    bandNo: 11,
    region: (de: 'Bayern · Franken', en: 'Bavaria · Franconia'),
    color: '#7A5230',
    colorDk: '#4A3018',
    colorLt: '#D9A066',
    accent: '#D9A066',
  ),
  (
    key: 'wien',
    name: (de: 'Wien', en: 'Vienna'),
    initial: 'W',
    bandNo: 12,
    region: (de: 'Österreich · Hauptstadt', en: 'Austria · Capital'),
    color: '#9E1B32',
    colorDk: '#600F1E',
    colorLt: '#F43F5E',
    accent: '#F43F5E',
  ),
];

/// Die Ausstattung einer Stadt ohne eigenen Eintrag,
/// `window.WalletCityDefault`.
///
/// `bandNo` ist dort `0` und heißt „keine Nummer“. Der Name `?` ist ein
/// Platzhalter und gehört nie auf den Bildschirm, siehe `LibraryVolume.nameIn`.
const WalletCityRecord walletCityDefault = (
  key: '',
  name: (de: '?', en: '?'),
  initial: '?',
  bandNo: 0,
  region: (de: '', en: ''),
  color: '#5C4A30',
  colorDk: '#3D3020',
  colorLt: '#A08860',
  accent: '#A08860',
);

/// Die Reihenfolge der Bände im Regal, `window.WalletCityOrder`.
///
/// Städte, die hier fehlen, hängt die Quelle hinten an
/// (`walletCitiesWithFacts`). Die Nummer auf dem Buchrücken steht trotzdem als
/// `bandNo` an der Stadt und wird nicht aus dieser Liste gezählt.
const List<String> walletCityOrder = <String>[
  'münchen',
  'rom',
  'regensburg',
  'passau',
  'weimar',
  'piran',
  'göttingen',
  'bologna',
  'salzburg',
  'heidelberg',
  'nürnberg',
  'wien',
];
