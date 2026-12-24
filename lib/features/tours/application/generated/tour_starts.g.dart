// ERZEUGT von tool/generate_curated_data.dart aus
// 02_Frontend/app/tour-starts.jsx. Nicht von Hand bearbeiten.
//
// Drift prüfen: dart run tool/generate_curated_data.dart --check
// Neu erzeugen: dart run tool/generate_curated_data.dart

/// Ein bekannter Startpunkt, Namen und Ort wie in der Quelle.
typedef TourStartRecord = ({
  String id,
  String nameDe,
  String nameEn,
  double latitude,
  double longitude,
});

/// Die Startpunkte je Stadt, Schlüssel ist der deutsche Anzeigename der
/// Quelle. Verglichen wird in `tour_start_spots.dart`.
const Map<String, List<TourStartRecord>> tourStartRecordsByCityName =
    <String, List<TourStartRecord>>{
      'München': <TourStartRecord>[
        (
          id: 'muc-marienplatz',
          nameDe: 'Marienplatz',
          nameEn: 'Marienplatz',
          latitude: 48.1373,
          longitude: 11.5755,
        ),
        (
          id: 'muc-isartor',
          nameDe: 'Isartor',
          nameEn: 'Isar Gate',
          latitude: 48.1352,
          longitude: 11.5822,
        ),
        (
          id: 'muc-odeonsplatz',
          nameDe: 'Odeonsplatz',
          nameEn: 'Odeonsplatz',
          latitude: 48.1425,
          longitude: 11.5776,
        ),
        (
          id: 'muc-sendlingertor',
          nameDe: 'Sendlinger Tor',
          nameEn: 'Sendling Gate',
          latitude: 48.134,
          longitude: 11.567,
        ),
        (
          id: 'muc-koenigsplatz',
          nameDe: 'Königsplatz',
          nameEn: 'Königsplatz',
          latitude: 48.1455,
          longitude: 11.5655,
        ),
        (
          id: 'muc-gaertnerplatz',
          nameDe: 'Gärtnerplatz',
          nameEn: 'Gärtnerplatz',
          latitude: 48.1316,
          longitude: 11.5762,
        ),
        (
          id: 'muc-theresienwiese',
          nameDe: 'Theresienwiese',
          nameEn: 'Theresienwiese (Oktoberfest)',
          latitude: 48.1316,
          longitude: 11.5498,
        ),
        (
          id: 'muc-chinaturm',
          nameDe: 'Chinesischer Turm',
          nameEn: 'Chinese Tower',
          latitude: 48.1527,
          longitude: 11.5925,
        ),
        (
          id: 'muc-olympiapark',
          nameDe: 'Olympiapark',
          nameEn: 'Olympic Park',
          latitude: 48.1743,
          longitude: 11.5537,
        ),
      ],
      'Rom': <TourStartRecord>[
        (
          id: 'rom-kolosseum',
          nameDe: 'Kolosseum',
          nameEn: 'Colosseum',
          latitude: 41.8902,
          longitude: 12.4922,
        ),
        (
          id: 'rom-forum',
          nameDe: 'Forum Romanum',
          nameEn: 'Roman Forum',
          latitude: 41.8925,
          longitude: 12.4853,
        ),
        (
          id: 'rom-pantheon',
          nameDe: 'Pantheon',
          nameEn: 'Pantheon',
          latitude: 41.8986,
          longitude: 12.4769,
        ),
        (
          id: 'rom-navona',
          nameDe: 'Piazza Navona',
          nameEn: 'Piazza Navona',
          latitude: 41.8992,
          longitude: 12.4731,
        ),
        (
          id: 'rom-petersplatz',
          nameDe: 'Petersplatz',
          nameEn: 'St Peter\'s Square',
          latitude: 41.9022,
          longitude: 12.4568,
        ),
      ],
      'Regensburg': <TourStartRecord>[
        (
          id: 'reg-dom',
          nameDe: 'Dom St. Peter',
          nameEn: 'St Peter\'s Cathedral',
          latitude: 49.0195,
          longitude: 12.0985,
        ),
        (
          id: 'reg-neupfarrplatz',
          nameDe: 'Neupfarrplatz',
          nameEn: 'Neupfarrplatz',
          latitude: 49.0186,
          longitude: 12.0964,
        ),
        (
          id: 'reg-haidplatz',
          nameDe: 'Haidplatz',
          nameEn: 'Haidplatz',
          latitude: 49.02,
          longitude: 12.0935,
        ),
        (
          id: 'reg-bruecke',
          nameDe: 'Steinerne Brücke',
          nameEn: 'Stone Bridge',
          latitude: 49.0216,
          longitude: 12.0974,
        ),
        (
          id: 'reg-stadtamhof',
          nameDe: 'Stadtamhof',
          nameEn: 'Stadtamhof',
          latitude: 49.0243,
          longitude: 12.097,
        ),
      ],
      'Passau': <TourStartRecord>[
        (
          id: 'pas-domplatz',
          nameDe: 'Domplatz',
          nameEn: 'Cathedral Square',
          latitude: 48.5745,
          longitude: 13.465,
        ),
        (
          id: 'pas-rathausplatz',
          nameDe: 'Rathausplatz',
          nameEn: 'Town Hall Square',
          latitude: 48.5747,
          longitude: 13.4677,
        ),
        (
          id: 'pas-innstadt',
          nameDe: 'Innstadt',
          nameEn: 'Innstadt',
          latitude: 48.571,
          longitude: 13.466,
        ),
        (
          id: 'pas-oberhaus',
          nameDe: 'Veste Oberhaus',
          nameEn: 'Oberhaus Fortress',
          latitude: 48.5775,
          longitude: 13.47,
        ),
        (
          id: 'pas-dreifluesse',
          nameDe: 'Dreiflüsseeck',
          nameEn: 'Three Rivers Point',
          latitude: 48.5738,
          longitude: 13.4756,
        ),
      ],
      'Bologna': <TourStartRecord>[
        (
          id: 'bol-maggiore',
          nameDe: 'Piazza Maggiore',
          nameEn: 'Piazza Maggiore',
          latitude: 44.4938,
          longitude: 11.343,
        ),
        (
          id: 'bol-duetorri',
          nameDe: 'Zwei Türme',
          nameEn: 'Two Towers',
          latitude: 44.4943,
          longitude: 11.3466,
        ),
        (
          id: 'bol-stefano',
          nameDe: 'Santo Stefano',
          nameEn: 'Santo Stefano',
          latitude: 44.492,
          longitude: 11.3487,
        ),
        (
          id: 'bol-uni',
          nameDe: 'Uni-Viertel',
          nameEn: 'University Quarter',
          latitude: 44.497,
          longitude: 11.353,
        ),
      ],
      'Piran': <TourStartRecord>[
        (
          id: 'pir-tartini',
          nameDe: 'Tartinijev trg',
          nameEn: 'Tartini Square',
          latitude: 45.5283,
          longitude: 13.5683,
        ),
        (
          id: 'pir-jurij',
          nameDe: 'Kathedrale Sv. Jurij',
          nameEn: 'St George\'s Cathedral',
          latitude: 45.5297,
          longitude: 13.568,
        ),
        (
          id: 'pir-punta',
          nameDe: 'Punta (Leuchtturm)',
          nameEn: 'Punta lighthouse',
          latitude: 45.529,
          longitude: 13.564,
        ),
      ],
      'Weimar': <TourStartRecord>[
        (
          id: 'wei-frauenplan',
          nameDe: 'Goethehaus am Frauenplan',
          nameEn: 'Goethe\'s House',
          latitude: 50.9775,
          longitude: 11.329,
        ),
        (
          id: 'wei-markt',
          nameDe: 'Markt',
          nameEn: 'Market Square',
          latitude: 50.9795,
          longitude: 11.3295,
        ),
        (
          id: 'wei-theaterplatz',
          nameDe: 'Theaterplatz',
          nameEn: 'Theatre Square',
          latitude: 50.9804,
          longitude: 11.3262,
        ),
        (
          id: 'wei-ilmpark',
          nameDe: 'Park an der Ilm',
          nameEn: 'Park on the Ilm',
          latitude: 50.976,
          longitude: 11.334,
        ),
        (
          id: 'wei-bauhaus',
          nameDe: 'Bauhaus-Museum',
          nameEn: 'Bauhaus Museum',
          latitude: 50.9823,
          longitude: 11.3245,
        ),
      ],
      'Göttingen': <TourStartRecord>[
        (
          id: 'goe-markt',
          nameDe: 'Markt (Gänseliesel)',
          nameEn: 'Market Square (Goose Girl)',
          latitude: 51.5333,
          longitude: 9.9355,
        ),
        (
          id: 'goe-bahnhof',
          nameDe: 'Bahnhof',
          nameEn: 'Railway station',
          latitude: 51.5363,
          longitude: 9.9268,
        ),
      ],
      'Nürnberg': <TourStartRecord>[
        (
          id: 'nue-hauptmarkt',
          nameDe: 'Hauptmarkt',
          nameEn: 'Main Market',
          latitude: 49.454,
          longitude: 11.0775,
        ),
        (
          id: 'nue-kaiserburg',
          nameDe: 'Kaiserburg',
          nameEn: 'Imperial Castle',
          latitude: 49.4578,
          longitude: 11.0757,
        ),
      ],
    };
