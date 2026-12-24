// Architektur-Grenzen maschinell prüfen.
//
// Deckt die zwölf Prüfungen aus docs/engineering/quality-gates.md, Abschnitt
// "Custom boundary checks", und die harten Regeln aus
// docs/architecture/dependency-rules.md ab.
//
// Aufruf: dart run tool/check_architecture.dart
// Exit-Code 1 bei jedem Verstoß, damit CI und die lokalen Gates scheitern.
// Funde der Stufe Severity.hinweis werden gemeldet, brechen den Lauf aber
// nicht ab.
//
// Warum ein eigenes Skript und nicht riverpod_lint über custom_lint?
// riverpod_lint ist mit dem aktuellen Abhängigkeitsstand nicht auflösbar. Die
// nachgeprüfte Kette:
//
//   riverpod_lint 3.1.8         verlangt analyzer ^13.0.0
//   flutter_test (aus dem SDK)  pinnt test_api 0.7.11 und matcher 0.12.19 und
//                               zwingt test damit in einen Bereich mit
//                               analyzer >=8.0.0 <13.0.0
//   supabase_flutter            versperrt den Ausweg über ältere
//                               test-Versionen (supabase 2.16.1 ->
//                               realtime_client 2.13.0 ->
//                               web_socket_channel ^3.0.3)
//   riverpod_lint >=3.1.4-dev.1 verlangt analyzer_plugin ^0.14.0,
//   custom_lint >=0.7.4         verlangt analyzer_plugin ^0.13.0 (Konflikt)
//
// riverpod_annotation ist im Projekt gar nicht vorhanden und an dem Konflikt
// unbeteiligt.
//
// Dieses Skript ersetzt riverpod_lint nicht. Es deckt einen anderen Teil ab:
// Feature- und Schichtgrenzen, die der Analyzer nicht kennt. Drei Regeln aus
// dependency-rules.md (7, 12, 13), die riverpod_lint teilweise erwischt hätte,
// sind hier textuell nachgebaut und deshalb gröber als eine echte
// Syntaxanalyse.
//
// Bewusst offene Lücken
// ---------------------
// Vier Fälle meldet das Skript absichtlich nicht. Sie stehen hier, damit
// niemand sie für ein Versehen hält und still "nachbessert":
//
//  1. Benannte Konstruktoren umgehen Regel 7 (`FactRepository.remote()`).
//     Hinter dem Namen steht ein Punkt statt einer Klammer, deshalb greift
//     `_instantiationPattern` nicht. Ein breiteres Muster würde jeden
//     statischen Factory-Helfer und jeden Zugriff auf eine Konstante desselben
//     Typs treffen und damit korrekten Code melden.
//  2. Direktiven werden nur am Zeilenanfang erkannt (`_directivePattern`).
//     `dart format` erzeugt nie etwas anderes, und das Format-Gate läuft in
//     derselben Pipeline. Eine zweite Direktive in derselben Zeile bleibt
//     deshalb unsichtbar.
//  3. `.go(variable)` wird nicht gemeldet, nur `.go('/literal')`. Genau so
//     sieht ADR-004-konformer Code aus, weil die typisierte Route den Pfad
//     liefert. Ein Verbot würde also überwiegend korrekten Code melden.
//  4. Regel 10 (Cross-Feature nur über einen öffentlichen Vertrag) bleibt
//     Review-Sache. Ein Import von `features/x/domain/` kann der öffentliche
//     Vertrag selbst sein oder dessen Umgehung, und beides sieht im Quelltext
//     gleich aus. Textuell ist das nicht unterscheidbar, deshalb prüft das
//     Skript nur fremdes `presentation/` und `data/` (Regel 8 und 9).
//
// Verschachtelte Schichten
// ------------------------
// Zwei Asymmetrien des Architektur-Checks sind geschlossen (REBUILD_STATUS.md,
// „Zwei der drei Asymmetrien im Architektur-Check geschlossen“):
//
//  * Die Cross-Feature-Prüfung (`_crossFeaturePattern`) erlaubt unter dem
//    Feature dieselbe Tiefe wie [_hasSegment] für die eigenen Schichten, also
//    auch ein fremdes `features/x/unterstruktur/data/` (Regeln 8 und 9). Das
//    Muster ist nicht-gierig, damit `features/x/presentation/widgets/foo.dart`
//    die Schicht `presentation` liefert und nicht `widgets`.
//  * Regel 17 (`presentation` zeigt nicht auf `data`, auch nicht auf das
//    eigene) prüft zwei Wege, als Oder: `_pointsIntoOwnFeatureLayer` deckt die
//    ganze Feature-Unterstruktur unter `lib/features/` ab, die Ableitung über
//    [_modulwurzel] das Modul einer Datei außerhalb davon, etwa
//    `lib/map/presentation/` auf `lib/map/data/`. Fremdes `data/` bleibt bei
//    Regel 9, weil [_modulwurzel] aus dem Pfad der geprüften Datei selbst
//    kommt und ein fremder Import nie mit diesem Präfix beginnt.
//
// **Eine Kante bleibt an Regel 17 offen.** Ein **verschachteltes** Modul
// ausserhalb von `lib/features/`, das auf das `data/` seines Elternmoduls zeigt
// (`lib/map/karte/presentation/a.dart` auf `package:fact_app/map/data/b.dart`),
// wird nicht gemeldet: innerhalb von `lib/features/` deckt der erste Zweig
// diese Tiefe ab, ausserhalb deckt der zweite nur die flache Form.
// An einem Probebaum nachgemessen. Heute nicht
// auslösbar, weil es ausserhalb von `lib/features/` kein `data/` gibt, und
// bewusst ohne Test, weil ein Test für einen unmöglichen Fall grün bleibt,
// egal was das Skript tut. Wer dem Karten-Host ein `data/` gibt, prüft diese
// Kante mit.
//
// Zweite bekannte Kante, laut und nicht still: [_hasSegment] nimmt **jedes**
// Pfadsegment namens `data` als Schicht. Ein Import nach
// `features/z/domain/value_objects/data/h.dart` meldet deshalb einen
// Regel-17-Verstoss, obwohl er in die Domäne geht. Ein solcher Ordner
// existiert nicht; entstünde er, wäre der Fehlalarm sofort sichtbar.
//
// Offen bleibt die dritte Asymmetrie (D-21): `application`
// hat weiter nur eine Verbotsliste, keine Erlaubnisliste wie Domain und Kern.
// Das setzt eine Aussage voraus, was "narrowly scoped Core" in
// dependency-rules.md konkret bedeutet, und die fehlt dort. Eine
// Architekturentscheidung, keine Erkennungslücke.

import 'dart:io';

/// Der Paketname aus pubspec.yaml. Gebraucht, um relative Importe auf ihre
/// `package:`-Form abzubilden.
const _packageName = 'fact_app';

/// Wie hart ein Fund gewertet wird.
enum Severity {
  /// Regelbruch. Der Lauf endet mit Exit-Code 1.
  verstoss,

  /// Wird gemeldet, bricht den Lauf aber nicht ab.
  hinweis,
}

/// Ein verbotener Import, ausgedrückt als Regex auf dem Import-Pfad.
class Ban {
  const Ban(this.pattern, this.rule, {this.severity = Severity.verstoss});

  final String pattern;
  final String rule;
  final Severity severity;
}

/// Eine Schicht plus die für sie verbotenen Importe.
class LayerRule {
  const LayerRule({
    required this.name,
    required this.pathMatch,
    required this.bans,
  });

  final String name;
  final RegExp pathMatch;
  final List<Ban> bans;
}

/// Reine Dart-Pakete, die die Domäne benutzen darf.
///
/// Die Tabelle in docs/architecture/dependency-rules.md sagt für Domain
/// wörtlich "Dart SDK and approved pure-Dart primitives only". Eine
/// Verbotsliste kann diesen Satz nicht abbilden: jedes Paket, an das niemand
/// gedacht hat, wäre eine offene Tür. Deshalb entscheidet über `package:`-
/// Importe in der Domäne eine Erlaubnisliste, siehe [_isAllowedDomainImport].
///
/// Aufnahmebedingung für einen Eintrag, alle drei müssen erfüllt sein:
///
///  1. Das Paket steht als direkte Abhängigkeit in pubspec.yaml. Ein
///     transitives Paket ist kein Vertrag, es kann jederzeit verschwinden.
///  2. Es ist rein Dart: kein Flutter-Bezug, kein Plattformkanal, kein
///     Vendor-SDK, keine Ein- und Ausgabe.
///  3. Es beschreibt Fachlichkeit oder eine Sprachprimitive, keine
///     Infrastruktur. Infrastruktur gehört hinter einen Domain-Vertrag, also
///     nach data oder services.
///
/// Stand heute leer, und das ist kein Versehen. Gegen pubspec.yaml geprüft:
/// flutter, flutter_localizations, flutter_riverpod, flutter_svg, geolocator,
/// go_router, maplibre_gl und supabase_flutter sind Flutter-gebunden oder
/// Vendor-SDKs, build_runner, flutter_lints, flutter_test und
/// go_router_builder sind Werkzeuge aus dev_dependencies. Keines davon
/// qualifiziert.
///
/// Ein neuer Eintrag ist eine Architekturentscheidung, nicht eine
/// Skriptänderung: er gehört mit Begründung in denselben Pull Request wie das
/// Paket selbst.
const _domainAllowedPackages = <String>[];

/// Gate 2, 3 und 6 sowie dependency-rules 1 bis 4: die Domäne bleibt
/// technikfrei und kennt nur das Dart-SDK und reine Dart-Primitive.
///
/// Diese Liste ist trotz der Erlaubnisliste nicht überflüssig. Sie liefert für
/// die häufigen Fälle die genaue Regelnummer, und ein Leser, der wissen will,
/// warum sein Import abgelehnt wurde, ist mit "Regel 3: Domain darf Supabase
/// nicht importieren" besser bedient als mit dem allgemeinen Satz aus
/// [_isAllowedDomainImport]. Trifft eines dieser Verbote, unterbleibt die
/// allgemeine Meldung, damit kein Import doppelt gemeldet wird.
const _domainBans = <Ban>[
  Ban(r'^package:flutter/', 'Regel 1: Domain darf Flutter nicht importieren'),
  Ban(r'^package:flutter_', 'Regel 1: Domain darf Flutter nicht importieren'),
  Ban(r'^package:riverpod', 'Regel 2: Domain darf Riverpod nicht importieren'),
  Ban(r'^package:supabase', 'Regel 3: Domain darf Supabase nicht importieren'),
  Ban(r'^package:go_router', 'Regel 4: Domain darf kein Routing importieren'),
  Ban(
    r'^package:shared_preferences',
    'Regel 4: Domain darf keine Storage-SDK importieren',
  ),
  Ban(
    r'^package:geolocator',
    'Regel 4: Domain darf keine Geräte-SDK importieren',
  ),
  // Kein eigener Eintrag für flutter_rotation_sensor und flutter_tts: beide
  // Paketnamen beginnen
  // selbst mit `flutter_` und fallen damit bereits unter das Flutter-Verbot
  // zwei Zeilen weiter oben, dieselbe Lage wie bei flutter_riverpod im Test
  // „Ä2". Ein zweiter, engerer Eintrag träfe denselben Import ein zweites
  // Mal. native_device_orientation trägt dieses Präfix nicht und bekommt
  // deshalb unten einen eigenen Eintrag, siehe die Begründung bei
  // [_orientationSdkBans].
  Ban(
    r'^package:native_device_orientation',
    'Regel 4: Domain darf keine Geräte-SDK importieren',
  ),
  // `audioplayers` traegt kein `flutter_`-Praefix und faellt in einer Domaene
  // deshalb nur unter die allgemeine Erlaubnisliste. Ein eigener Eintrag gibt
  // ihr dieselbe genaue Meldung wie `geolocator` fuer Regel 21, siehe die
  // Begruendung bei [_toneSdkBans].
  Ban(
    r'^package:audioplayers',
    'Regel 4: Domain darf keine Geräte-SDK importieren',
  ),
  Ban(
    r'^package:maplibre',
    'Regel 4: Domain darf keine Karten-SDK importieren',
  ),
  Ban(
    r'^package:webview_flutter',
    'Regel 4: Domain darf keine WebView-SDK importieren',
  ),
  // Gate 6 aus quality-gates.md nennt als Verstoß "Feature-domain imports
  // from core". Die Tabelle in dependency-rules.md bestätigt das: nur
  // Presentation und Application dürfen eng abgegrenztes Core benutzen.
  Ban(
    r'^package:fact_app/core/',
    'Gate 6: Feature-Domain darf nicht aus core importieren, nur '
        'Presentation und Application dürfen eng abgegrenztes core nutzen',
  ),
  Ban(r'/data/', 'Import-Policy: domain darf nicht auf data zeigen'),
  Ban(
    r'/presentation/',
    'Import-Policy: domain darf nicht auf presentation zeigen',
  ),
];

/// Gate 1: kein Supabase unterhalb von presentation.
///
/// Gate 1 nennt `features/**/presentation`. Geprüft wird trotzdem jedes
/// `presentation`-Segment unterhalb von `lib/` (siehe [_presentationPath]).
/// Ein `lib/shared/presentation/` ist dieselbe Schicht mit derselben Regel,
/// und ein Muster, das nur innerhalb von Features greift, würde diesen Fall
/// stillschweigend erlauben.
const _presentationBans = <Ban>[
  Ban(
    r'^package:supabase',
    'Regel 5: Presentation darf Supabase nicht direkt aufrufen',
  ),
  Ban(
    r'^package:sqflite',
    'Regel 6: Presentation darf lokale Datenbank nicht direkt aufrufen',
  ),
];

const _applicationBans = <Ban>[
  Ban(r'^package:flutter/', 'Application bleibt frei von Flutter'),
  Ban(r'^package:supabase', 'Application spricht nicht mit Vendor-SDKs'),
  Ban(
    r'/data/',
    'Application kennt nur Domain-Verträge, keine data-Implementierung',
  ),
  Ban(r'/presentation/', 'Application zeigt nicht auf presentation'),
];

const _dataBans = <Ban>[
  Ban(
    r'/presentation/',
    'Import-Policy: data darf nicht auf presentation zeigen',
  ),
];

/// Regel 11: core kennt keine Feature-Domäne.
const _coreBans = <Ban>[
  Ban(
    r'^package:fact_app/features/',
    'Regel 11: core darf keine Feature-Domäne kennen',
  ),
  Ban(r'^package:supabase', 'core bleibt vendorfrei'),
];

/// `dart:developer` ist ein Grenzfall. Gate 9 nennt wörtlich nur `print()`,
/// und `log()` ist in einer Debug-Sitzung ein legitimes Werkzeug. Trotzdem
/// soll der Logging-Vertrag aus core die einzige Ausgabe im Feature-Code sein.
/// Deshalb Hinweis statt Verstoß: die Meldung erinnert an den Vertrag,
/// blockiert aber keinen Merge, für den es keine dokumentierte Regel gibt.
const _featureBans = <Ban>[
  // Regel 18: der Karten-Host unter `lib/map/` ist App- und
  // UI-Infrastruktur, keine Geschäftsdomäne. Features geben Absichten ab,
  // statt die Karte zu steuern, und sehen deshalb nur `map/domain/`. Ohne
  // diese Zeile ist das eine Bitte: Kamera, Marker und Avatar wären für jedes
  // Feature direkt erreichbar, und die Trennung wäre binnen eines Schrittes
  // aufgebraucht.
  Ban(
    r'^package:fact_app/map/(?:presentation|data)/',
    'Regel 18: Features sehen vom Karten-Host nur map/domain/. Die Kamera '
        'gehört dem Host, ein Feature gibt eine Absicht ab',
  ),
  Ban(
    r'^dart:developer',
    'Logging-Vertrag: dart:developer umgeht die Logging-Schnittstelle aus '
        'core. Wenn das bleiben soll, gehört es in einen ADR',
    severity: Severity.hinweis,
  ),
];

/// Regel 19: der 3D-Avatar bleibt vorerst WebView (E-10), aber hinter einer
/// Schnittstelle, die der Rest des Codes nicht kennt.
///
/// `webview_flutter` steht heute **nicht** in pubspec.yaml und wird erst mit
/// E-10 freigegeben. Die Regel entsteht trotzdem jetzt: „hinter einer klaren
/// Schnittstelle kapseln" ist ohne eine Zeile wie diese eine
/// Absichtserklärung, und der erste Import kommt erfahrungsgemäß in dem
/// Schritt, in dem niemand mehr an die Absicht denkt.
const _webViewBans = <Ban>[
  Ban(
    r'^package:webview_flutter',
    'Regel 19: webview_flutter ist auf $_avatarHome beschränkt. Der Rest der '
        'App kennt nur die Schnittstelle des Avatars, nicht die WebView',
  ),
];

/// Regel 20: das Karten-SDK kennt nur der Karten-Host.
///
/// Die Entscheidung in `domain-map.md` sagt: der Host besitzt die Kamera,
/// Features geben Absichten ab. [_mapBans] (Regel 18) hält Features aus
/// `map/presentation/` heraus, verbietet aber nicht den **direkten** Griff zum
/// Paket. Ohne diese Regel lief, gemessen, ein
/// `import 'package:maplibre_gl/maplibre_gl.dart'` in
/// `lib/features/discovery/presentation/` mit Exit-Code 0 durch.
///
/// Ohne diese Regel bliebe die Entscheidung auf halber Strecke stehen: ein
/// Feature dürfte die Karte nicht über den Host steuern, wohl aber an ihm
/// vorbei. Heute risikofrei, weil `maplibre_gl` in `lib/` an keiner einzigen
/// Stelle importiert wird.
const _mapSdkBans = <Ban>[
  Ban(
    r'^package:maplibre_gl',
    'Regel 20: das Karten-SDK gehört dem Karten-Host unter $_mapHome. Ein '
        'Feature gibt eine Absicht ab, es steuert die Karte nicht selbst',
  ),
];

/// Regel 21: das Geo-SDK kennt nur der Ortungsdienst.
///
/// `domain-map.md:153-156` führt den `geolocation provider` unter „The
/// following are **not** business domains", in derselben Liste wie
/// `map rendering`, und `lib/features/README.md` gibt `services/` als Ort für
/// Vendor-Adapter ohne Oberfläche. Diese Regel entscheidet also nichts, sie
/// setzt eine akzeptierte Entscheidung durch.
///
/// Die Lücke ist gemessen worden, nicht vermutet: ohne die Regel lief ein
/// `import 'package:geolocator/geolocator.dart'` in
/// `lib/features/discovery/presentation/`, in `lib/app/`, in `lib/core/` und in
/// `lib/map/presentation/` mit Exit-Code 0 durch. [_domainBans] verbietet das
/// Paket zwar als Regel 4, aber nur in einem `domain/`-Segment; jedes andere
/// Verzeichnis unterhalb von `lib/` dürfte es sonst holen.
///
/// Heute ist die Regel nicht auslösbar: `lib/services/location/` enthält den
/// einzigen `geolocator`-Import in `lib/`. Sie hält den Zustand, statt ihn
/// herzustellen.
///
/// ## Warum das Präfix und nicht der volle Paketname
///
/// Regel 20 nennt `^package:maplibre_gl` vollständig, hier steht bewusst nur
/// `^package:geolocator`. Der Grund ist die Bauform des Pakets: `Position` und
/// `LocationAccuracy` stammen aus `geolocator_platform_interface`, dazu kommen
/// `geolocator_android`, `geolocator_apple` und `geolocator_web`. Wer am
/// Ortungsdienst vorbeigreift, holt sich mit hoher Wahrscheinlichkeit genau das
/// Interface-Paket, weil dort die Typen liegen. Ein Verbot, das nur `geolocator`
/// selbst kennt, ließe den naheliegendsten Umweg offen. Das Präfix trifft
/// deshalb die ganze Paketfamilie, wie Regel 4 es mit `^package:maplibre` tut.
///
/// ## Was die Regel nicht kann
///
///  * Sie prüft den **Import**, nicht den Inhalt. Ein Dienst, der die Position
///    an einen Ort weiterreicht, an den sie nicht gehört, passiert sie
///    anstandslos. Wohin der Aufenthaltsort des Nutzers fließen darf, ist eine
///    Frage von E-07 und bleibt Review-Sache.
///  * Sie gilt nur unterhalb von `lib/`, wie Regel 19 und 20. Ein Test darf
///    `geolocator` importieren, und
///    `test/services/location/geolocator_location_service_test.dart` tut es.
const _geoSdkBans = <Ban>[
  Ban(
    r'^package:geolocator',
    'Regel 21: das Geo-SDK gehört dem Ortungsdienst unter $_locationHome. Der '
        'Rest der App kennt nur den Domain-Vertrag des Dienstes, nicht das '
        'Vendor-Paket',
  ),
];

/// Regel 22: den Gerätespeicher kennt nur der Präferenz-Adapter.
///
/// Dieselbe Bauart wie die Regeln 19 bis 21, und dieselbe Begründung:
/// `lib/features/README.md` gibt `services/` als Ort für „Vendor-Adapter ohne
/// Oberfläche", und ein Schlüssel-Wert-Speicher ist genau das. Der Rest der App
/// kennt `KeyValueStore` aus `lib/core/preferences/`.
///
/// Die Regel setzt eine getroffene Entscheidung durch: das Paket ist eine
/// direkte Abhängigkeit, und `lib/services/preferences/` ist sein benannter
/// Ort.
///
/// Das Präfix und nicht der volle Name, wie bei Regel 21 und aus demselben
/// Grund: `shared_preferences_android`, `_foundation`, `_web` und vor allem
/// `shared_preferences_platform_interface` gehören zur Familie, und das
/// Interface-Paket ist der naheliegendste Umweg, weil dort
/// `SharedPreferencesStorePlatform` liegt. Genau daran hätte ein Test fast
/// vorbeigegriffen: der Zweig „Schreiben abgelehnt" in
/// `SharedPreferencesKeyValueStore` ist nur über dieses Paket erreichbar. Er
/// bleibt deshalb ungeprüft, statt die Regel zu umgehen.
///
/// Die Regel gilt wie 19 bis 21 nur unterhalb von `lib/`. Ein Test darf das
/// Paket importieren, und
/// `test/services/preferences/shared_preferences_key_value_store_test.dart`
/// tut es.
const _prefsSdkBans = <Ban>[
  Ban(
    r'^package:shared_preferences',
    'Regel 22: der Gerätespeicher gehört dem Präferenz-Adapter unter '
        '$_preferencesHome. Der Rest der App kennt nur den '
        'KeyValueStore-Vertrag aus core, nicht das Vendor-Paket',
  ),
];

/// Regel 24: den Kompass-Sensor kennt nur der Orientierungsdienst.
///
/// Dieselbe Bauart wie die Regeln 21 und 22, und dieselbe Begründung:
/// `lib/features/README.md` gibt `services/` als Ort für „Vendor-Adapter ohne
/// Oberfläche", und `flutter_rotation_sensor` ist genau das für den
/// Kompass-Sensor.
///
/// **Zwei Einträge und nicht einer.** Anders als bei Regel 21 und 22 fängt ein
/// Präfix auf den Paketnamen selbst hier nicht die ganze Familie: die
/// transitive Abhängigkeit `native_device_orientation` (`pubspec.lock`,
/// Version 2.1.1) trägt einen eigenen Paketnamen, der nicht mit
/// `flutter_rotation_sensor` beginnt, anders als `geolocator_platform_interface`
/// oder `shared_preferences_platform_interface`, die den Namen ihres
/// Hauptpakets als Präfix tragen. `native_device_orientation` bringt eine
/// eigene Gerätestellungs-API mit und ist damit der naheliegendste Umweg am
/// Orientierungsdienst vorbei, genau wie `geolocator_platform_interface` es
/// für Regel 21 ist. Beide Paketnamen stehen deshalb als eigene [Ban]-Einträge.
///
/// ## Warum [_domainBans] hier nur einen Eintrag für `native_device_orientation`
/// bekommt und keinen für `flutter_rotation_sensor`
///
/// `flutter_rotation_sensor` beginnt selbst mit `flutter_` und fällt in einer
/// Domäne bereits unter das allgemeine Flutter-Verbot aus [_domainBans]. Ein
/// zweiter, engerer Eintrag dort träfe denselben Import ein zweites Mal, mit
/// zwei Sätzen für dieselbe Zeile; siehe den Test „Ä2: ein benanntes Verbot
/// verdrängt die allgemeine Meldung" für dasselbe Prinzip an anderer Stelle.
/// `native_device_orientation` trägt kein `flutter_`-Präfix, würde also ohne
/// eigenen Eintrag nur die allgemeine Domain-Erlaubnisliste treffen, und
/// bekommt deshalb einen eigenen Eintrag in [_domainBans], damit eine Domäne
/// dieselbe genaue Regel 4 liest wie bei `geolocator` für Regel 21.
///
/// Die Regel gilt wie 19 bis 22 nur unterhalb von `lib/`. Ein Test darf beide
/// Pakete importieren, und
/// `test/services/orientation/rotation_sensor_orientation_service_test.dart`
/// tut es, soweit die Testdatei es ohne Plattformkanal kann.
const _orientationSdkBans = <Ban>[
  Ban(
    r'^package:flutter_rotation_sensor',
    'Regel 24: der Kompass-Sensor gehört dem Orientierungsdienst unter '
        '$_orientationHome. Der Rest der App kennt nur den Domain-Vertrag '
        'des Dienstes, nicht das Vendor-Paket',
  ),
  Ban(
    r'^package:native_device_orientation',
    'Regel 24: der Kompass-Sensor gehört dem Orientierungsdienst unter '
        '$_orientationHome. Der Rest der App kennt nur den Domain-Vertrag '
        'des Dienstes, nicht das Vendor-Paket',
  ),
];

/// Regel 25: die Sprachausgabe des Geräts kennt nur der Sprachdienst.
///
/// Dieselbe Bauart wie die Regeln 21, 22 und 24, und dieselbe Begründung:
/// `lib/features/README.md` gibt `services/` als Ort für „Vendor-Adapter ohne
/// Oberfläche“, und `flutter_tts` ist genau das für die Sprachausgabe.
///
/// **Ein Eintrag genügt hier**, anders als bei Regel 24. Geprüft im
/// `pubspec.yaml` des Pakets: `flutter_tts 4.2.5` hängt allein
/// an `flutter` und `flutter_web_plugins` aus der SDK und bringt keine
/// fremdnamige transitive Abhängigkeit mit. Es gibt also keinen Umweg mit
/// eigenem Paketnamen, wie `native_device_orientation` einer ist.
///
/// Und wie dort bekommt [_domainBans] keinen eigenen Eintrag: `flutter_tts`
/// beginnt selbst mit `flutter_` und fällt in einer Domäne schon unter das
/// allgemeine Flutter-Verbot.
///
/// Die Regel gilt wie 19 bis 24 nur unterhalb von `lib/`. Ein Test darf das
/// Paket importieren, und
/// `test/services/speech/flutter_tts_speech_service_test.dart` tut es: der
/// Adapter nimmt ein `FlutterTts` von außen, genau damit er ohne
/// Plattformkanal prüfbar ist.
const _speechSdkBans = <Ban>[
  Ban(
    r'^package:flutter_tts',
    'Regel 25: die Sprachausgabe gehört dem Sprachdienst unter '
        '$_speechHome. Der Rest der App kennt nur den Vertrag des Dienstes, '
        'nicht das Vendor-Paket',
  ),
];

/// Regel 26: die Tonwiedergabe kennt nur der Ton-Dienst.
///
/// Dieselbe Bauart wie die Regeln 21, 22, 24 und 25. **Ein Eintrag genügt**,
/// obwohl `audioplayers` sechs Plattformpakete mitbringt
/// (`audioplayers_android`, `_darwin`, `_linux`, `_web`, `_windows`,
/// `_platform_interface`): alle sechs tragen den Namen des Hauptpakets als
/// Präfix, anders als `native_device_orientation` bei Regel 24. In
/// `pubspec.lock` geprüft, nicht angenommen.
///
/// **Anders als bei Regel 25 bekommt [_domainBans] hier einen eigenen
/// Eintrag.** `flutter_tts` beginnt mit `flutter_` und fällt in einer Domäne
/// schon unter das allgemeine Flutter-Verbot; `audioplayers` nicht. Ohne den
/// Eintrag läse eine Domäne für diesen Import die unspezifische Meldung der
/// Erlaubnisliste statt Regel 4.
const _toneSdkBans = <Ban>[
  Ban(
    r'^package:audioplayers',
    'Regel 26: die Tonwiedergabe gehört dem Ton-Dienst unter '
        '$_toneHome. Der Rest der App kennt nur den Vertrag des Dienstes, '
        'nicht das Vendor-Paket',
  ),
];

/// Regel 28: das Öffnen von Webadressen kennt nur der Link-Dienst (P72).
///
/// Dieselbe Bauart wie die Regeln 21, 22 und 24 bis 26. **Ein Eintrag
/// genügt**: alle acht Pakete der Familie (`url_launcher_android`, `_ios`,
/// `_linux`, `_macos`, `_web`, `_windows`, `_platform_interface`) tragen den
/// Namen des Hauptpakets als Präfix, in `pubspec.lock` geprüft. In einer
/// Domäne meldet die allgemeine Erlaubnisliste; ein eigener Eintrag in
/// [_domainBans] lohnt nicht, weil keine Domäne je eine Adresse öffnet.
const _linkSdkBans = <Ban>[
  Ban(
    r'^package:url_launcher',
    'Regel 28: das Öffnen von Webadressen gehört dem Link-Dienst unter '
        '$_linkHome. Der Rest der App kennt nur den Vertrag des Dienstes, '
        'nicht das Vendor-Paket',
  ),
];

/// Regel 29: das Teilen kennt nur der Teilen-Dienst (P94).
///
/// Dieselbe Bauart wie Regel 28. **Ein Eintrag genügt**: das einzige weitere
/// Paket der Familie, `share_plus_platform_interface`, trägt den Namen des
/// Hauptpakets als Präfix, in `pubspec.lock` geprüft. `cross_file`, das
/// `share_plus` mitbringt, bleibt frei: es ist ein Dateityp und kein Zugang
/// zum Gerät. In einer Domäne meldet die allgemeine Erlaubnisliste.
const _shareSdkBans = <Ban>[
  Ban(
    r'^package:share_plus',
    'Regel 29: das Teilen gehört dem Teilen-Dienst unter $_shareHome. Der '
        'Rest der App kennt nur den Vertrag des Dienstes, nicht das '
        'Vendor-Paket',
  ),
];

/// Regel 30: Absturzberichte kennt nur der Dienst dafür (P88).
///
/// Dieselbe Bauart wie die Regeln 28 und 29. **Ein Eintrag genügt**: `sentry`
/// und `sentry_flutter` sind die einzigen Pakete der Familie in
/// `pubspec.lock`, und beide tragen das Präfix. Hier wiegt die Grenze
/// schwerer als bei den Nachbarn: jeder Aufruf am Dienst vorbei könnte Daten
/// anhängen, die der Filter des Dienstes nie sieht.
const _crashSdkBans = <Ban>[
  Ban(
    r'^package:sentry',
    'Regel 30: Absturzberichte gehören dem Dienst unter $_crashHome. Der '
        'Rest der App kennt nur den Vertrag des Dienstes, nicht das '
        'Vendor-Paket',
  ),
];

/// Regel 31: Kamera, Mediathek und Bildbearbeitung kennt nur der Foto-Dienst
/// (P127).
///
/// Dieselbe Bauart wie die Regeln 28 bis 30. Bei `image_picker` und
/// `path_provider` tragen alle Pakete der Familie das Präfix, in
/// `pubspec.lock` geprüft; `image` steht mit Schrägstrich, weil es sonst auch
/// `image_picker` träfe. Die Grenze wiegt hier schwer: ein gewähltes Foto trägt
/// noch den Aufnahmeort, und nur im Dienst ist sichergestellt, dass es so nicht
/// hinausgeht.
const _photoSdkBans = <Ban>[
  Ban(
    r'^package:(?:image_picker|image/|path_provider)',
    'Regel 31: Fotos gehören dem Foto-Dienst unter $_photoHome. Der Rest der '
        'App kennt nur die Verträge des Dienstes, nicht die Vendor-Pakete',
  ),
];

/// Gate 7: ADR-005 verbietet ein zweites DI-System, projektweit.
const _globalBans = <Ban>[
  Ban(r'^package:get_it', 'ADR-005: GetIt ist ausgeschlossen'),
  Ban(r'^package:injectable', 'ADR-005: injectable ist ausgeschlossen'),
];

// Schichtmuster
// -------------
// Eine Schicht wird an einem Pfadsegment erkannt, das genau `domain`,
// `application`, `presentation` oder `data` heißt. Zwischen `lib/` und der
// Schicht darf beliebige Struktur liegen, deshalb `(?:[^/]+/)*`:
// `lib/features/tours/karte/domain/entities/x.dart` ist Domäne, und
// `lib/map/domain/kamera_absicht.dart` ist es genauso.
//
// Bewusst nicht an `lib/features/` gebunden. Eine Schicht ist eine Schicht,
// gleich in welchem Modul sie liegt. Vorher verlangten drei der vier Muster
// das Literal `lib/features/`, und eine Datei `lib/map/domain/x.dart` mit
// Flutter-, Riverpod- und Supabase-Import passierte das Gate lautlos, während
// dieselben Importe unter `lib/features/` gemeldet wurden. Nur
// `_presentationPath` war schon allgemein, deshalb fiel die Asymmetrie
// überhaupt auf.
//
// Untrennbar dazu gehört [_modulwurzel]. Die Erlaubnisliste der Domäne kannte
// nur „eigenes Feature"; ohne die Modulwurzel würde sie in einem Modul
// außerhalb von `features/` jeden modulinternen Import als Verstoß melden.
//
// Weil `[^/]+` kein `/` überqueren kann, steht die Position vor `domain/`
// immer direkt hinter einem Schrägstrich. Das Segment muss also exakt `domain`
// lauten: `presentation/domain_helpers/` und `tours/subdomain/` treffen
// bewusst nicht.

/// Domäne, überall unterhalb von `lib/`.
final _domainPath = RegExp(r'^lib/(?:[^/]+/)*domain/');

/// Application-Schicht, überall unterhalb von `lib/`.
final _applicationPath = RegExp(r'^lib/(?:[^/]+/)*application/');

/// Data-Schicht, überall unterhalb von `lib/`.
final _dataPath = RegExp(r'^lib/(?:[^/]+/)*data/');

final _layers = <LayerRule>[
  LayerRule(name: 'domain', pathMatch: _domainPath, bans: _domainBans),
  LayerRule(
    name: 'application',
    pathMatch: _applicationPath,
    bans: _applicationBans,
  ),
  LayerRule(
    name: 'presentation',
    pathMatch: _presentationPath,
    bans: _presentationBans,
  ),
  LayerRule(name: 'data', pathMatch: _dataPath, bans: _dataBans),
  LayerRule(name: 'core', pathMatch: RegExp(r'^lib/core/'), bans: _coreBans),
  LayerRule(
    name: 'features',
    pathMatch: RegExp(r'^lib/features/'),
    bans: _featureBans,
  ),
  LayerRule(
    name: 'avatar-kapselung',
    pathMatch: _ausserhalbAvatarHome,
    bans: _webViewBans,
  ),
  LayerRule(
    name: 'karten-sdk',
    pathMatch: _ausserhalbMapHome,
    bans: _mapSdkBans,
  ),
  LayerRule(
    name: 'ortungs-sdk',
    pathMatch: _ausserhalbLocationHome,
    bans: _geoSdkBans,
  ),
  LayerRule(
    name: 'praeferenz-sdk',
    pathMatch: _ausserhalbPreferencesHome,
    bans: _prefsSdkBans,
  ),
  LayerRule(
    name: 'orientierungs-sdk',
    pathMatch: _ausserhalbOrientationHome,
    bans: _orientationSdkBans,
  ),
  LayerRule(
    name: 'sprach-sdk',
    pathMatch: _ausserhalbSpeechHome,
    bans: _speechSdkBans,
  ),
  LayerRule(
    name: 'ton-sdk',
    pathMatch: _ausserhalbToneHome,
    bans: _toneSdkBans,
  ),
  LayerRule(
    name: 'link-sdk',
    pathMatch: _ausserhalbLinkHome,
    bans: _linkSdkBans,
  ),
  LayerRule(
    name: 'teilen-sdk',
    pathMatch: _ausserhalbShareHome,
    bans: _shareSdkBans,
  ),
  LayerRule(
    name: 'absturz-sdk',
    pathMatch: _ausserhalbCrashHome,
    bans: _crashSdkBans,
  ),
  LayerRule(
    name: 'foto-sdk',
    pathMatch: _ausserhalbPhotoHome,
    bans: _photoSdkBans,
  ),
  // Gate 7 gilt projektweit, nicht nur im Produktionscode. Ein GetIt-Container
  // in einem Test, einem Integrationstest oder einem Werkzeugskript ist
  // derselbe Regelbruch.
  LayerRule(
    name: 'projektweit',
    pathMatch: RegExp(r'^(?:lib|test|integration_test|tool)/'),
    bans: _globalBans,
  ),
];

/// Verzeichnisse, die eingelesen werden.
///
/// In `lib/` laufen alle Prüfungen. In `test/`, `integration_test/` und
/// `tool/` greifen nur die Import-Verbote, deren Schichtmuster dort passt,
/// praktisch also Gate 7. Bewusst ausgenommen sind dort die Prüfungen auf
/// Ausgabe und Navigation: Werkzeugskripte dürfen `dart:io` benutzen und auf
/// die Konsole schreiben (dieses Skript selbst tut das), und Widget-Tests
/// navigieren legitim.
///
/// `integration_test/` steht mit in der Liste, weil Gate 7 projektweit gilt.
/// Das Verzeichnis existiert derzeit nicht, ein fehlendes Verzeichnis wird
/// beim Einlesen übersprungen.
const _scannedDirectories = <String>['lib', 'test', 'integration_test', 'tool'];

/// Geschäftsbegriffe, die laut Regel 11 nicht in core auftauchen dürfen.
const _forbiddenCoreConcepts = <String>[
  'fact',
  'tour',
  'challenge',
  'collection',
  'profile',
  'progression',
  'puzzle',
  'city',
];

/// Verzeichnis, in dem Route-Strings und die Navigator-API erlaubt sind
/// (ADR-004: Routing-Infrastruktur).
const _routingHome = 'lib/app/routing/';

/// App-Komposition. Die Tabelle in docs/architecture/dependency-rules.md gibt
/// ihr "All public feature entry points and services", und nur ihr. Deshalb
/// ist sie von Regel 8 und 9 ausgenommen.
const _appComposition = 'lib/app/';

/// Die App-Komposition, wie sie in einem Import steht (Regel 27, P18).
const _appImportPrefix = 'package:$_packageName/app/';

/// Dateien unter `lib/`, die `lib/app/` trotz Regel 27 importieren dürfen,
/// jeweils mit Grund.
///
/// Eine Ausnahme ist eine Zeile hier und keine stille Lücke im Muster. Wer
/// eine weitere einträgt, schreibt den Grund dazu und trägt sie in
/// `docs/rebuild/p18-importe.md` nach.
const _appImportAllowList = <String, String>{
  // Der Einstiegspunkt. `main()` startet die App, und die App ist
  // `lib/app/`; einen Weg darum herum gibt es nicht.
  'lib/main.dart': 'Einstiegspunkt',
};

/// Der einzige Ort, an dem `webview_flutter` vorkommen darf.
const _avatarHome = 'lib/map/presentation/avatar/';

/// Der Karten-Host, der einzige Ort, an dem das Karten-SDK vorkommen darf.
const _mapHome = 'lib/map/';

/// Der Ortungsdienst, der einzige Ort, an dem das Geo-SDK vorkommen darf.
///
/// `domain-map.md:153-156` zählt den `geolocation provider` zu den
/// unterstützenden Techniken und nicht zu den Geschäftsdomänen, also gehört er
/// nach `services/` und in kein Feature.
const _locationHome = 'lib/services/location/';

/// Der geteilte Kern, ADR-008.
///
/// Der einzige Ort außerhalb der eigenen Feature-Domäne, aus dem eine Domäne
/// importieren darf. Was hier liegt, ist in ADR-008 namentlich aufgeführt; ein
/// weiterer Eintrag ist eine Ergänzung dieses ADR und keine Datei.
const _kernelHome = 'lib/kernel/';

/// Der Kern, wie er in einem Import steht.
///
/// Abgeleitet aus [_kernelHome], damit Verzeichnis und Importpfad nicht
/// auseinanderlaufen können.
final _kernelImportPrefix =
    'package:fact_app/${_kernelHome.substring('lib/'.length)}';

/// Der Präferenz-Adapter, der einzige Ort, an dem der Gerätespeicher
/// vorkommen darf.
///
/// Wie [_locationHome] eine unterstützende Technik und keine Geschäftsdomäne.
/// Der Vertrag dazu steht in `lib/core/preferences/key_value_store.dart`.
const _preferencesHome = 'lib/services/preferences/';

/// Der Orientierungsdienst, der einzige Ort, an dem der Kompass-Sensor
/// vorkommen darf.
///
/// Wie [_locationHome] eine unterstützende Technik und keine Geschäftsdomäne,
/// siehe den Kopfkommentar von `lib/services/orientation/orientation_service.dart`.
const _orientationHome = 'lib/services/orientation/';

/// Der Sprachdienst, der einzige Ort, an dem `flutter_tts` vorkommen darf.
///
/// Wie [_locationHome] eine unterstützende Technik und keine Geschäftsdomäne,
/// siehe den Kopfkommentar von `lib/services/speech/speech_service.dart`.
const _speechHome = 'lib/services/speech/';

/// Der Ton-Dienst, der einzige Ort, an dem `audioplayers` vorkommen darf.
///
/// Wie [_locationHome] eine unterstützende Technik und keine Geschäftsdomäne,
/// siehe den Kopfkommentar von `lib/services/audio/tone_service.dart`.
const _toneHome = 'lib/services/audio/';

/// Der Link-Dienst, der einzige Ort, an dem `url_launcher` vorkommen darf.
///
/// Siehe den Kopfkommentar von `lib/services/links/link_opener.dart`.
const _linkHome = 'lib/services/links/';

/// Der Teilen-Dienst, der einzige Ort, an dem `share_plus` vorkommen darf.
///
/// Siehe den Kopfkommentar von `lib/services/share/link_sharer.dart`.
const _shareHome = 'lib/services/share/';

/// Der Dienst für Absturzberichte, der einzige Ort für `sentry_flutter`.
///
/// Siehe den Kopfkommentar von
/// `lib/services/crash_reporting/crash_reporter.dart`.
const _crashHome = 'lib/services/crash_reporting/';

/// Der Foto-Dienst, der einzige Ort für `image_picker`, `image` und
/// `path_provider`.
///
/// Siehe den Kopfkommentar von `lib/services/photos/photo_source.dart`.
const _photoHome = 'lib/services/photos/';

/// Alles unterhalb von `lib/`, außer [_mapHome] und außer jeder Domäne.
///
/// Die erste Ausnahme ist der Zweck der Regel: der Host darf das SDK.
///
/// Die zweite ist eine Abgrenzung und keine Lücke. `_domainBans` verbietet
/// `^package:maplibre` bereits als Regel 4, und seit die Schichtmuster nicht
/// mehr an `lib/features/` hängen, gilt das auch für `lib/map/domain/`, wo es
/// richtig ist: die Kartenverträge sind reines Dart. Ohne diese Ausnahme
/// bekäme eine Feature-Domäne für denselben Import **zwei** Meldungen. Das
/// Repository hält es an drei anderen Stellen genauso, siehe den Test
/// „Ä2: ein benanntes Verbot verdrängt die allgemeine Meldung": die
/// schichtgenaue Regel gewinnt, die allgemeine schweigt.
final _ausserhalbMapHome = RegExp(
  '^lib/(?!${_mapHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_locationHome] und außer jeder Domäne.
///
/// Aufgebaut wie [_ausserhalbMapHome], und aus demselben Grund. Die erste
/// Ausnahme ist der Zweck der Regel: der Dienst darf das SDK. Die zweite hält
/// die Meldung einfach, denn `_domainBans` verbietet `^package:geolocator`
/// bereits als Regel 4, und das ist in einer Domäne die genauere Aussage. Ohne
/// sie bekäme eine Feature-Domäne für denselben Import **zwei** Meldungen,
/// siehe den Test „Ä2: ein benanntes Verbot verdrängt die allgemeine Meldung":
/// die schichtgenaue Regel gewinnt, die allgemeine schweigt.
///
/// Der Ausschluss wird aus [_locationHome] zusammengesetzt, damit die Regel und
/// ihr einziger erlaubter Ort nicht auseinanderlaufen können.
final _ausserhalbLocationHome = RegExp(
  '^lib/(?!${_locationHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_preferencesHome] und außer jeder Domäne.
///
/// Wortgleich zu [_ausserhalbLocationHome] aufgebaut und aus denselben zwei
/// Gründen: der Adapter darf sein SDK, und in einer Domäne ist die Meldung von
/// Regel 4 die genauere. `_domainBans` verbietet `^package:shared_preferences`
/// dort schon seit langem, und zwar bevor es das Paket in `pubspec.yaml` gab.
final _ausserhalbPreferencesHome = RegExp(
  '^lib/(?!${_preferencesHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_orientationHome] und außer jeder
/// Domäne.
///
/// Wortgleich zu [_ausserhalbLocationHome] und [_ausserhalbPreferencesHome]
/// aufgebaut und aus denselben zwei Gründen: der Dienst darf sein SDK, und in
/// einer Domäne ist die Meldung von Regel 4 die genauere.
final _ausserhalbOrientationHome = RegExp(
  '^lib/(?!${_orientationHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_speechHome] und außer jeder Domäne.
///
/// Wortgleich zu den drei darüber aufgebaut und aus denselben zwei Gründen:
/// der Dienst darf sein SDK, und in einer Domäne ist die Meldung von Regel 4
/// die genauere.
final _ausserhalbSpeechHome = RegExp(
  '^lib/(?!${_speechHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_toneHome] und außer jeder Domäne.
///
/// Wortgleich zu den vier darüber aufgebaut und aus denselben zwei Gründen:
/// der Dienst darf sein SDK, und in einer Domäne ist die Meldung von Regel 4
/// die genauere.
final _ausserhalbToneHome = RegExp(
  '^lib/(?!${_toneHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_linkHome] und außer jeder Domäne.
///
/// Wortgleich zu den fünf darüber aufgebaut.
final _ausserhalbLinkHome = RegExp(
  '^lib/(?!${_linkHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_shareHome] und außer jeder Domäne.
///
/// Wortgleich zu [_ausserhalbLinkHome] aufgebaut.
final _ausserhalbShareHome = RegExp(
  '^lib/(?!${_shareHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_crashHome] und außer jeder Domäne.
///
/// Wortgleich zu [_ausserhalbLinkHome] aufgebaut.
final _ausserhalbCrashHome = RegExp(
  '^lib/(?!${_crashHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_photoHome] und außer jeder Domäne.
///
/// Wortgleich zu [_ausserhalbLinkHome] aufgebaut.
final _ausserhalbPhotoHome = RegExp(
  '^lib/(?!${_photoHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Alles unterhalb von `lib/`, außer [_avatarHome] und außer jeder Domäne.
///
/// Die erste Ausnahme ist der Zweck der Regel: der Avatar darf die WebView.
/// Sie steht als negative Vorausschau im Pfadmuster, weil eine Verbotsliste
/// keine Ausnahme kennt, und ist aus [_avatarHome] abgeleitet, damit die Regel
/// und ihr einziger erlaubter Ort nicht auseinanderlaufen können.
///
/// Die zweite ist wortgleich zu [_ausserhalbMapHome] und
/// [_ausserhalbLocationHome] und aus demselben Grund da. Gemessen, nicht
/// vermutet: ohne sie lieferte ein `webview_flutter` in
/// `lib/features/discovery/domain/` **zwei** Meldungen, einmal
/// `[avatar-kapselung] Regel 19` und einmal die allgemeine
/// `[domain] Domain-Erlaubnisliste`.
///
/// In einer Domäne wäre Regel 19 sogar **irreführend**. Sie sagt sinngemäß
/// „leg es nach [_avatarHome]", und dorthin darf eine Domäne unter keinen
/// Umständen zeigen. Die richtige Aussage ist dort die Domänenregel, nicht die
/// Heimatverzeichnis-Regel; deshalb steht `^package:webview_flutter` auch in
/// [_domainBans], damit eine Domäne die genaue Regelnummer bekommt und
/// nicht nur die allgemeine Erlaubnislisten-Meldung. Siehe den Test
/// „Ä2: ein benanntes Verbot verdrängt die allgemeine Meldung": die
/// schichtgenaue Regel gewinnt, die allgemeine schweigt.
final _ausserhalbAvatarHome = RegExp(
  '^lib/(?!${_avatarHome.substring('lib/'.length)})(?!(?:[^/]+/)*domain/)',
);

/// Presentation-Schicht, überall unterhalb von `lib/`.
///
/// `lib/shared/presentation/` und `lib/map/presentation/` sind dieselbe
/// Schicht mit derselben Regel. Wie bei den übrigen Schichtmustern zählt ein
/// Segment, das exakt `presentation` heißt.
final _presentationPath = RegExp(r'^lib/(?:[^/]+/)*presentation/');

/// Gate 8: rohe Navigation mit einem Route-String.
/// Trifft `context.go('/x')`, `.push('/x')`, `.goNamed('x')` und die Varianten
/// über `GoRouter.of(context)`.
///
/// Bewusst nicht erfasst: `.go(pathVariable)` mit einer Variable statt einem
/// Literal. Genau so sieht ADR-004-konformer Code aus, weil die typisierte
/// Route den Pfad liefert. Ein Verbot würde also korrekten Code melden.
final _rawNavPattern = RegExp(
  '\\.(?:go|push|replace|pushReplacement|goNamed|pushNamed|'
  'replaceNamed|pushReplacementNamed)\\s*\\(\\s*[\'"]',
);

/// Gate 8 und ADR-004: die rohe Navigator-API umgeht go_router vollständig.
/// ADR-004 hat "Navigator API directly" ausdrücklich verworfen. Erfasst jeden
/// statischen Zugriff auf `Navigator`, also `Navigator.of(context).push(...)`,
/// `Navigator.push`, `Navigator.pushNamed` und die übrigen.
final _navigatorApiPattern = RegExp(
  r'(?<![\w$.])Navigator\s*\.\s*[A-Za-z_]\w*',
);

/// Gate 9: Ausgabe im Produktionscode.
///
/// Erfasst `print(...)`, `debugPrint(...)` und die Tear-off-Form ohne Klammern
/// (`final f = print;`). `debugPrint` steht mit drin, weil Gate 9 sonst zwar
/// buchstabengetreu erfüllt, als Logging-Disziplin aber wirkungslos ist.
final _printPattern = RegExp(r'(?<![\w$.])(?:print|debugPrint)(?![\w$])');

/// Regel 7: ein Konstruktoraufruf eines Namens, der auf Repository, DataSource
/// oder Client endet. Typannotationen und Provider-Deklarationen treffen das
/// Muster nicht, weil dort keine öffnende Klammer direkt hinter dem Namen
/// steht.
final _instantiationPattern = RegExp(
  r'(?<![\w$.])(_?[A-Z]\w*(?:Repository|DataSource|Client))\s*\(',
);

/// Regel 12: Deklaration einer Notifier-Ableitung. Trifft
/// `extends Notifier<T>`, `extends AsyncNotifier<T>`, `extends StateNotifier<T>`
/// und die generierte Form `extends _$FooNotifier`.
final _notifierDeclarationPattern = RegExp(
  r'(?<![\w$])class\s+[\w$]+[^{;]*?\bextends\s+[\w$]*Notifier\b',
);

/// Regel 12: Navigationsaufruf, unabhängig davon, ob der Pfad ein Literal ist.
/// In einem Notifier ist auch die typisierte Navigation falsch, deshalb ist
/// dieses Muster breiter als `_rawNavPattern`.
final _navigationSignalPattern = RegExp(
  r'(?<![\w$.])(?:context|Navigator|GoRouter|router|_router)\s*\.\s*'
  r'(?:of\s*\(|(?:go|goNamed|push|pushNamed|pushReplacement|'
  r'pushReplacementNamed|replace|replaceNamed|pop|maybePop|popUntil)\b)',
);

/// Regel 13: Typen, die in einem Repository-Vertrag nichts zu suchen haben.
final _contractBans = <RegExp, String>{
  RegExp(r'Map\s*<\s*String\s*,\s*dynamic\s*>'):
      'Regel 13: Repository-Vertrag liefert keine JSON-Map, sondern ein '
      'Domain-Modell',
  RegExp(r'(?<![\w$.])AsyncValue\b'):
      'Regel 13: Repository-Vertrag liefert kein AsyncValue, das ist '
      'Presentation-Zustand',
  RegExp(r'(?<![\w$.])_?[A-Z]\w*Dto\b'):
      'Regel 13: Repository-Vertrag kennt keine DTOs, DTOs bleiben in data',
};

final _featurePattern = RegExp(r'^lib/features/([^/]+)/');
// Nicht-gierig zwischen Feature und Schicht, aus demselben Grund wie bei
// [_hasSegment]: die Schicht darf beliebig tief unter dem Feature liegen.
// `features/x/unterstruktur/data/...` ist damit dasselbe `data` wie
// `features/x/data/...`. Nicht-gierig statt gierig, damit
// `features/x/presentation/widgets/foo.dart` weiterhin die Schicht
// `presentation` liefert (die erste Übereinstimmung, direkt hinter dem
// Feature) und nicht ein zufälliges tieferes Segment. Für die eigenen
// Schichten war das schon über [_hasSegment] geschlossen, hier war es noch
// offen: derselbe Import entkam Regel 8 und 9, wenn das fremde Feature eine
// Unterstruktur hatte.
final _crossFeaturePattern = RegExp(
  r'package:fact_app/features/([^/]+)/(?:[^/]+/)*?(presentation|data)/',
);

/// Findet Direktiven am Zeilenanfang im strukturellen Quelltext. Das
/// URI-Literal darf in einer anderen Zeile stehen, deshalb wird ab hier bis
/// zum Semikolon gelesen (siehe [SourceView.directives]).
final _directivePattern = RegExp(
  r'^[ \t]*(?:import|export)\b',
  multiLine: true,
);

class Violation {
  const Violation({
    required this.file,
    required this.line,
    required this.detail,
    required this.rule,
    this.severity = Severity.verstoss,
  });

  final String file;
  final int line;
  final String detail;
  final String rule;
  final Severity severity;

  @override
  String toString() =>
      '$file:$line\n    gefunden: $detail\n    verletzt: $rule';
}

// ---------------------------------------------------------------------------
// Quelltext-Aufbereitung
// ---------------------------------------------------------------------------

/// Ein halboffener Bereich im Quelltext.
class SourceRange {
  const SourceRange(this.start, this.end);

  final int start;
  final int end;

  bool contains(int offset) => offset >= start && offset < end;
}

/// Ein String-Literal samt Inhalt.
class StringLiteral extends SourceRange {
  const StringLiteral(super.start, super.end, this.value);

  /// Inhalt zwischen den Anführungszeichen, unverändert übernommen.
  final String value;
}

/// Eine `import`- oder `export`-Direktive mit allen ihren URI-Literalen.
/// Ein bedingter Import hat zwei, deshalb eine Liste.
class Directive {
  const Directive(this.uris);

  final List<StringLiteral> uris;
}

/// Derselbe Quelltext in zwei Sichten plus die Stellen der String-Literale.
///
/// Der Grund: Gate 8 zielt genau auf String-Literale, ein Treffer in einem
/// Kommentar ist aber ein Fehlalarm. Ganze Zeilen zu überspringen, wenn sie
/// wie ein Kommentar aussehen, hat beides falsch gemacht. Deshalb wird der
/// Quelltext einmal überflogen und danach gezielt gefragt.
class SourceView {
  SourceView._(
    this.source,
    this.withoutComments,
    this.codeOnly,
    this._literals,
    this._interpolations,
    this._lineStarts,
  );

  factory SourceView.parse(String source) => _Masker(source).run();

  /// Unveränderter Quelltext, nur für Meldungstexte.
  final String source;

  /// Kommentare durch Leerzeichen ersetzt, String-Literale erhalten.
  /// Grundlage der Musterprüfungen.
  final String withoutComments;

  /// Zusätzlich sind String-Inhalte ersetzt. Grundlage für Struktursuchen, bei
  /// denen ein Semikolon oder eine Klammer in einem Literal stören würde.
  final String codeOnly;

  final List<StringLiteral> _literals;
  final List<SourceRange> _interpolations;
  final List<int> _lineStarts;
  List<Directive>? _directiveCache;

  /// Alle `import`- und `export`-Direktiven der Datei.
  ///
  /// Gelesen wird vom Schlüsselwort bis zum Semikolon, damit mehrzeilige
  /// Direktiven und bedingte Importe vollständig erfasst sind. Jedes
  /// URI-Literal zählt, nicht nur das erste.
  List<Directive> get directives => _directiveCache ??= _findDirectives();

  List<Directive> _findDirectives() {
    final result = <Directive>[];
    for (final match in _directivePattern.allMatches(codeOnly)) {
      final end = codeOnly.indexOf(';', match.end);
      if (end < 0) {
        continue;
      }
      final uris = _literals
          .where((l) => l.start >= match.start && l.start < end)
          .toList();
      if (uris.isNotEmpty) {
        result.add(Directive(uris));
      }
    }
    return result;
  }

  /// 1-basierte Zeilennummer einer Position.
  int lineAt(int offset) {
    var low = 0;
    var high = _lineStarts.length - 1;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (_lineStarts[mid] <= offset) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low + 1;
  }

  /// Die Originalzeile einer Position, ohne Rand-Leerzeichen.
  String lineText(int offset) {
    final index = lineAt(offset) - 1;
    final start = _lineStarts[index];
    final end = index + 1 < _lineStarts.length
        ? _lineStarts[index + 1]
        : source.length;
    return source.substring(start, end).trim();
  }

  /// Liegt die Position im Inhalt eines String-Literals? Der Code in einer
  /// Interpolation zählt nicht dazu, dort steht echter Code.
  bool insideLiteral(int offset) {
    if (!_literals.any((l) => l.contains(offset))) {
      return false;
    }
    return !_interpolations.any((r) => r.contains(offset));
  }

  /// Alle Treffer eines Musters, ohne die in Kommentaren und String-Literalen.
  Iterable<RegExpMatch> matches(RegExp pattern, {SourceRange? within}) {
    return pattern
        .allMatches(withoutComments)
        .where((m) => !insideLiteral(m.start))
        .where((m) => within == null || within.contains(m.start));
  }
}

const int _space = 0x20;
const int _lf = 0x0a;
const int _cr = 0x0d;

/// Überfliegt den Quelltext einmal und blendet Kommentare und String-Inhalte
/// aus. Bewusst kein echter Parser: das Skript darf keine Pakete brauchen,
/// `analyzer` wäre eine Entscheidung der Stufe 3.
class _Masker {
  _Masker(this.source)
    : _withoutComments = List<int>.of(source.codeUnits),
      _codeOnly = List<int>.of(source.codeUnits);

  final String source;
  final List<int> _withoutComments;
  final List<int> _codeOnly;
  final List<StringLiteral> _literals = <StringLiteral>[];
  final List<SourceRange> _interpolations = <SourceRange>[];

  SourceView run() {
    _scanCode(0, inInterpolation: false);
    final lineStarts = <int>[0];
    for (var i = 0; i < source.length; i++) {
      if (source.codeUnitAt(i) == _lf) {
        lineStarts.add(i + 1);
      }
    }
    return SourceView._(
      source,
      String.fromCharCodes(_withoutComments),
      String.fromCharCodes(_codeOnly),
      _literals,
      _interpolations,
      lineStarts,
    );
  }

  /// Zeilenumbrüche bleiben stehen, damit Zeilennummern und `^` in Mustern
  /// weiter stimmen.
  void _blank(List<int> buffer, int index) {
    final unit = source.codeUnitAt(index);
    if (unit != _lf && unit != _cr) {
      buffer[index] = _space;
    }
  }

  void _blankBoth(int index) {
    _blank(_withoutComments, index);
    _blank(_codeOnly, index);
  }

  /// Läuft über Code. Steht [inInterpolation], endet der Lauf an der
  /// schließenden Klammer der Interpolation und gibt deren Index zurück.
  int _scanCode(int start, {required bool inInterpolation}) {
    var i = start;
    var braces = 0;
    while (i < source.length) {
      final c = source[i];
      final next = i + 1 < source.length ? source[i + 1] : '';
      if (c == '/' && next == '/') {
        i = _scanLineComment(i);
        continue;
      }
      if (c == '/' && next == '*') {
        i = _scanBlockComment(i);
        continue;
      }
      if (c == "'" || c == '"') {
        i = _scanString(i, i, raw: false);
        continue;
      }
      if (c == 'r' && (next == "'" || next == '"')) {
        i = _scanString(i, i + 1, raw: true);
        continue;
      }
      if (inInterpolation) {
        if (c == '{') {
          braces++;
        } else if (c == '}') {
          if (braces == 0) {
            return i;
          }
          braces--;
        }
      }
      i++;
    }
    return i;
  }

  int _scanLineComment(int start) {
    var i = start;
    while (i < source.length && source[i] != '\n') {
      _blankBoth(i);
      i++;
    }
    return i;
  }

  /// Dart erlaubt geschachtelte Blockkommentare, deshalb die Tiefe.
  int _scanBlockComment(int start) {
    var i = start;
    var depth = 0;
    while (i < source.length) {
      if (source.startsWith('/*', i)) {
        depth++;
        _blankBoth(i);
        _blankBoth(i + 1);
        i += 2;
        continue;
      }
      if (source.startsWith('*/', i)) {
        depth--;
        _blankBoth(i);
        _blankBoth(i + 1);
        i += 2;
        if (depth <= 0) {
          return i;
        }
        continue;
      }
      _blankBoth(i);
      i++;
    }
    return i;
  }

  /// Liest ein String-Literal ab [literalStart] (also inklusive eines `r`) mit
  /// dem Anführungszeichen an [quoteAt] und merkt es sich als Literal.
  int _scanString(int literalStart, int quoteAt, {required bool raw}) {
    final quote = source[quoteAt];
    final terminator = source.startsWith(quote * 3, quoteAt)
        ? quote * 3
        : quote;
    final multiline = terminator.length == 3;
    var i = quoteAt + terminator.length;
    for (var k = literalStart; k < i; k++) {
      _blank(_codeOnly, k);
    }
    final content = StringBuffer();

    while (i < source.length) {
      if (!multiline && source[i] == '\n') {
        // Unbeendetes einzeiliges Literal. In gültigem Dart gibt es das nicht,
        // hier bricht der Lauf ab, statt den Rest der Datei auszublenden.
        break;
      }
      if (!raw && source[i] == r'\' && i + 1 < source.length) {
        _blank(_codeOnly, i);
        _blank(_codeOnly, i + 1);
        content.write(source.substring(i, i + 2));
        i += 2;
        continue;
      }
      if (!raw && source.startsWith(r'${', i)) {
        _blank(_codeOnly, i);
        _blank(_codeOnly, i + 1);
        var close = _scanCode(i + 2, inInterpolation: true);
        _interpolations.add(SourceRange(i + 2, close));
        if (close < source.length) {
          _blank(_codeOnly, close);
          close += 1;
        }
        content.write(source.substring(i, close));
        i = close;
        continue;
      }
      if (source.startsWith(terminator, i)) {
        for (var k = 0; k < terminator.length; k++) {
          _blank(_codeOnly, i + k);
        }
        i += terminator.length;
        _literals.add(StringLiteral(literalStart, i, content.toString()));
        return i;
      }
      _blank(_codeOnly, i);
      content.write(source[i]);
      i++;
    }
    _literals.add(StringLiteral(literalStart, i, content.toString()));
    return i;
  }
}

// ---------------------------------------------------------------------------
// Ablauf
// ---------------------------------------------------------------------------

void main() {
  if (!Directory('lib').existsSync()) {
    stderr.writeln('lib/ nicht gefunden. Aus der Projektwurzel aufrufen.');
    exit(2);
  }

  final files = <File>[];
  for (final name in _scannedDirectories) {
    final directory = Directory(name);
    if (!directory.existsSync()) {
      continue;
    }
    files.addAll(
      directory
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
    );
  }
  files.sort((a, b) => a.path.compareTo(b.path));

  final violations = <Violation>[];
  for (final file in files) {
    final posixPath = file.path.replaceAll(r'\', '/');
    final view = SourceView.parse(file.readAsStringSync());

    violations.addAll(_checkImports(posixPath, view));
    if (!posixPath.startsWith('lib/')) {
      continue;
    }
    violations
      ..addAll(_checkCoreConcepts(posixPath))
      ..addAll(_checkRawNavigation(posixPath, view))
      ..addAll(_checkNavigatorApi(posixPath, view))
      ..addAll(_checkOutput(posixPath, view))
      ..addAll(_checkInstantiation(posixPath, view))
      ..addAll(_checkNotifierNavigation(posixPath, view))
      ..addAll(_checkRepositoryContracts(posixPath, view));
  }

  _report(violations, files.length);
}

/// Bildet relative Importe auf ihre `package:`-Form ab.
///
/// Ohne das greifen die Schicht- und Feature-Verbote nur bei einer von zwei
/// gleichwertigen Schreibweisen, und `import '../../challenges/data/x.dart'`
/// wäre eine offene Tür.
String _resolveImport(String posixPath, String uri) {
  if (uri.contains(':')) {
    return uri;
  }
  final lastSlash = posixPath.lastIndexOf('/');
  final directory = lastSlash < 0 ? '' : posixPath.substring(0, lastSlash);
  final segments = <String>[];
  for (final segment in <String>[...directory.split('/'), ...uri.split('/')]) {
    if (segment.isEmpty || segment == '.') {
      continue;
    }
    if (segment == '..') {
      if (segments.isNotEmpty) {
        segments.removeLast();
      }
      continue;
    }
    segments.add(segment);
  }
  final resolved = segments.join('/');
  if (resolved.startsWith('lib/')) {
    return 'package:$_packageName/${resolved.substring('lib/'.length)}';
  }
  return resolved;
}

/// Enthält [path] ein Pfadsegment, das genau [segment] heißt?
///
/// Segmentweise statt per `contains`, damit `data_sources/` nicht als `data`
/// und `domain_helpers/` nicht als `domain` durchgeht.
bool _hasSegment(String path, String segment) =>
    path.split('/').contains(segment);

/// Zeigt [resolved] in die Schicht [layer] des Features [ownFeature]?
bool _pointsIntoOwnFeatureLayer(
  String ownFeature,
  String resolved,
  String layer,
) {
  final prefix = 'package:$_packageName/features/$ownFeature/';
  if (!resolved.startsWith(prefix)) {
    return false;
  }
  return _hasSegment(resolved.substring(prefix.length), layer);
}

/// Wurzel des Moduls, in dem eine Datei der Schicht [schicht] liegt: der Pfad
/// bis vor das Schichtsegment, als `package:`-Präfix geschrieben.
///
/// Für `lib/map/domain/kamera_absicht.dart` ist das `package:fact_app/map/`.
///
/// Gebraucht, seit die Schichtmuster nicht mehr an `lib/features/` hängen. Die
/// Erlaubnisliste der Domäne kannte bis dahin nur „eigenes Feature"; ohne
/// diese Wurzel würde sie in einem Modul außerhalb von `features/` jeden
/// modulinternen Import melden, also genau den Import, der dort richtig ist.
///
/// Eine Schicht direkt unter `lib/` gibt bewusst `null`. Die Wurzel wäre dann
/// das ganze Paket, und eine Erlaubnisliste, die alles erlaubt, ist keine.
String? _modulwurzel(String posixPath, String schicht) {
  final treffer = RegExp('^lib/(?:[^/]+/)*$schicht/').firstMatch(posixPath);
  if (treffer == null) {
    return null;
  }
  final bisSchicht = posixPath.substring(0, treffer.end - schicht.length - 1);
  if (bisSchicht == 'lib/') {
    return null;
  }
  return 'package:$_packageName/${bisSchicht.substring('lib/'.length)}';
}

/// Darf die Domäne den Import [resolved] haben?
///
/// Erlaubt ist genau das, was die Tabelle in
/// docs/architecture/dependency-rules.md der Domäne zugesteht:
///
///  * `dart:`-Importe, also das Dart-SDK;
///  * die eigene Feature-Domäne, egal ob absolut oder relativ geschrieben
///    (relative Importe sind hier schon zu ihrer `package:`-Form aufgelöst);
///  * die Domäne des eigenen Moduls, wenn die Datei außerhalb von `features/`
///    liegt: `lib/map/domain/` darf `package:fact_app/map/.../domain/...`
///    importieren, siehe [_modulwurzel];
///  * die geprüften reinen Dart-Pakete aus [_domainAllowedPackages].
///
/// Alles andere ist ein Verstoß. Erlaubnisliste statt Verbotsliste, weil eine
/// Verbotsliste diese Tabellenzeile strukturell nicht abbilden kann.
bool _isAllowedDomainImport(
  String? ownFeature,
  String? modulwurzel,
  String resolved,
) {
  if (resolved.startsWith('dart:')) {
    return true;
  }
  if (ownFeature != null &&
      _pointsIntoOwnFeatureLayer(ownFeature, resolved, 'domain')) {
    return true;
  }
  if (modulwurzel != null &&
      resolved.startsWith(modulwurzel) &&
      _hasSegment(resolved.substring(modulwurzel.length), 'domain')) {
    return true;
  }
  // Regel 23, ADR-008: der geteilte Kern. Die eine Auflockerung von Gate 6,
  // und sie ist absichtlich die kleinste, die D-18 löst: **ein** zusätzlicher
  // erlaubter Importpfad, kein Loch in Regel 11 und keine Ausnahmeliste, die
  // jemand pflegen müsste. Was im Kern liegen darf, steht in ADR-008 und wird
  // von [_kernelBans] und [_isAllowedKernelImport] eng gehalten.
  if (resolved.startsWith(_kernelImportPrefix)) {
    return true;
  }
  for (final package in _domainAllowedPackages) {
    if (resolved == 'package:$package' ||
        resolved.startsWith('package:$package/')) {
      return true;
    }
  }
  return false;
}

/// Regel 23, zweite Hälfte: was der Kern selbst importieren darf.
///
/// Eine Erlaubnisliste und keine Verbotsliste, aus demselben Grund, aus dem die
/// Domäne eine hat: ein neues Vendor-Paket, an das niemand gedacht hat, muss
/// **abgelehnt** werden und nicht durchrutschen. Der Kern liegt tiefer als jede
/// Domäne, ein Fremdimport dort wäre der teuerste im ganzen Baum.
///
/// Erlaubt sind genau drei Dinge: das Dart-SDK, der Kern selbst, und die
/// geprüften reinen Dart-Pakete aus [_domainAllowedPackages], die heute leer
/// ist. Insbesondere **nicht** erlaubt: `core`, `features`, `map`, `services`,
/// `app`, Flutter, Riverpod und jedes Vendor-SDK.
bool _isAllowedKernelImport(String resolved) {
  if (resolved.startsWith('dart:')) {
    return true;
  }
  if (resolved.startsWith(_kernelImportPrefix)) {
    return true;
  }
  for (final package in _domainAllowedPackages) {
    if (resolved == 'package:$package' ||
        resolved.startsWith('package:$package/')) {
      return true;
    }
  }
  return false;
}

/// Prüft alle Direktiven einer Datei gegen Schicht- und Feature-Grenzen.
List<Violation> _checkImports(String posixPath, SourceView view) {
  final found = <Violation>[];
  // Das eigene Feature ist das erste Segment hinter `features/`, unabhängig
  // von jeder Unterstruktur darunter. Daran hängt die Cross-Feature-Prüfung.
  final ownFeature = _featurePattern.firstMatch(posixPath)?.group(1);
  final activeLayers = _layers
      .where((l) => l.pathMatch.hasMatch(posixPath))
      .toList();
  final istDomaene = _domainPath.hasMatch(posixPath);
  final istKern = posixPath.startsWith(_kernelHome);
  final istPresentation = _presentationPath.hasMatch(posixPath);
  final domaenenModul = _modulwurzel(posixPath, 'domain');
  final presentationModul = _modulwurzel(posixPath, 'presentation');
  // Regel 8 und 9 gelten für alles unter `lib/`, nicht nur innerhalb von
  // `features/`. Zwei Ausnahmen, beide mit Grund:
  //
  //  * `lib/app/`: die Tabelle in dependency-rules.md gibt der
  //    App-Komposition "All public feature entry points and services". Der
  //    Router, `app.dart`, `bootstrap.dart` und das Tutorial leben davon.
  //  * `lib/core/`: [_coreBans] verbietet `package:fact_app/features/` schon
  //    pauschal und nennt dabei die genauere Regel 11. Ohne diese Ausnahme
  //    stünden für denselben Import zwei Sätze im Bericht.
  //  * `lib/kernel/`: dieselbe Abgrenzung wie bei `lib/core/`. Die
  //    Erlaubnisliste des Kerns lehnt `package:fact_app/features/` ohnehin ab
  //    und nennt dabei Regel 23, die genauere Aussage. Ohne diese Ausnahme
  //    stünden für denselben Import zwei Sätze im Bericht.
  final pruefeFremdeFeatureSchichten =
      posixPath.startsWith('lib/') &&
      !posixPath.startsWith(_appComposition) &&
      !posixPath.startsWith(_kernelHome) &&
      !posixPath.startsWith('lib/core/');
  final pruefeAppImporte =
      posixPath.startsWith('lib/') &&
      !posixPath.startsWith(_appComposition) &&
      !_appImportAllowList.containsKey(posixPath);

  for (final directive in view.directives) {
    for (final uri in directive.uris) {
      final resolved = _resolveImport(posixPath, uri.value);
      final detail = resolved == uri.value
          ? uri.value
          : '${uri.value} (aufgelöst: $resolved)';
      final lineNo = view.lineAt(uri.start);
      var domaeneSchonGemeldet = false;

      for (final layer in activeLayers) {
        for (final ban in layer.bans) {
          if (RegExp(ban.pattern).hasMatch(resolved)) {
            if (layer.name == 'domain') {
              domaeneSchonGemeldet = true;
            }
            found.add(
              Violation(
                file: posixPath,
                line: lineNo,
                detail: detail,
                rule: '[${layer.name}] ${ban.rule}',
                severity: ban.severity,
              ),
            );
          }
        }
      }

      // Die Erlaubnisliste der Domäne fängt alles auf, was kein Verbot
      // namentlich kennt: sqflite, http, hive, aber auch
      // `package:fact_app/app/` und `package:fact_app/services/`.
      if (istDomaene &&
          !domaeneSchonGemeldet &&
          !_isAllowedDomainImport(ownFeature, domaenenModul, resolved)) {
        found.add(
          Violation(
            file: posixPath,
            line: lineNo,
            detail: detail,
            rule:
                '[domain] Domain-Erlaubnisliste: die Domäne darf nur das '
                'Dart-SDK, die Domäne des eigenen Features bzw. Moduls und '
                'geprüfte reine Dart-Pakete importieren '
                '(dependency-rules.md, Tabelle '
                '"Allowed layer dependencies"). Technik gehört hinter einen '
                'Domain-Vertrag, also nach data oder services',
          ),
        );
      }

      // Regel 23, ADR-008: der Kern bleibt rein. Steht direkt neben der
      // Erlaubnisliste der Domäne, weil es dieselbe Bauform ist, nur strenger:
      // die Domäne darf ihre eigene Domäne und den Kern, der Kern darf nur
      // sich selbst.
      if (istKern && !_isAllowedKernelImport(resolved)) {
        found.add(
          Violation(
            file: posixPath,
            line: lineNo,
            detail: detail,
            rule:
                '[kernel] Regel 23: der geteilte Kern darf nur das Dart-SDK, '
                'sich selbst und geprüfte reine Dart-Pakete importieren. Was '
                'im Kern liegt, sehen alle Domänen; ein Fremdimport hier '
                'koppelt jede von ihnen. Der Kern ist kein Ablageort, siehe '
                'ADR-008',
          ),
        );
      }

      // Regel 27, P18: die App-Komposition sieht alles, aber niemand sieht
      // sie. Nur unter `lib/`: Tests der App-Komposition importieren sie
      // legitim, und `tool/` ist kein App-Code.
      //
      // Domäne und Kern sind ausgenommen, weil ihre Erlaubnislisten denselben
      // Import schon mit der genaueren Regel melden. Ohne diese Ausnahme
      // stünden für eine Zeile zwei Sätze im Bericht.
      if (pruefeAppImporte &&
          !istDomaene &&
          !istKern &&
          resolved.startsWith(_appImportPrefix)) {
        found.add(
          Violation(
            file: posixPath,
            line: lineNo,
            detail: detail,
            rule:
                'Regel 27: nichts außerhalb von $_appComposition importiert '
                '$_appComposition. Theme und Strings liegen in lib/core/, '
                'Navigation kommt als Rückruf aus der Route (P18)',
          ),
        );
      }

      // Gate 4 und 5: das presentation oder data eines Features, gelesen von
      // außerhalb dieses Features. Gilt auch, wenn `ownFeature` null ist:
      // sonst wäre derselbe Import unter `lib/features/` ein Verstoß und
      // unter `lib/map/` erlaubt.
      final cross = _crossFeaturePattern.firstMatch(resolved);
      if (pruefeFremdeFeatureSchichten &&
          cross != null &&
          cross.group(1) != ownFeature) {
        final target = cross.group(1);
        final layer = cross.group(2);
        found.add(
          Violation(
            file: posixPath,
            line: lineNo,
            detail: detail,
            rule: layer == 'presentation'
                ? 'Regel 8: presentation von "$target" darf nur dieses Feature '
                      'selbst importieren, außerhalb davon nur die '
                      'App-Komposition unter $_appComposition'
                : 'Regel 9: data von "$target" darf nur dieses Feature selbst '
                      'importieren, außerhalb davon nur die App-Komposition '
                      'unter $_appComposition',
          ),
        );
      }

      // Regel 17: die Tabelle erlaubt Presentation nur Application, Domain
      // und eng abgegrenztes Core. Das eigene `data/` steht nicht in der
      // Zeile. Geprüft wird nur das eigene Feature bzw. eigene Modul: fremdes
      // `data/` meldet schon Regel 9, und zwei Meldungen für denselben Import
      // helfen niemandem.
      //
      // Zwei Bedingungen als Oder, aber nur ein found.add, damit aus zwei
      // wahren Bedingungen nie zwei Meldungen werden:
      //
      //  * die alte, feature-weite Prüfung über [_pointsIntoOwnFeatureLayer].
      //    Sie bleibt nötig, weil sie über die ganze Feature-Unterstruktur
      //    reicht, nicht nur über das Modul der geprüften Datei: eine Datei
      //    in `features/tours/karte/presentation/` darf auch nicht auf
      //    `features/tours/anderswo/data/` zeigen, und [_modulwurzel] allein
      //    sähe nur `features/tours/karte/`.
      //  * dieselbe Ableitung über [_modulwurzel], die für die Domäne schon
      //    dasteht (siehe [_isAllowedDomainImport]). Sie schließt die
      //    gemessene Lücke aus dem Kopfkommentar: ein Modul außerhalb von
      //    `lib/features/`, etwa `lib/map/presentation/` auf
      //    `lib/map/data/`, hatte bis hierher kein `ownFeature` und wurde
      //    deshalb übersprungen.
      //
      // Kein Doppelmelden gegenüber Regel 9: [_modulwurzel] kommt aus dem
      // Pfad der geprüften Datei selbst. Ein fremdes `features/x/data/` kann
      // also nie mit diesem Präfix beginnen, die Abgrenzung auf das eigene
      // Modul ergibt sich von selbst, ohne eigene Ausnahmeliste.
      //
      // Eine Schicht direkt unter `lib/` liefert bei [_modulwurzel] bewusst
      // `null` (dort wäre die Wurzel das ganze Paket). Der zweite Zweig
      // bleibt dann einfach aus, das ist keine Ausnahme, sondern dieselbe
      // Absicht, die [_modulwurzel] schon für sich beansprucht.
      final zeigtAufEigenesData =
          (ownFeature != null &&
              _pointsIntoOwnFeatureLayer(ownFeature, resolved, 'data')) ||
          (presentationModul != null &&
              resolved.startsWith(presentationModul) &&
              _hasSegment(
                resolved.substring(presentationModul.length),
                'data',
              ));
      if (istPresentation && zeigtAufEigenesData) {
        found.add(
          Violation(
            file: posixPath,
            line: lineNo,
            detail: detail,
            rule:
                'Regel 17: presentation darf nicht auf data zeigen, auch '
                'nicht auf das eigene. Zugriff läuft über Application oder '
                'einen Domain-Vertrag',
          ),
        );
      }
    }
  }

  return found;
}

/// Regel 11: unterhalb von core darf kein Geschäftsbegriff im Pfad stehen,
/// weder im Dateinamen noch in einem Verzeichnisnamen.
List<Violation> _checkCoreConcepts(String posixPath) {
  const prefix = 'lib/core/';
  if (!posixPath.startsWith(prefix)) {
    return const [];
  }
  final relative = posixPath.substring(prefix.length);
  final tokens = relative
      .split(RegExp(r'[/_.]'))
      .where((t) => t.isNotEmpty && t != 'dart')
      .toList();

  for (final concept in _forbiddenCoreConcepts) {
    if (tokens.contains(concept) || tokens.contains('${concept}s')) {
      return [
        Violation(
          file: posixPath,
          line: 1,
          detail: relative,
          rule: 'Regel 11: core darf das Konzept "$concept" nicht besitzen',
        ),
      ];
    }
  }
  return const [];
}

/// Gate 8: ADR-004 verbietet rohe Route-Strings außerhalb von app/routing.
List<Violation> _checkRawNavigation(String posixPath, SourceView view) {
  if (posixPath.startsWith(_routingHome)) {
    return const [];
  }
  return view
      .matches(_rawNavPattern)
      .map(
        (m) => Violation(
          file: posixPath,
          line: view.lineAt(m.start),
          detail: view.lineText(m.start),
          rule:
              'ADR-004: keine rohen Route-Strings außerhalb '
              '$_routingHome, typisierte Route verwenden',
        ),
      )
      .toList();
}

/// Gate 8: die rohe Navigator-API umgeht go_router.
List<Violation> _checkNavigatorApi(String posixPath, SourceView view) {
  if (posixPath.startsWith(_routingHome)) {
    return const [];
  }
  return view
      .matches(_navigatorApiPattern)
      .map(
        (m) => Violation(
          file: posixPath,
          line: view.lineAt(m.start),
          detail: view.lineText(m.start),
          rule:
              'ADR-004: die Navigator-API umgeht go_router. Navigation läuft '
              'über eine typisierte Route, Infrastruktur nur in $_routingHome',
        ),
      )
      .toList();
}

/// Gate 9: keine direkte Ausgabe im Produktionscode.
List<Violation> _checkOutput(String posixPath, SourceView view) {
  return view
      .matches(_printPattern)
      .map(
        (m) => Violation(
          file: posixPath,
          line: view.lineAt(m.start),
          detail: view.lineText(m.start),
          rule:
              'Gate 9: kein print() oder debugPrint() im Produktionscode, '
              'Logging-Vertrag aus core verwenden',
        ),
      )
      .toList();
}

/// Regel 7: Widgets instanziieren keine Repositories oder Vendor-Clients.
///
/// Geprüft wird presentation und application. ADR-005 formuliert die Regel als
/// "Widgets/notifiers do not instantiate repositories or vendor clients", und
/// ein Notifier liegt je nach Reifegrad des Features in der einen oder der
/// anderen Schicht. Nur presentation zu prüfen hätte die Regel davon abhängig
/// gemacht, wo der Notifier gerade wohnt.
List<Violation> _checkInstantiation(String posixPath, SourceView view) {
  final String schicht;
  if (_presentationPath.hasMatch(posixPath)) {
    schicht = 'presentation';
  } else if (_applicationPath.hasMatch(posixPath)) {
    schicht = 'application';
  } else {
    return const [];
  }
  return view
      .matches(_instantiationPattern)
      .map(
        (m) => Violation(
          file: posixPath,
          line: view.lineAt(m.start),
          detail: m.group(1)!,
          rule:
              'Regel 7: $schicht instanziiert keine Repositories, '
              'DataSources oder Vendor-Clients. Abhängigkeit über einen '
              'Provider beziehen (ADR-005)',
        ),
      )
      .toList();
}

/// Regel 12: Notifier navigieren nicht.
///
/// Geprüft wird nur der Rumpf der Notifier-Klasse. Ein Widget in derselben
/// Datei darf navigieren, sonst wäre das ein Fehlalarm.
List<Violation> _checkNotifierNavigation(String posixPath, SourceView view) {
  final found = <Violation>[];
  final declarations = _notifierDeclarationPattern.allMatches(view.codeOnly);
  for (final declaration in declarations) {
    final bodyStart = view.codeOnly.indexOf('{', declaration.end);
    if (bodyStart < 0) {
      continue;
    }
    final body = SourceRange(
      bodyStart,
      _matchingBrace(view.codeOnly, bodyStart),
    );
    for (final m in view.matches(_navigationSignalPattern, within: body)) {
      found.add(
        Violation(
          file: posixPath,
          line: view.lineAt(m.start),
          detail: view.lineText(m.start),
          rule:
              'Regel 12: Notifier navigieren nicht. Navigation gehört in die '
              'Presentation, die auf den Zustand reagiert (ADR-004)',
        ),
      );
    }
  }
  return found;
}

/// Findet die schließende Klammer zu der öffnenden bei [openIndex].
int _matchingBrace(String codeOnly, int openIndex) {
  var depth = 0;
  for (var i = openIndex; i < codeOnly.length; i++) {
    final c = codeOnly[i];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) {
        return i;
      }
    }
  }
  return codeOnly.length;
}

/// Regel 13: Repository-Verträge liefern keine DTOs, JSON-Maps oder AsyncValue.
List<Violation> _checkRepositoryContracts(String posixPath, SourceView view) {
  if (!posixPath.contains('/domain/repositories/')) {
    return const [];
  }
  final found = <Violation>[];
  for (final entry in _contractBans.entries) {
    for (final m in view.matches(entry.key)) {
      found.add(
        Violation(
          file: posixPath,
          line: view.lineAt(m.start),
          detail: view.lineText(m.start),
          rule: entry.value,
        ),
      );
    }
  }
  return found;
}

void _report(List<Violation> all, int filesChecked) {
  final violations = all.where((v) => v.severity == Severity.verstoss).toList();
  final hints = all.where((v) => v.severity == Severity.hinweis).toList();

  if (violations.isEmpty) {
    stdout.writeln('Architektur-Check: $filesChecked Dateien, keine Verstöße.');
  } else {
    stdout.writeln(
      'Architektur-Check: ${violations.length} Verstoß bzw. Verstöße in '
      '$filesChecked Dateien.\n',
    );
    for (final v in violations) {
      stdout.writeln('  $v\n');
    }
  }

  if (hints.isNotEmpty) {
    stdout.writeln(
      '\n${hints.length} Hinweis bzw. Hinweise, die den Lauf nicht abbrechen:\n',
    );
    for (final h in hints) {
      stdout.writeln('  $h\n');
    }
  }

  if (violations.isEmpty && hints.isEmpty) {
    return;
  }

  stdout.writeln(
    'Regelquellen: docs/architecture/dependency-rules.md, '
    'docs/engineering/quality-gates.md, '
    'docs/decisions/adr/ADR-004-go-router-typed-navigation.md, '
    'docs/decisions/adr/ADR-005-riverpod-dependency-injection.md',
  );
  if (violations.isNotEmpty) {
    exit(1);
  }
}
