import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/application/user_photo_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/cited_text.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/fact_detail_palette.dart';
import 'package:fact_app/features/facts/presentation/fact_picture_credit.dart';
import 'package:fact_app/features/facts/presentation/fact_sources.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_reveal.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_sheet_parts.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_head.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_links.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

/// Die Fakt-Akte, `02_Frontend/app/screen-fact.jsx:64-740`
/// (`FactDetailScreen`). Die Zeilennummern der P38-Teile beziehen sich auf
/// den Quellstand `b61af1e` (Spezifikation `docs/rebuild/p38-akte.md`).
///
/// ## Lesen nur vor Ort, und das ist eine Produktregel
///
/// **Die Akte darf niemals ohne räumliche Nähe vollständig lesbar sein.** Der
/// Fix in `screen-map.jsx:2137-2142` sagt es wörtlich: „ohne GPS NIE die
/// Fakt-Detail-Seite direkt öffnen. Sonst könnte man durch Antippen aus
/// 1000 km Entfernung einen Fakt lesen". Die Akte hält die Regel selbst
/// fest (`screen-fact.jsx:256-262`): gesammelt oder vor Ort
/// heißt ganzer Text, sonst nur der erste Absatz mit einer Hinweiskarte.
/// Ob der Nutzer vor Ort ist, sagt [FactPage.collectGate], gerechnet mit
/// derselben Regel wie die Karte. Der einzige Einstieg liegt weiter hinter
/// dem Sammeln (`FactRoute` in `app/routing/app_routes.dart`).
///
/// **Seit dem 25.12.2026 ist entschieden, dass sich das ändert:** jede
/// Geschichte soll überall ganz zu lesen sein, eingesammelt wird weiter nur
/// vor Ort. Das steht hinter [FactPage.readableAnywhere] und ist ab Werk aus;
/// solange gilt die Regel oben unverändert.
///
/// ## Was hier bewusst fehlt, jedes mit seinem Auslöser
///
/// * **Damals/Heute** (`:701-715`). Schritt 24, braucht die
///   Kamera-Berechtigung (E-20).
/// * **Das Reveal nach dem Sammeln in der Akte** (`:764-871`). Heute führt
///   jeder Weg hierher über den Münzflug der Karte; wer in der Akte sammelt,
///   sieht das Banner.
/// * **Die Lightbox** (`:906-927`) und die Wisch-nach-unten-Geste
///   (`:218-223`). Beide hängen an der Blatt-Darstellung, die diese Route
///   nicht hat.
/// * **Der hohe Kopf ohne Bild** (`:411`). Dort springt das Stadtbild oder ein
///   Farbband ein, siehe `fact_story_head.dart` (J172).
/// * **Die Zeile „Akte #29“** (`:367`). Sie sagte niemandem etwas (J172).
/// Weggelassen und nicht leer gebaut: ein Knopf, der nichts tut, ist gegenüber
/// dem Nutzer eine Unwahrheit (E-33).
///
/// ## Teilen (P94, J49)
///
/// Rechts neben dem Lesezeichen, wie `:446-466`. Geteilt werden Titel und ein
/// Link auf `www.fact-guide.com/fact/<Kennung>`, nie der Text der Akte: der
/// gehört weiter nur dem, der vor Ort war. Auch Gäste dürfen teilen, die
/// Quelle fragt nach keinem Konto.
///
/// ## Der Ort im Ordnerbaum
///
/// `lib/features/README.md:15` gibt `facts` ausdrücklich die "Akte-Ansicht".
/// Die Nutzerposition kommt trotzdem von außen herein: sie gehört
/// `discovery`, und Regel 8 der `dependency-rules.md` lässt dieses Feature
/// dessen `presentation/` nicht lesen. Der Adapter sitzt in
/// `app/routing/app_routes.dart`, wie `mapSurface` bei der Karte.
class FactPage extends ConsumerStatefulWidget {
  /// Erzeugt die Akte zu [factId].
  const FactPage({
    required this.factId,
    required this.collectGate,
    this.readableAnywhere = false,
    required this.collectReward,
    this.collectWithoutCoins = false,
    required this.onCollect,
    this.userPosition,
    this.puzzles,
    this.thenAndNow,
    this.placeQuestions,
    this.moderation,
    this.reactions,
    this.conversation,
    this.tourNote,
    this.isSealed = false,
    this.onReadAnyway,
    this.cityPicture,
    this.photoReport,
    this.onWalkThere,
    this.next,
    super.key,
  });

  /// `height: 'min(50dvh, 480px)'` am Hero, `:268`.
  static const double heroMaxHeight = 480;

  /// `minHeight: 280` am Hero, `:268`.
  static const double heroMinHeight = 280;

  /// Anteil der Bildschirmhöhe, `50dvh`, `:268`.
  static const double heroHeightFraction = 0.5;

  /// `marginTop: -40` am Inhaltsblatt, `:346`.
  static const double sheetOverlap = 40;

  /// `borderRadius: '24px 24px 0 0'` am Inhaltsblatt, `:346`.
  static const double sheetCornerRadius = 24;

  /// `padding: '8px 20px …'` am Inhaltsblatt, `:346`.
  static const EdgeInsets sheetPadding = EdgeInsets.only(
    top: 8,
    left: 20,
    right: 20,
  );

  /// Der untere Innenabstand des Inhaltsblatts, `:346`.
  ///
  /// Die Quelle wählt `isCollected ? 80 : 140` (`:490`). Die 140 halten den
  /// schwebenden Sammelknopf frei ([sheetBottomPaddingWithButton]); ohne
  /// Knopf, also gesammelt, gelten die 80.
  static const double sheetBottomPadding = 80;

  /// Der untere Innenabstand, solange der Sammelknopf schwebt, `:490`.
  static const double sheetBottomPaddingWithButton = 140;

  /// `bottom: 100` des Sammelknopfs (`:876`), gezählt über der Tab-Leiste.
  ///
  /// Die PWA misst ab der Unterkante des Rahmens, und ihre Tab-Leiste ist
  /// rund 84 Pixel hoch. Hier meldet `Scaffold.extendBody` die Leiste als
  /// unteres Padding, also bleiben die 16 darüber.
  static const double collectButtonBottomGap = 16;

  /// `left: 16, right: 16` des Sammelknopfs, `:876`.
  static const double collectButtonInset = 16;

  /// `minHeight: 52` des Sammelknopfs, `:878`.
  static const double collectButtonMinHeight = 52;

  /// Vorlesen und Mehr/Weniger. Die Quelle hat 44 (`:553`, `:589`); Android
  /// verlangt 48, und seit E-566 sind beide für Vorleser eigene Knöpfe.
  static const double minTapHeight = 48;

  /// Abstand der Knöpfe zur sicheren Fläche.
  ///
  /// Die Quelle setzt `top: 54` (`:302`) und zählt dabei ab dem Bildschirmrand
  /// eines iPhones im Browser. Hier zählte es unter der Uhr noch einmal dazu
  /// und schob die Knöpfe mitten ins Bild (J172).
  static const double navigationRowTop = 8;

  /// `left: 16` und `right: 16` der Navigationszeile, `:302`.
  static const double navigationRowInset = 16;

  /// `gap: 8` zwischen Merken und Teilen, `screen-fact.jsx:446`.
  static const double navigationGap = 8;

  /// `width/height: 44` beider Knöpfe, `screen-fact.jsx:439` am Stand `e24d67d`.
  static const double backButtonSize = 44;

  /// `borderRadius: 13` beider Knöpfe, ebenda.
  static const double backButtonRadius = 13;

  /// Unsichtbarer Rand um Zurück und Merken (J46, P57): sichtbar bleiben die
  /// Knöpfe 44 Pixel groß, die Tippfläche misst 48, wie Android verlangt.
  /// Die Knöpfe rücken dafür nicht, der Rand ragt nach außen.
  static const double tapInset = 2;

  /// `width/height: 22` des Chevrons, ebenda `:444`.
  static const double chevronSize = 22;

  /// `bottom: 72` der Bildunterschrift, `:286`.
  static const double heroCaptionBottom = 72;

  /// So breit darf die Urheberangabe werden. Die Quelle: 72 bei 8 Pixeln
  /// Schrift, hier im selben Verhältnis zu 11.
  static const double heroAttributionMaxWidth = 112;

  /// Der rechte Rand der Bildunterschrift, sobald ein Bild da ist. Die Quelle
  /// lässt 80 Pixel für eine Urheberangabe in 8 Pixeln Schrift.
  static const double heroCaptionRightWithImage = 136;

  /// `left: 16` der Bildunterschrift, `:286`.
  static const double heroCaptionInset = 16;

  /// Die dunkle Unterlage hinter der Bildunterschrift (J47, P58).
  ///
  /// Die Quelle setzt die Zeile in `rgba(255,255,255,0.4)` direkt aufs Bild,
  /// 2,2 : 1. Sie steht 72 Pixel über dem Rand und damit mitten in der
  /// Aufblendung zum hellen Grund; deckendes Weiß allein reicht dort im
  /// hellen Theme nicht, und unter einem Foto kann jede Farbe liegen.
  /// Schwarz mit Deckkraft 0,55 hält Weiß auch über reinem Weiß bei
  /// 4,7 : 1.
  static const Color heroCaptionScrim = Color(0x8C000000);

  /// Der Rand der Unterlage. Mindestens 4 Pixel, damit der Grund, gegen den
  /// gemessen wird, die Unterlage ist und nicht das Bild daneben. Die Schrift
  /// selbst bleibt, wo sie war: der Rand geht von den Abständen der Quelle ab.
  static const EdgeInsets heroCaptionScrimPadding = EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 4,
  );

  /// Die Kennung der Unterlage, für Tests.
  static const Key heroCaptionScrimKey = Key('fact-hero-caption-scrim');

  /// Wie lange der Sprung zur Quellenliste dauert.
  ///
  /// Die Quelle sagt nur `behavior: 'smooth'` (`:32`) und überlässt Dauer und
  /// Kurve dem Browser. 300 ms sind Flutters eigener Standardwert für dieselbe
  /// Geste und die einzige Zahl hier, die nicht aus der Quelle stammt.
  static const Duration sourceJumpDuration = Duration(milliseconds: 300);

  /// Der Anker der Quellenliste, in der Quelle `id="fact-sources"` (`:478`).
  @visibleForTesting
  static const Key sourcesKey = Key('fact-sources');

  /// Der Zurück-Knopf.
  @visibleForTesting
  static const Key backButtonKey = Key('fact-back');

  /// Lädt noch einmal, wenn der Fakt nicht zu holen war (E-141).
  @visibleForTesting
  static const Key retryKey = Key('fact-retry');

  /// Der Knopf zum Merken, für Tests (P09c).
  static const Key saveButtonKey = Key('fact-save');

  /// Der Knopf zum Teilen, für Tests (P94).
  static const Key shareButtonKey = Key('fact-share');

  /// Der Hinweis auf einem archivierten Fakt, für Tests (P96).
  static const Key archivedNoteKey = Key('fact-archived-note');

  /// Die kurze Rückmeldung nach dem Merken, für Tests.
  static const Key noticeKey = Key('fact-notice');

  /// So lange steht sie da, `screen-fact.jsx` am Stand `e24d67d`.
  static const Duration noticeDuration = Duration(milliseconds: 2600);

  /// Die Hero-Fläche.
  @visibleForTesting
  static const Key heroKey = Key('fact-hero');

  /// Das Medienbild im Hero.
  @visibleForTesting
  static const Key heroImageKey = Key('fact-hero-image');

  /// Das Inhaltsblatt unter dem Hero.
  @visibleForTesting
  static const Key sheetKey = Key('fact-sheet');

  /// Die Absätze des Fakttexts samt Zitat-Hochziffern.
  ///
  /// Gibt es, damit ein Test die Hochziffer im Text von der gleichnamigen
  /// Zeilennummer in der Quellenliste unterscheiden kann: beide zeigen
  /// buchstäblich `[1]`. Ein Schlüssel an der Hochziffer selbst ginge nicht,
  /// zwei Referenzen auf dieselbe Quelle im selben Absatz wären dann zwei
  /// Geschwister mit demselben Schlüssel.
  @visibleForTesting
  static const Key bodyKey = Key('fact-body');

  /// Der Vorlesen-Knopf unter dem Titel, `screen-fact.jsx:543-562`.
  ///
  /// Ein Schlüssel und nicht die Suche über das Zeichen: es wechselt mit dem
  /// Zustand.
  static const Key listenKey = Key('fact-listen');

  /// Mehr oder weniger anzeigen, `:610-616`.
  @visibleForTesting
  static const Key moreToggleKey = Key('fact-more-toggle');

  /// „Trotzdem lesen“ an einem geschlossenen Halt.
  @visibleForTesting
  static const Key readAnywayKey = Key('fact-read-anyway');

  /// Die Hinweiskarte des fernen Fakts, `:593-609`.
  @visibleForTesting
  static const Key teaserNoteKey = Key('fact-teaser-note');

  /// Der schwebende Knopf unten: sammeln, hinlaufen oder gesperrt, `:873-902`.
  @visibleForTesting
  static const Key collectButtonKey = Key('fact-collect');

  /// Das Blatt mit dem Lohn nach dem Sammeln.
  @visibleForTesting
  static const Key revealKey = Key('fact-reveal');

  /// Das Banner nach dem Sammeln, `:621-635`.
  @visibleForTesting
  static const Key discoveredKey = Key('fact-discovered');

  /// Der Hinweis, dass es den Fakt nur auf Deutsch gibt.
  @visibleForTesting
  static const Key onlyGermanKey = Key('fact-only-german');

  /// Das Medienbild, solange es lädt.
  @visibleForTesting
  static const Key heroImageLoadingKey = Key('fact-hero-image-loading');

  /// Welcher Fakt angezeigt wird.
  final FactId factId;

  /// Wo der Nutzer steht, oder `null`, solange es keine Ortung gibt.
  ///
  /// Hereingereicht statt selbst gelesen, siehe den Klassenkommentar. Die
  /// Akte braucht ihn nur noch für die Entfernungsangabe; ob gesammelt oder
  /// gelesen werden darf, sagt [collectGate].
  final DevicePosition? userPosition;

  /// Die Lage zum Fakt nach der Regel der Karte (`decideFactTap`), aus dem
  /// Kompositions-Adapter. Sie entscheidet über Lesen oder Anreißer und über
  /// den Knopf unten, siehe [FactCollectGate].
  final FactCollectGate collectGate;

  /// Ob der ganze Text aus jeder Entfernung zu lesen und zu hören ist.
  ///
  /// Von außen, weil die Akte ihren Schalter nicht kennt (`read-anywhere` in
  /// `app/new_features/new_features.dart`). Ab Werk aus: dann steht fern nur
  /// der erste Absatz. Am Sammeln ändert er nichts, der Knopf unten und die
  /// Rätsel folgen weiter allein [collectGate] und der Sammlung.
  final bool readableAnywhere;

  /// Was der Sammelknopf verspricht, die Regel `discover` des Servers.
  final FactCollectReward collectReward;

  /// Ob ein Sammeln jetzt keine Coins bringt, weil das Netz fehlt (P117,
  /// E-336). Dann nennt der Knopf keinen Lohn, und der Satz der Karte steht
  /// darüber.
  final bool collectWithoutCoins;

  /// Bucht das Sammeln, nur bei [FactCollectGate.collectable] erreichbar.
  ///
  /// Ein Rückruf, weil die Buchung der Karte gehört
  /// (`discovery/presentation/fact_collect_booking.dart`) und `facts` dort
  /// nicht hineinsehen darf. Danach steht der Fakt in der lokalen Sammlung,
  /// und die Akte zeigt von selbst den ganzen Text und das Banner.
  final VoidCallback onCollect;

  /// Die Rätsel zum Fakt, sichtbar erst nach dem Sammeln (J39): viele fragen
  /// genau das ab, was im Text steht, und der ist vorher auch gesperrt.
  ///
  /// Von außen, weil sie `puzzles` gehören.
  final Widget? puzzles;

  /// Der Knopf „Damals & Heute“ (F2), `null`, solange der Schalter aus ist.
  final Widget? thenAndNow;

  /// Die Ortsfragen an die KI (P130), oder `null`. Auch vor dem Sammeln und
  /// an einem archivierten Fakt: ob man fragen kann, weiß das Bauteil selbst.
  final Widget? Function(Fact fact)? placeQuestions;

  /// Melden und Blockieren unter der Geschichte (P84), oder `null`. Von
  /// außen, weil beides `moderation` gehört. Nicht an einem archivierten
  /// Fakt: der ist für niemanden mehr öffentlich.
  final Widget? Function(Fact fact)? moderation;

  /// Herz und Zahl der Kommentare gleich unter dem Text (P129), oder `null`.
  /// `onJump` springt zu [conversation].
  final Widget? Function(Fact fact, VoidCallback onJump)? reactions;

  /// Die Kommentare ganz unten (P129), oder `null`. Beide nur, wo der ganze
  /// Text offen ist: ein Kommentar kann die Pointe verraten.
  final Widget? Function(Fact fact)? conversation;

  /// „Stopp 2 von 9“ während eines Rundgangs (P125), sonst `null`.
  final String? tourNote;

  /// Ob die Akte zu bleibt, weil jemand auf einer fertigen Tour noch nicht am
  /// Halt ist (P170). Dann gibt es Bild und Kategorie, aber weder Titel noch
  /// Text, auch nicht für die Vorlesehilfe.
  final bool isSealed;

  /// „Hinlaufen“, `null`: die Seite schließen.
  final VoidCallback? onWalkThere;

  /// Was nach der Geschichte steht, „Weiter“ aus „Entdecken“ (E20). Nie unter
  /// einem geschlossenen Halt.
  final Widget? next;

  /// „Trotzdem lesen“.
  final VoidCallback? onReadAnyway;

  /// Das Bild der Stadt für eine Geschichte ohne eigenes Bild (J172), oder
  /// `null`, wenn die Stadt keines hat. Von außen, weil die Stadtbilder `city`
  /// gehören.
  final FactCityPicture? Function(Fact fact)? cityPicture;

  /// Der Knopf auf dem Nutzerfoto: melden, am eigenen entfernen (P127), oder
  /// `null`. Von außen, weil beides anderen Features gehört.
  final Widget? Function(Fact fact, String photoId)? photoReport;

  @override
  ConsumerState<FactPage> createState() => _FactPageState();
}

class _FactPageState extends ConsumerState<FactPage> {
  /// `React.useState(false)`, `:76`. Beim Öffnen ist der Text eingeklappt.
  bool _showMore = false;

  final GlobalKey _sourcesAnchor = GlobalKey();
  final GlobalKey _conversationAnchor = GlobalKey();

  /// Der Kopf, für die Fläche hinter der Uhr.
  final GlobalKey _headAnchor = GlobalKey();

  /// Wie weit gescrollt ist.
  final ValueNotifier<double> _scrolled = ValueNotifier<double>(0);

  /// Das eigene Bild und das Stadtbild, die sich nicht laden ließen. Der Kopf
  /// nimmt dann das nächste, das er hat.
  final Set<Object> _brokenPictures = <Object>{};

  /// Die Rückmeldung zum Merken, solange sie sichtbar ist.
  String? _notice;
  Timer? _noticeTimer;

  /// Ob nach dem Sammeln das Blatt mit dem Lohn steht, und mit welchem.
  ({FactCollectReward? reward})? _reveal;

  /// Zählt die Tipps auf „Merken“. Nur der letzte meldet sich zurück.
  int _saveTaps = 0;

  /// Für welchen Fakt und welche Sprache schon von selbst vorgelesen wurde.
  ///
  /// Das Gegenstück zur Abhängigkeitsliste `[fact && fact.id, lang]` der
  /// Quelle (`screen-fact.jsx:123`). Ohne das Merken läse die Seite bei jeder
  /// Meldung des Fakt-Providers erneut vor, und Riverpod meldet ihn beim
  /// Wiederholen eines Fehlschlags bis zu zehnmal.
  String? _autoSpokenFor;

  /// Das Abonnement auf den Fakt dieser Seite.
  ///
  /// **Gehalten, damit es beim Wechsel der Kennung geschlossen werden kann.**
  /// `listenManual` räumt sich beim Entsorgen des Widgets selbst auf, aber
  /// nicht dazwischen: `didUpdateWidget` legte hier bei jedem Wechsel ein
  /// weiteres an, und nach drei Fakten hingen drei Abonnements am selben
  /// Zustandsobjekt. Aufgefallen beim Nachsehen, warum eine Mutation
  /// überlebt hat.
  ProviderSubscription<AsyncValue<Fact?>>? _factSubscription;

  @override
  void initState() {
    super.initState();
    _endOtherStory();
    // **`listenManual` mit `fireImmediately` und nicht `ref.listen` im
    // `build`**, dieselbe Begründung wie in `map_page.dart` und
    // `fact_collect_overlay.dart`: `ref.listen` kennt den Schalter in
    // `flutter_riverpod 3.4.2` nicht und meldet nur Änderungen. Diese Seite
    // wird beim zweiten Besuch desselben Fakts mit einem längst geladenen
    // Provider gebaut, und dann käme nie eine Ausgabe.
    _listenToFact();
    // Die Sprache ist die zweite Abhängigkeit der Quelle. Ein Wechsel während
    // der geöffneten Akte liest neu vor, weil der Text ein anderer ist. Aber
    // nur, wenn diese Geschichte gerade läuft: die Akte bleibt im Karten-Reiter
    // offen, während jemand im Profil die Sprache wechselt.
    ref.listenManual(appLanguageProvider, (
      AppLanguage? previous,
      AppLanguage next,
    ) {
      if (ref.read(factSpeechProvider).isSpeaking(widget.factId)) {
        _maybeSpeakOnOpen();
      } else if (_autoSpokenFor != null) {
        _autoSpokenFor = '${widget.factId.value}|${next.code}';
      }
    });
  }

  @override
  void didUpdateWidget(FactPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // `React.useEffect(..., [factId])` in `:90-100` setzt `showMore` beim
    // Wechsel des Fakts zurück. Denselben Fall gibt es hier, wenn go_router
    // dieselbe Seite mit einer anderen Kennung neu baut.
    if (oldWidget.factId != widget.factId) {
      _showMore = false;
      // Sonst gilt der Vermerk des vorigen Fakts weiter, und der neue würde
      // nicht vorgelesen. Derselbe Fall, den `didUpdateWidget` für
      // `_showMore` schon abfängt: go_router baut dieselbe Seite mit einer
      // anderen Kennung neu.
      _autoSpokenFor = null;
      _endOtherStory();
      _saveTaps++;
      _noticeTimer?.cancel();
      _notice = null;
      _reveal = null;
      _brokenPictures.clear();
      _listenToFact();
    } else if (oldWidget.isSealed && !widget.isSealed) {
      // Aufgegangen: jetzt darf auch vorgelesen werden.
      _maybeSpeakOnOpen();
    }
  }

  /// Merkt den Fakt oder nimmt es zurück (P09c).
  ///
  /// Das Zeichen wechselt sofort. Der Satz dazu kommt erst, wenn es stimmt.
  Future<void> _toggleSaved(FactId factId, {required bool saved}) async {
    final String? account = ref.read(collectedFactsAccountProvider);
    final SavedFactsNotifier notifier = ref.read(
      savedFactsForAccountProvider(account).notifier,
    );
    final int tap = ++_saveTaps;
    String message = saved
        ? 'fact.savedToBookmarks'
        : 'fact.removedFromBookmarks';
    try {
      await notifier.setSaved(factId, saved: saved);
    } on SaveFactGone {
      message = 'fact.saveGone';
    } on SaveFactFailure {
      message = saved ? 'fact.saveFailed' : 'fact.unsaveFailed';
    }
    // Ein Kontowechsel dazwischen macht die Meldung gegenstandslos.
    if (!mounted ||
        tap != _saveTaps ||
        account != ref.read(collectedFactsAccountProvider)) {
      return;
    }
    _showNotice(ref.read(appStringsProvider).text(message));
  }

  /// Merkt sich ein Bild, das nicht zu laden war. Nach dem Bild, weil `Image`
  /// es mitten im Aufbau meldet.
  void _pictureBroke(Object picture) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _brokenPictures.add(picture)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    _scrolled.dispose();
    _factSubscription?.close();
    _factSubscription = null;
    // Der Vortrag läuft weiter (P131b, J15). Beendet wird er im Mini-Player.
    super.dispose();
  }

  /// Wer eine andere Geschichte öffnet, beendet die vorige, wie `stopIfOther`
  /// in `screen-fact.jsx:186-191`. Nach dem Bild, weil Riverpod im Aufbau
  /// keinen Provider ändern lässt.
  void _endOtherStory() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        reportDetached(
          ref.read(factSpeechProvider.notifier).stopUnless(widget.factId),
          origin: 'facts.speech.other_story',
        );
      }
    });
  }

  /// Meldet sich am Fakt dieser Seite an und schließt eine alte Anmeldung.
  ///
  /// Das Abonnement hängt am Familienargument `widget.factId`; bei einem
  /// Wechsel der Kennung muss es ein neues sein, und das alte gehört zu.
  void _listenToFact() {
    _factSubscription?.close();
    _factSubscription = ref.listenManual(
      factByIdProvider(widget.factId),
      (AsyncValue<Fact?>? previous, AsyncValue<Fact?> next) =>
          _maybeSpeakOnOpen(),
      fireImmediately: true,
    );
  }

  /// Liest den Fakt beim Öffnen von selbst vor, wenn der Audio-Modus an ist.
  ///
  /// `screen-fact.jsx:119-123`. Drei Bedingungen der Quelle sind übernommen
  /// (Modus an, Fakt geladen, und nicht zweimal für dasselbe), **eine
  /// bewusst nicht.**
  ///
  /// ## Die iOS-Gestensperre der Quelle wird nicht nachgebaut
  ///
  /// Dort steht davor `if (!window.__factAudioGestureOk) return;`, mit einem
  /// eigenen Kommentar als Begründung: „speechSynthesis.speak() ohne
  /// vorherige User-Geste wird auf iOS Safari stillschweigend verworfen".
  /// Deshalb hängt `audio-player.jsx:41-50` zwei globale Lauscher auf
  /// `touchend` und `click`, nur um zu wissen, ob überhaupt gesprochen werden
  /// darf.
  ///
  /// **Das ist eine Regel des Browsers und keine der Plattform.**
  /// `AVSpeechSynthesizer` auf iOS und `TextToSpeech` auf Android verlangen
  /// keine Geste. Die Sperre nachzubauen hieße, das Vorlesen beim ersten
  /// Öffnen ohne Grund ausfallen zu lassen, und genau dieses erste Öffnen ist
  /// der Fall, für den der Audio-Modus gebaut ist: wer ihn einschaltet, hat
  /// die Geste längst gemacht.
  /// ## Warum das erst nach dem Bild passiert, und das ist gemessen
  ///
  /// Riverpod verbietet, einen Provider im Lebenszyklus eines Widgets zu
  /// ändern, und nennt `initState` in seiner Fehlermeldung ausdrücklich:
  /// „Tried to modify a provider while the widget tree was building." Genau
  /// dort landet der erste Aufruf, weil `fireImmediately` den Hörer synchron
  /// in `initState` ruft. Gemessen: der Fehler geht in die abgekoppelte
  /// Arbeit, und der Vortrag bleibt aus.
  ///
  /// Der Umweg über das nächste Bild löst beides: er liegt außerhalb jeder
  /// Bauphase, und er ist derselbe Weg für den späteren Fall, in dem der Fakt
  /// erst aus dem Netz eintrifft. **Ein Bild kommt dann verlässlich**, weil
  /// diese Seite `factByIdProvider` selbst beobachtet und die Ankunft einen
  /// Neuaufbau auslöst.
  ///
  /// Zwei Anfragen im selben Bild sind harmlos: die Rückrufe laufen der Reihe
  /// nach, der erste setzt den Vermerk, der zweite sieht ihn.
  void _maybeSpeakOnOpen() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakOnOpenNow());
  }

  void _speakOnOpenNow() {
    if (!mounted || widget.isSealed) {
      return;
    }
    if (!ref.read(audioModeProvider)) {
      return;
    }
    final Fact? fact = ref.read(factByIdProvider(widget.factId)).value;
    if (fact == null) {
      return;
    }
    final AppLanguage language = ref.read(appLanguageProvider);
    final String key = '${fact.id.value}|${language.code}';
    if (_autoSpokenFor == key) {
      return;
    }
    final bool firstLook = _autoSpokenFor == null;
    _autoSpokenFor = key;
    // Wer zu seiner Geschichte zurückkommt, hört sie weiter und nicht von
    // vorn (P131b). Auch eine angehaltene bleibt angehalten.
    final FactSpeechStatus running = ref.read(factSpeechProvider);
    if (firstLook &&
        (running.isSpeaking(fact.id) || running.isPaused(fact.id))) {
      return;
    }
    _speak(fact);
  }

  /// Liest vor, was auf dem Bildschirm zu lesen ist: fern nur Titel und erster
  /// Absatz (G15), mit [FactPage.readableAnywhere] auch dort alles. Text,
  /// Sprache und Stimme wählt [FactSpeechNotifier.read].
  void _speak(Fact fact) => reportDetached(
    ref
        .read(factSpeechProvider.notifier)
        .read(
          fact,
          whole: _canReadAll(ref.read(isFactCollectedProvider(fact.id))),
        ),
    origin: 'facts.speech.speak',
  );

  /// `canReadAll` aus `screen-fact.jsx:262`: gesammelt oder vor Ort. Mit
  /// [FactPage.readableAnywhere] immer.
  bool _canReadAll(bool collected) =>
      widget.readableAnywhere || collected || widget.collectGate.onSite;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AppLanguage language = ref.watch(appLanguageProvider);
    final FactDetailPalette palette = FactDetailPalette.of(
      Theme.of(context).brightness,
    );
    final AsyncValue<Fact?> state = ref.watch(factByIdProvider(widget.factId));
    final Fact? fact = state.value;

    if (fact != null) {
      return _detail(context, fact, strings, language, palette);
    }
    if (state.isLoading) {
      return _loading(palette);
    }
    return state.hasError
        ? _loadFailed(strings, palette)
        : _notFound(strings, palette);
  }

  /// Kein Gegenstück in der Quelle: dort liegen die Fakten synchron in
  /// `window.FACTS`. Ohne Text, weil es dafür keinen Schlüssel gibt und ein
  /// erfundener nichts erklärt, was der Kreis nicht schon sagt.
  Widget _loading(FactDetailPalette palette) => ColoredBox(
    color: palette.background,
    child: const Center(child: CircularProgressIndicator()),
  );

  /// Der Fakt liegt nicht am Gerät und kam nicht vom Server (E-141).
  ///
  /// Abweichung von der Quelle: die sagt auch hier „Fakt nicht gefunden.“.
  /// Das stimmt nicht, wenn nur das Netz fehlt.
  Widget _loadFailed(AppStrings strings, FactDetailPalette palette) =>
      ColoredBox(
        color: palette.background,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                WholeWordText(
                  ref.watch(failedTextProvider('fact.loadFailed')),
                  style: FactTypography.bodyText.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  key: FactPage.retryKey,
                  label: strings.text('creator.locationRetry'),
                  onPressed: () => ref
                      .read(loadRecoveryProvider)
                      .retryNow(also: fetchedFactProvider(widget.factId)),
                ),
              ],
            ),
          ),
        ),
      );

  /// `screen-fact.jsx:125-127`: `padding: 40`, Farbe `--ink`, sonst nichts.
  ///
  /// Nur wenn der Server den Fakt wirklich nicht kennt, siehe [_loadFailed].
  ///
  /// Ohne Zurück-Knopf, wie in der Quelle. Der Nutzer sitzt trotzdem nicht
  /// fest: diese Route liegt im Karten-Zweig der Shell, die Tab-Leiste steht
  /// darüber.
  Widget _notFound(AppStrings strings, FactDetailPalette palette) => ColoredBox(
    color: palette.background,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: WholeWordText(
          strings.text('fact.notFound'),
          style: FactTypography.bodyText.copyWith(color: palette.ink),
        ),
      ),
    ),
  );

  Widget _detail(
    BuildContext context,
    Fact fact,
    AppStrings strings,
    AppLanguage language,
    FactDetailPalette palette,
  ) {
    final FactText content = fact.contentFor(
      language.code,
      fallbackLanguageCode: AppLanguage.fallback.code,
    );
    final FactCategory look = FactCategory.ofId(fact.categoryId);
    // `:457` und `:472-475`: die Liste wird bis zur höchsten Hochziffer aller
    // vier Textfelder mit Platzhaltern aufgefüllt, damit jedes `[n]` eine
    // Zeile findet. Gezählt wird über alle vier, auch über die noch
    // eingeklappten; die Quelle prüft dabei weder `showMore` noch
    // `isRealProse`.
    final List<FactSource> sources = factSourcesOf(
      content.source,
      highestReference: highestSourceReference(<String?>[
        content.body,
        content.bodyExtra,
        content.bodyBackground,
        content.bodyToday,
      ]),
      missingLabel: strings.text('fact.sourceMissing'),
    );
    final ({Widget head, bool isFlat}) head = _head(
      context,
      fact,
      content,
      look,
      palette,
      strings,
    );

    final bool collected = ref.watch(isFactCollectedProvider(fact.id));
    final double safeBottom = MediaQuery.paddingOf(context).bottom;

    return ColoredBox(
      color: palette.background,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Der Kopf reicht unter die Uhr. Unten holt sich das Blatt den
          // Freiraum der Tab-Leiste selbst.
          NotificationListener<ScrollNotification>(
            onNotification: (ScrollNotification notification) {
              if (notification.depth == 0 &&
                  notification.metrics.axis == Axis.vertical) {
                _scrolled.value = notification.metrics.pixels;
              }
              return false;
            },
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  KeyedSubtree(key: _headAnchor, child: head.head),
                  // Das Blatt liegt über dem Kopf, der unter seinen runden
                  // Ecken weitergeht: `marginTop: -40` (`:346`).
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      if (widget.isSealed)
                        _sealedSheet(
                          context,
                          fact,
                          content,
                          look,
                          palette,
                          strings,
                          language,
                          underCoin: head.isFlat,
                        )
                      else
                        _sheet(
                          context,
                          fact,
                          content,
                          look,
                          palette,
                          strings,
                          language,
                          sources,
                          collected: collected,
                          underCoin: head.isFlat,
                        ),
                      if (head.isFlat)
                        Positioned(
                          top: -FactStoryHead.coinSize / 2,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: FactHeadCoin(
                              look: look,
                              ground: palette.background,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: FactStatusCover(
              scrolled: _scrolled,
              head: _headAnchor,
              color: palette.background,
            ),
          ),
          // `(!isCollected || isHuntStop) && …`, `:875`. Die Jagdstation
          // gibt es hier nicht, also allein „nicht gesammelt“.
          if (!collected)
            Positioned(
              left: FactPage.collectButtonInset,
              right: FactPage.collectButtonInset,
              bottom: safeBottom + FactPage.collectButtonBottomGap,
              child: _collectButton(context, fact, look, palette, strings),
            ),
          if (_notice case final String notice)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 64,
              left: 20,
              right: 20,
              child: Center(child: _noticePill(notice)),
            ),
          if (_reveal case (:final FactCollectReward? reward))
            Positioned.fill(
              child: FactReveal(
                key: FactPage.revealKey,
                look: look,
                categoryName: _categoryName(fact, look, strings),
                colors: factHeroGradientOf(fact.heroColors),
                content: content,
                reward: reward,
                onClosed: () => setState(() => _reveal = null),
              ),
            ),
        ],
      ),
    );
  }

  // ── Knopf unten ────────────────────────────────────────────────────────

  /// Sammeln, hinlaufen oder gesperrt, `:873-902`, je nach
  /// [FactPage.collectGate].
  ///
  /// | Lage | Knopf |
  /// |---|---|
  /// | sammelbar | `fact.collect` mit dem Lohn des Servers |
  /// | GPS zu ungenau | gesperrt, `map.teaser.gpsTooInaccurate` |
  /// | zu schnell | gesperrt, `map.tooFast` |
  /// | zu weit | `fact.walkThere`, zurück zur Karte |
  /// | ohne Ortung | gesperrt, `fact.gpsRequired` |
  ///
  /// **Die beiden mittleren Sperren hat die Akte der PWA nicht**: dort
  /// sammelt `handleCollect` im Radius immer (`:285`). Der Server lehnt eine
  /// zu ungenaue Ortung aber ab (E2), und die Karte sperrt das Tempo (P36);
  /// ein Knopf, der hier „+50 Coins“ verspräche, buchte also nichts. Die
  /// Sätze sind die der Karte, damit beide Stellen dasselbe sagen.
  Widget _collectButton(
    BuildContext context,
    Fact fact,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    final double? distance = _distanceInMeters(fact.coordinates);
    final AppLanguage language = ref.watch(appLanguageProvider);
    switch (widget.collectGate) {
      case FactCollectGate.collectable:
        final bool plain = widget.collectWithoutCoins;
        final Widget button = ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: FactPage.collectButtonMinHeight,
          ),
          child: PrimaryButton(
            key: FactPage.collectButtonKey,
            // `fillReward(t('fact.collect'), collectCoins)`, `:244`, `:881`.
            label: plain
                ? strings.text('fact.collectPlain')
                : strings.text(
                    'fact.collect',
                    params: <String, String>{
                      'coins': '${widget.collectReward.coins}',
                      'xp': '${widget.collectReward.xp}',
                    },
                  ),
            symbol: TextSymbols.check,
            onPressed: () => _collect(fact.id),
            padding: const EdgeInsets.all(16),
            fontSize: 17,
          ),
        );
        return plain ? _withOfflineHint(button, palette, strings) : button;
      case FactCollectGate.tooFar when distance != null:
        return _walkThereButton(
          context,
          strings.text(
            'fact.walkThere',
            params: <String, String>{'dist': distanceText(distance, language)},
          ),
          look,
          palette,
        );
      case FactCollectGate.gpsTooInaccurate:
        return _lockedButton(
          strings.text('map.teaser.gpsTooInaccurate'),
          palette,
        );
      case FactCollectGate.tooFast:
        return _lockedButton(strings.text('map.tooFast'), palette);
      case FactCollectGate.tooFar:
      case FactCollectGate.noLocation:
        // „Zu weit“ ohne Entfernung kommt nur vor, wenn Ortung oder
        // Koordinate fehlen; dann ist es derselbe Fall wie ohne Ortung,
        // `distLabel == null` in `:893`.
        return _lockedButton(
          strings.text('fact.gpsRequired'),
          palette,
          symbol: AppSymbols.pin,
        );
    }
  }

  /// Sammelt und zeigt danach das Blatt mit dem Lohn (`handleCollect`).
  ///
  /// Der Lohn wird vorher gemerkt: danach ist der Fakt gesammelt, und die
  /// Route meldet ihn nicht mehr als „ohne Coins“.
  void _collect(FactId factId) {
    final FactCollectReward? reward = widget.collectWithoutCoins
        ? null
        : widget.collectReward;
    widget.onCollect();
    // Nur wenn der Fakt jetzt wirklich in der Sammlung steht.
    if (mounted && ref.read(isFactCollectedProvider(factId))) {
      setState(() => _reveal = (reward: reward));
    }
  }

  /// Der Satz der Karte über dem Sammelknopf, deckend wie [_lockedButton],
  /// weil beides über dem Text schwebt.
  Widget _withOfflineHint(
    Widget button,
    FactDetailPalette palette,
    AppStrings strings,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: <Widget>[
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: palette == FactDetailPalette.light
              ? const Color(0xFFECE5D8)
              : const Color(0xFF2B251E),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          boxShadow: const <BoxShadow>[_collectButtonShadow],
        ),
        child: WholeWordText(
          strings.text('collect.offlineHint'),
          textAlign: TextAlign.center,
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            height: 1.4,
            color: palette.ink2,
          ),
        ),
      ),
      button,
    ],
  );

  /// „Noch {dist} · Hinlaufen“, `:883-892`.
  ///
  /// Die Quelle schließt die Akte und zentriert die Karte auf den Fakt
  /// (`handleWalkThere`, `:267-270`, Ereignis `fact-focus`). Liegt die Karte
  /// darunter, reicht das Schließen. Kommt die Akte von woanders, sagt
  /// [FactPage.onWalkThere], wie es zur Karte geht.
  Widget _walkThereButton(
    BuildContext context,
    String label,
    FactCategory look,
    FactDetailPalette palette,
  ) {
    final bool light = palette == FactDetailPalette.light;
    return Semantics(
      button: true,
      container: true,
      child: TapArea(
        key: FactPage.collectButtonKey,
        behavior: HitTestBehavior.opaque,
        onTap: widget.onWalkThere ?? () => context.pop(),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: FactPage.collectButtonMinHeight,
          ),
          padding: const EdgeInsets.all(16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // Deckend, `:887-888`: sonst schimmert der Text durch.
            color: light ? const Color(0xFFFFFFFF) : const Color(0xFF2B251E),
            border: Border.fromBorderSide(
              BorderSide(color: look.color, width: 2),
            ),
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            boxShadow: const <BoxShadow>[_collectButtonShadow],
          ),
          child: WholeWordText(
            label,
            textAlign: TextAlign.center,
            style: FactTypography.emphasis.copyWith(
              fontSize: 16,
              color: palette.ink,
            ),
          ),
        ),
      ),
    );
  }

  /// Der gesperrte Knopf, `:893-900`: deckend, ohne Rand, Text in `ink2`.
  Widget _lockedButton(
    String label,
    FactDetailPalette palette, {
    AppSymbol? symbol,
  }) {
    final bool light = palette == FactDetailPalette.light;
    final TextStyle style = FactTypography.heading.copyWith(
      fontSize: 15,
      color: palette.ink2,
    );
    return Semantics(
      key: FactPage.collectButtonKey,
      button: true,
      enabled: false,
      container: true,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: FactPage.collectButtonMinHeight,
        ),
        padding: const EdgeInsets.all(16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          // `#ECE5D8` hell, `#2B251E` dunkel, seit `12f154f` deckend.
          color: light ? const Color(0xFFECE5D8) : const Color(0xFF2B251E),
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          boxShadow: const <BoxShadow>[_collectButtonShadow],
        ),
        child: symbol == null
            ? WholeWordText(label, textAlign: TextAlign.center, style: style)
            : SymbolText(
                label,
                symbol: symbol,
                textAlign: TextAlign.center,
                style: style,
              ),
      ),
    );
  }

  /// `0 4px 16px rgba(0,0,0,0.18)` beider schwebender Knöpfe, `:890`,
  /// `:897`. 0.18 * 255 = 45,9.
  static const BoxShadow _collectButtonShadow = BoxShadow(
    color: Color(0x2E000000),
    offset: Offset(0, 4),
    blurRadius: 16,
  );

  // ── Kopf ───────────────────────────────────────────────────────────────

  /// Das eigene Bild, sonst das der Stadt, sonst ein Farbband (J172). Über den
  /// beiden letzten liegt ein freigegebenes Nutzerfoto, wenn es eines gibt.
  ({Widget head, bool isFlat}) _head(
    BuildContext context,
    Fact fact,
    FactText content,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    final String? own = fact.media?.previewUrl;
    if (own != null && !_brokenPictures.contains(own)) {
      return (
        head: _ownHead(context, fact, content, own, look, palette, strings),
        isFlat: false,
      );
    }
    final String place = widget.isSealed ? '' : (content.place ?? '').trim();
    final List<Widget> buttons = _headButtons(context, fact, content, strings);
    final FactHeadPhoto? photo = _headPhoto(fact, strings);
    final FactCityPicture? city = widget.cityPicture?.call(fact);
    if (city != null && !_brokenPictures.contains(city.image)) {
      return (
        head: FactCityHead(
          key: FactPage.heroKey,
          picture: city,
          place: place,
          captionLabel: strings.text(
            'fact.head.pictureLabel',
            params: <String, String>{'what': city.caption},
          ),
          crop: cityPictureCropOf(fact.id.value),
          ground: factHeroGradientOf(fact.heroColors),
          onBroken: () => _pictureBroke(city.image),
          onOpenLink: ref.watch(linkOpenerProvider).open,
          buttons: buttons,
          photo: photo,
        ),
        isFlat: false,
      );
    }
    return (
      head: FactFlatHead(
        key: FactPage.heroKey,
        look: look,
        place: place,
        buttons: buttons,
        photo: photo,
      ),
      isFlat: true,
    );
  }

  /// Das Nutzerfoto (P127, F14), `null` wenn es hier keines geben kann. Dann
  /// geht auch keine Anfrage hinaus.
  FactHeadPhoto? _headPhoto(Fact fact, AppStrings strings) {
    if (widget.isSealed ||
        !fact.isUserCreated ||
        fact.isArchived ||
        !ref.watch(userPhotosAreOnProvider)) {
      return null;
    }
    final ShownUserPhoto? shown = ref.watch(shownUserPhotoProvider(fact.id));
    // Bis das Foto da ist, hält der Name an der Geschichte den Platz. Zu sehen
    // ist nur einer, den der Server zum Foto nennt.
    final String? name = shown == null
        ? fact.authorName
        : shown.photo.authorName;
    final String line = name == null
        ? strings.text('fact.head.communityPhoto')
        : strings.text(
            'fact.head.photoBy',
            params: <String, String>{'name': name},
          );
    if (shown == null) {
      return FactHeadPhoto(line: line);
    }
    final String? seen = shown.photo.altTextIn(
      strings.language.code,
      fallback: AppLanguage.de.code,
    );
    return FactHeadPhoto(
      image: shown.image,
      line: line,
      label: seen == null ? line : '$line. $seen',
      report: widget.photoReport?.call(fact, shown.photo.id),
    );
  }

  /// Zurück, Merken und Teilen, auf jedem Kopf an derselben Stelle.
  ///
  /// P96: ein archivierter Fakt lässt sich nicht mehr merken
  /// (`set_saved(true)` lehnt ab) und nicht teilen: der Link führte auf eine
  /// Seite, die außer dem Sammler niemand öffnen kann. Ein schon gemerkter
  /// behält das Lesezeichen, damit es sich entfernen lässt.
  List<Widget> _headButtons(
    BuildContext context,
    Fact fact,
    FactText content,
    AppStrings strings,
  ) => <Widget>[
    _navigationRow(context, strings),
    // Ein geschlossener Halt wird weder gemerkt noch geteilt: beides nennt
    // den Titel.
    if (!widget.isSealed) ...<Widget>[
      ?_saveButton(fact, strings),
      if (!fact.isArchived) _shareButton(fact.id, content.title, strings),
    ],
  ];

  /// Der Kopf mit dem eigenen Bild. Er steht 40 Pixel unter das Blatt hinein,
  /// `marginTop: -40` (`:346`).
  Widget _ownHead(
    BuildContext context,
    Fact fact,
    FactText content,
    String imageUrl,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    final FactMedia media = fact.media!;
    final PictureCredit? credit = factPictureCreditOf(media, strings);
    // Beschreibung und Unterschrift in der Sprache der App (E-542).
    final PlacePictureText described = media.textFor(
      strings.language.code,
      fallbackLanguageCode: AppLanguage.fallback.code,
    );
    final String? altText = widget.isSealed ? null : described.altText;
    // `min(50dvh, 480px)` mit `minHeight: 280`, gezählt ab dem oberen
    // Bildschirmrand.
    final double height = math.max(
      math.min(
        MediaQuery.sizeOf(context).height * FactPage.heroHeightFraction,
        FactPage.heroMaxHeight,
      ),
      FactPage.heroMinHeight,
    );
    return SizedBox(
      height: height - FactPage.sheetOverlap,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: height,
        maxHeight: height,
        child: ClipRect(
          key: FactPage.heroKey,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              FactHeroBackdrop(
                colors: factHeroGradientOf(fact.heroColors),
                tint: look.color,
                palette: palette,
                height: height,
                // Ein eigener Knoten: sonst liest der Vorleser die Beschreibung
                // mit der Bildzeile in einem Satz.
                image: Semantics(
                  container: altText != null,
                  image: altText != null,
                  label: altText,
                  child: Image.network(
                    imageUrl,
                    key: FactPage.heroImageKey,
                    excludeFromSemantics: true,
                    fit: BoxFit.cover,
                    // `objectPosition: 'center 25%'`, `:276`. In
                    // Alignment-Einheiten ist 25 Prozent von oben
                    // `2 * 0.25 - 1 = -0.5`.
                    alignment: const Alignment(0, -0.5),
                    // `loading="lazy"` ohne Platzhalter (`:405`): bis das erste
                    // Bild da ist, sieht man den Verlauf darunter. Ein eigener
                    // Schlüssel macht den Zustand prüfbar, ohne etwas zu zeigen.
                    frameBuilder:
                        (
                          BuildContext context,
                          Widget child,
                          int? frame,
                          bool wasSynchronouslyLoaded,
                        ) => wasSynchronouslyLoaded || frame != null
                        ? child
                        : const SizedBox.shrink(
                            key: FactPage.heroImageLoadingKey,
                          ),
                    errorBuilder: (_, _, _) {
                      _pictureBroke(imageUrl);
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              if (!widget.isSealed) ?_heroCaption(content, described.caption),
              if (credit != null) _heroCredit(credit),
              ..._headButtons(context, fact, content, strings),
            ],
          ),
        ),
      ),
    );
  }

  /// Die Bildzeile, `:414-426`, oder `null`, wenn sie nichts zu sagen hat.
  Widget? _heroCaption(FactText content, String? pictureCaption) {
    // Die Bildbeschreibung, sonst die Bildunterschrift ohne die Klammern der
    // Pipeline („[ Ort ]“), bei mehr als 60 Zeichen mit Auslassungszeichen.
    // Der Ort steht in der Pille im Blatt und nicht noch einmal hier (J172).
    // Die Quelle setzt „Historisches Foto“ unter jedes Bild ohne Unterschrift;
    // ob es eines ist, sagt der Server nicht (N7).
    final String described = (pictureCaption ?? '').trim();
    final String caption = described.isNotEmpty
        ? described
        : (content.caption ?? '').replaceAll(_pipelineBrackets, '').trim();
    if (caption.isEmpty ||
        caption.toLowerCase() == (content.place ?? '').trim().toLowerCase()) {
      return null;
    }
    final String text = caption.length > 60
        ? '[ ${caption.substring(0, 60)}… ]'
        : '[ $caption ]';

    const EdgeInsets pad = FactPage.heroCaptionScrimPadding;
    return Positioned(
      bottom: FactPage.heroCaptionBottom - pad.bottom,
      left: FactPage.heroCaptionInset - pad.left,
      right: FactPage.heroCaptionRightWithImage - pad.right,
      // Die Unterlage reicht nur so weit wie die Schrift, nicht über die
      // ganze Breite.
      child: Align(
        alignment: Alignment.centerLeft,
        child: DecoratedBox(
          key: FactPage.heroCaptionScrimKey,
          decoration: const BoxDecoration(
            color: FactPage.heroCaptionScrim,
            borderRadius: BorderRadius.all(Radius.circular(3)),
          ),
          child: Padding(
            padding: pad,
            child: Text(
              // `textTransform: 'uppercase'`, `:286`.
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FactTypography.mono.copyWith(
                // Die Quelle: 9 Pixel. Nichts unter 11 (P123).
                fontSize: 11,
                // Die Quelle: `rgba(255,255,255,0.4)`, 2,2 : 1. Deckend
                // weiß mit Schatten auf der Unterlage (J47, P58).
                color: const Color(0xFFFFFFFF),
                letterSpacing: 0.2,
                shadows: const <Shadow>[
                  Shadow(color: Color(0x80000000), blurRadius: 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Urheber und Lizenz als Schild, ein Tipp öffnet den ganzen Nachweis (F1).
  ///
  /// Die Quelle schreibt „© Wikimedia“ und lässt die Lizenz weg (E-410).
  /// Das Schild bringt acht Pixel Tippfläche rundum mit, der Abstand gleicht
  /// sie aus. Es steht auf der Höhe der Bildunterschrift.
  Widget _heroCredit(PictureCredit credit) => Positioned(
    bottom:
        FactPage.heroCaptionBottom -
        FactPage.heroCaptionScrimPadding.bottom -
        8,
    right:
        FactPage.heroCaptionInset - FactPage.heroCaptionScrimPadding.right - 8,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: FactPage.heroAttributionMaxWidth + 16,
      ),
      child: PictureCreditBadge(
        credit: credit,
        maxLines: 2,
        onOpenLink: ref.watch(linkOpenerProvider).open,
      ),
    ),
  );

  Widget _noticePill(String text) => Semantics(
    liveRegion: true,
    child: Container(
      key: FactPage.noticeKey,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        // `rgba(20,8,6,0.92)`.
        color: const Color(0xEB140806),
        borderRadius: BorderRadius.circular(22),
      ),
      child: WholeWordText(
        text,
        textAlign: TextAlign.center,
        style: FactTypography.heading.copyWith(
          fontSize: 13,
          color: const Color(0xFFFDF5E8),
        ),
      ),
    ),
  );

  /// Die Oberkante der Knöpfe samt Tipp-Rand, unter Uhr und Akku.
  static double _buttonTop(BuildContext context) =>
      MediaQuery.paddingOf(context).top +
      FactPage.navigationRowTop -
      FactPage.tapInset;

  /// Das Lesezeichen oben rechts, `screen-fact.jsx` am Stand `e24d67d`.
  ///
  /// `null` bei einem archivierten Fakt, der nicht gemerkt ist (P96).
  Widget? _saveButton(Fact fact, AppStrings strings) {
    final FactId factId = fact.id;
    final bool isSaved = ref.watch(
      savedFactsProvider.select((List<FactId> ids) => ids.contains(factId)),
    );
    if (fact.isArchived && !isSaved) {
      return null;
    }
    return Positioned(
      top: _buttonTop(context),
      // Links neben Teilen, `gap: 8`.
      right:
          FactPage.navigationRowInset -
          FactPage.tapInset +
          FactPage.backButtonSize +
          FactPage.navigationGap,
      child: Semantics(
        container: true,
        button: true,
        label: strings.text(isSaved ? 'fact.unsaveAria' : 'fact.saveAria'),
        child: TapArea(
          behavior: HitTestBehavior.opaque,
          onTap: () => reportDetached(
            _toggleSaved(factId, saved: !isSaved),
            origin: 'facts.save',
          ),
          child: Padding(
            padding: const EdgeInsets.all(FactPage.tapInset),
            child: Container(
              key: FactPage.saveButtonKey,
              width: FactPage.backButtonSize,
              height: FactPage.backButtonSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                // Die Quelle: gemerkt `rgba(232,56,13,0.55)`. Deckend, damit
                // das Zeichen auch vor hellem Himmel zu sehen ist.
                color: isSaved
                    ? const Color(0xFFE8380D)
                    : FactStoryHead.buttonGround,
                borderRadius: BorderRadius.circular(FactPage.backButtonRadius),
                border: Border.all(
                  color: isSaved
                      ? const Color(0xB3E8380D)
                      : const Color(0x33FFFFFF),
                ),
              ),
              child: SvgPicture.string(
                '<svg width="20" height="20" viewBox="0 0 24 24" '
                'fill="${isSaved ? '#fff' : 'none'}">'
                '<path d="M6 3h12v18l-6-4.5L6 21z" stroke="#fff" '
                'stroke-width="2" stroke-linejoin="round"/></svg>',
                width: 20,
                height: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Teilen ganz rechts, `screen-fact.jsx:452-455` (P94).
  Widget _shareButton(FactId factId, String? title, AppStrings strings) {
    return Positioned(
      top: _buttonTop(context),
      right: FactPage.navigationRowInset - FactPage.tapInset,
      child: Semantics(
        container: true,
        button: true,
        label: strings.text('fact.shareAria'),
        child: Builder(
          builder: (BuildContext context) => TapArea(
            behavior: HitTestBehavior.opaque,
            onTap: () => reportDetached(
              _share(factId, title, _buttonRect(context)),
              origin: 'facts.share',
            ),
            child: Padding(
              padding: const EdgeInsets.all(FactPage.tapInset),
              child: Container(
                key: FactPage.shareButtonKey,
                width: FactPage.backButtonSize,
                height: FactPage.backButtonSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: FactStoryHead.buttonGround,
                  borderRadius: BorderRadius.circular(
                    FactPage.backButtonRadius,
                  ),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                // Das Zeichen der Quelle: Pfeil nach oben aus einer Schale.
                child: SvgPicture.string(
                  '<svg width="20" height="20" viewBox="0 0 24 24" '
                  'fill="none" stroke="#fff" stroke-width="2" '
                  'stroke-linecap="round" stroke-linejoin="round">'
                  '<path d="M12 3v12"/><path d="M7 8l5-5 5 5"/>'
                  '<path d="M5 13v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6"/>'
                  '</svg>',
                  width: 20,
                  height: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Der Markenname, in keiner Sprache übersetzt.
  static const String _brand = 'FACT';

  /// Der sichtbare Knopf in globalen Koordinaten, ohne den Tipp-Rand. Daran
  /// hängt das iPad das Teilen-Menü auf.
  static Rect? _buttonRect(BuildContext context) {
    final RenderObject? box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) {
      return null;
    }
    return (box.localToGlobal(Offset.zero) & box.size).deflate(
      FactPage.tapInset,
    );
  }

  /// Teilt Titel und Link (P94). Ging das Menü auf, sagt die Akte nichts;
  /// sonst sagt sie, dass der Link kopiert ist, oder zeigt ihn selbst.
  ///
  /// Ohne Titel (die Spalte ist nullbar) steht nur der Markenname vor dem
  /// Link, statt „FACT · “ mit nichts dahinter.
  Future<void> _share(FactId factId, String? title, Rect? origin) async {
    final AppStrings strings = ref.read(appStringsProvider);
    final Uri link = factShareUri(factId.value);
    final String shownTitle = title?.trim() ?? '';
    final ShareOutcome outcome = await ref
        .read(linkSharerProvider)
        .share(
          ShareMessage(
            text: shownTitle.isEmpty
                ? _brand
                : strings.text(
                    'fact.shareText',
                    params: <String, String>{'title': shownTitle},
                  ),
            link: link,
            origin: origin,
          ),
        );
    if (!mounted) {
      return;
    }
    switch (outcome) {
      case ShareOutcome.opened:
        return;
      case ShareOutcome.copied:
        _showNotice(strings.text('fact.linkCopied'));
      case ShareOutcome.failed:
        _showNotice(link.toString());
    }
  }

  void _showNotice(String text) {
    _noticeTimer?.cancel();
    setState(() => _notice = text);
    _noticeTimer = Timer(FactPage.noticeDuration, () {
      if (mounted) {
        setState(() => _notice = null);
      }
    });
  }

  /// `:302-326`, nur der linke Knopf. Rechts stehen [_saveButton] und
  /// [_shareButton].
  Widget _navigationRow(BuildContext context, AppStrings strings) {
    return Positioned(
      top: _buttonTop(context),
      left: FactPage.navigationRowInset - FactPage.tapInset,
      child: Semantics(
        container: true,
        button: true,
        label: strings.text('fact.back'),
        child: TapArea(
          behavior: HitTestBehavior.opaque,
          // `context.pop()` und nicht `Navigator.pop`: ADR-004, Navigation
          // läuft über go_router.
          onTap: context.pop,
          child: Padding(
            padding: const EdgeInsets.all(FactPage.tapInset),
            child: Container(
              key: FactPage.backButtonKey,
              width: FactPage.backButtonSize,
              height: FactPage.backButtonSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                // Rand `rgba(255,255,255,0.2)`, wie rechts.
                color: FactStoryHead.buttonGround,
                borderRadius: BorderRadius.circular(FactPage.backButtonRadius),
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: SvgPicture.string(
                '<svg width="22" height="22" viewBox="0 0 24 24" fill="none">'
                '<path d="M15 6l-6 6 6 6" stroke="#fff" stroke-width="2.2" '
                'stroke-linecap="round"/></svg>',
                width: FactPage.chevronSize,
                height: FactPage.chevronSize,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Inhaltsblatt ───────────────────────────────────────────────────────

  Widget _sheet(
    BuildContext context,
    Fact fact,
    FactText content,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language,
    List<FactSource> sources, {
    required bool collected,
    required bool underCoin,
  }) {
    final bool canReadAll = _canReadAll(collected);
    final Widget? pills = _pills(fact, content, palette, strings, language);
    return DecoratedBox(
      key: FactPage.sheetKey,
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(FactPage.sheetCornerRadius),
        ),
      ),
      child: _withNext(
        // Die Tab-Leiste schwebt über dem Inhalt; `Scaffold.extendBody`
        // meldet ihre Höhe als unteres `MediaQuery`-Padding
        // (`app/shell/app_shell.dart`). Ein eigenes `padding` hebelt das aus,
        // wenn es die Zahl nicht dazurechnet.
        bottom:
            (collected
                ? FactPage.sheetBottomPadding
                : FactPage.sheetBottomPaddingWithButton) +
            MediaQuery.paddingOf(context).bottom,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (underCoin)
              const SizedBox(height: FactStoryHead.coinSize / 2 + 6)
            else
              FactPullHandle(palette: palette),
            FactCategoryChip(
              look: look,
              palette: palette,
              label: _categoryName(fact, look, strings),
            ),
            if (widget.tourNote case final String note) ...<Widget>[
              const SizedBox(height: 8),
              FactTourNote(note),
            ],
            if (fact.isArchived) ...<Widget>[
              const SizedBox(height: 10),
              _archivedNote(palette, strings),
            ],
            const SizedBox(height: 12),
            FactTitle(content.title ?? '', palette: palette),
            if (fact.authorName case final String name)
              FactAuthorLine(
                strings.text(
                  'fact.toldBy',
                  params: <String, String>{'name': name},
                ),
                palette: palette,
              ),
            if (language != AppLanguage.fallback &&
                (fact.translations[language.code]?.title ?? '')
                    .trim()
                    .isEmpty) ...<Widget>[
              const SizedBox(height: 8),
              _onlyGermanNote(palette, strings),
            ],
            const SizedBox(height: 12),
            _listenButton(fact, look, palette, strings, language),
            // `marginBottom: 14` am Knopf, `:553`.
            const SizedBox(height: 14),
            if (pills != null) ...<Widget>[pills, const SizedBox(height: 16)],
            Column(
              key: FactPage.bodyKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _body(
                fact,
                content,
                look,
                palette,
                strings,
                language,
                sources.length,
                canReadAll: canReadAll,
                isAway: !collected && !widget.collectGate.onSite,
              ),
            ),
            if (collected) _inTravelBookLine(palette, strings),
            if (canReadAll)
              ?widget.reactions?.call(
                fact,
                () => _jumpTo(_conversationAnchor, alignment: 0.15),
              ),
            if (collected) ?widget.puzzles,
            if (sources.isNotEmpty)
              FactSourcesCard(
                key: FactPage.sourcesKey,
                anchor: _sourcesAnchor,
                heading: strings.text('fact.sources'),
                sources: sources,
                palette: palette,
              )
            else
              const SizedBox.shrink(),
            if (collected) ?widget.thenAndNow,
            ?widget.placeQuestions?.call(fact),
            if (!fact.isArchived) ?widget.moderation?.call(fact),
            if (canReadAll)
              if (widget.conversation?.call(fact) case final Widget talk)
                KeyedSubtree(key: _conversationAnchor, child: talk),
          ],
        ),
      ),
    );
  }

  /// Der Inhalt des Blatts, darunter [FactPage.next]. Der untere Abstand hält
  /// den schwebenden Knopf frei und steht deshalb ganz am Ende.
  Widget _withNext({required double bottom, required Widget child}) {
    final Widget? next = widget.next;
    final Widget body = Padding(
      padding: FactPage.sheetPadding.copyWith(
        bottom: next == null ? bottom : 0,
      ),
      child: child,
    );
    return next == null
        ? body
        : Padding(
            padding: EdgeInsets.only(bottom: bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[body, next],
            ),
          );
  }

  /// Die geschlossene Akte (P170): Kategorie, Nummer, der Satz und
  /// „Trotzdem lesen“.
  Widget _sealedSheet(
    BuildContext context,
    Fact fact,
    FactText content,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language, {
    required bool underCoin,
  }) {
    final Widget? pills = _pills(fact, content, palette, strings, language);
    return DecoratedBox(
      key: FactPage.sheetKey,
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(FactPage.sheetCornerRadius),
        ),
      ),
      child: Padding(
        padding: FactPage.sheetPadding.copyWith(
          bottom:
              FactPage.sheetBottomPaddingWithButton +
              MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (underCoin)
              const SizedBox(height: FactStoryHead.coinSize / 2 + 6)
            else
              FactPullHandle(palette: palette),
            FactCategoryChip(
              look: look,
              palette: palette,
              label: _categoryName(fact, look, strings),
            ),
            if (widget.tourNote case final String note) ...<Widget>[
              const SizedBox(height: 8),
              FactTourNote(note),
            ],
            const SizedBox(height: 12),
            WholeWordText(
              strings.text('walk.sealed'),
              style: FactTypography.emphasis.copyWith(
                fontSize: 20,
                height: 1.3,
                color: palette.ink,
              ),
            ),
            const SizedBox(height: 14),
            if (pills != null) ...<Widget>[pills, const SizedBox(height: 14)],
            OutlinedButton(
              key: FactPage.readAnywayKey,
              onPressed: widget.onReadAnyway,
              style: OutlinedButton.styleFrom(
                foregroundColor: palette.ink,
                minimumSize: const Size(48, 48),
                side: BorderSide(color: palette.border, width: 1.5),
                textStyle: FactTypography.heading.copyWith(fontSize: 15),
              ),
              child: Text(
                strings.text('walk.readAnyway'),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Ein Satz unter der Aktenzeile, dass dieser Fakt archiviert ist (P96, J79).
  ///
  /// Kein Gegenstück in der PWA, die kennt kein Archiv. Er erklärt, warum
  /// Teilen und Merken fehlen und der Ort nicht mehr auf der Karte steht.
  /// Wortlaut vorläufig, offen in J79.
  Widget _archivedNote(FactDetailPalette palette, AppStrings strings) =>
      WholeWordText(
        strings.text('fact.archivedNote'),
        key: FactPage.archivedNoteKey,
        style: FactTypography.bodyText.copyWith(
          fontSize: 13,
          height: 1.4,
          color: palette.ink2,
        ),
      );

  /// `:353-369`.
  /// Der Name der Kategorie, bei einer unbekannten der vom Server.
  static String _categoryName(
    Fact fact,
    FactCategory look,
    AppStrings strings,
  ) =>
      unlistedCategoryLabel(
        fact,
        languageCode: strings.language.code,
        fallbackLanguageCode: AppLanguage.fallback.code,
      ) ??
      strings.text(look.nameKey);

  /// „Nur auf Deutsch verfügbar“ unter dem Titel, wenn der Fakt keine Fassung
  /// in der Sprache der App hat (G14).
  Widget _onlyGermanNote(FactDetailPalette palette, AppStrings strings) =>
      Container(
        key: FactPage.onlyGermanKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: palette.card,
          border: Border.fromBorderSide(BorderSide(color: palette.border)),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: Text(
          strings.text('fact.onlyGerman'),
          style: FactTypography.bodyEmphasis.copyWith(
            fontSize: 13,
            color: palette.ink2,
          ),
        ),
      );

  /// Der Vorlesen-Knopf, `:543-562`: beschriftet, unter dem Titel.
  ///
  /// ## Immer sichtbar
  ///
  /// Die PWA zeigt den Knopf immer, und ein versteckter Knopf nähme genau
  /// den Nutzern die Akte, für die der Audio-Modus gebaut ist
  /// (`audio.dialog.body`). Stimme und Sprache wählt [_speak] (P39).
  ///
  /// ## Drei Zweige, und der Vergleich läuft über die Kennung
  ///
  /// Anhalten, fortsetzen oder von vorn, genau wie in `:545-548`. Die
  /// Quelle vergleicht dabei die Kennung als Zeichenkette (`:237`), hier
  /// vergleicht `FactSpeechStatus` die `FactId`.
  ///
  /// Fern liest er nur den Anfang, siehe [_speak].
  Widget _listenButton(
    Fact fact,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language,
  ) {
    final FactSpeechStatus speech = ref.watch(factSpeechProvider);
    final bool showPause = speech.isSpeaking(fact.id);
    final bool showResume = !showPause && speech.isPaused(fact.id);
    final String label = strings.text(
      showPause
          ? 'audio.listenPause'
          : showResume
          ? 'audio.listenResume'
          : 'audio.listen',
    );
    // `aria-label`, `:550`: im Ruhezustand die längere Ansage.
    final String semanticLabel = strings.text(
      showPause
          ? 'audio.listenPause'
          : showResume
          ? 'audio.listenResume'
          : 'audio.listenAria',
    );
    // Weiß auf der reinen Kategoriefarbe reicht nicht, bei Mythen 4,0 : 1.
    // Abgedunkelt wird nur so weit wie nötig (E-617).
    final Color active = readableInkOn(
      look.color,
      grounds: const <Color>[Color(0xFFFFFFFF)],
    );
    final Color foreground = showPause ? const Color(0xFFFFFFFF) : palette.ink;
    void onTap() {
      final FactSpeechNotifier notifier = ref.read(factSpeechProvider.notifier);
      if (showPause) {
        reportDetached(notifier.pause(), origin: 'facts.speech.pause');
        return;
      }
      if (showResume) {
        reportDetached(notifier.resume(), origin: 'facts.speech.resume');
        return;
      }
      _speak(fact);
    }

    return Semantics(
      button: true,
      container: true,
      onTap: onTap,
      label: semanticLabel,
      excludeSemantics: true,
      child: TapArea(
        key: FactPage.listenKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: FactPage.minTapHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            // `showPause ? cat.color : card2`, `:554-556`.
            color: showPause ? active : palette.card,
            border: Border.fromBorderSide(
              BorderSide(
                color: showPause ? active : palette.border,
                width: 1.5,
              ),
            ),
            borderRadius: const BorderRadius.all(Radius.circular(999)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showPause)
                SymbolIcon(
                  PlaySymbols.pause,
                  size: _symbolSize(20, atMost: 40),
                  colors: SymbolColors.ink(foreground),
                )
              else
                TonedSymbol(
                  AppSymbols.headphones,
                  size: _symbolSize(24, atMost: 44),
                ),
              // `gap: 8`, `:552`.
              const SizedBox(width: 8),
              Flexible(
                child: WholeWordText(
                  label,
                  style: FactTypography.heading.copyWith(
                    fontSize: 15,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// So groß wie [atOne] bei normaler Schrift. Es wächst mit, lässt dem Text
  /// daneben aber den Platz.
  double _symbolSize(double atOne, {required double atMost}) =>
      math.min(MediaQuery.textScalerOf(context).scale(atOne), atMost);

  /// `:564-579`, die Pillen unter dem Vorlesen-Knopf, oder `null`, wenn es
  /// keine gibt.
  Widget? _pills(
    Fact fact,
    FactText content,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language,
  ) {
    // Ohne eigenes Bild steht der Ort schon im Kopf (J172).
    final String? own = fact.media?.previewUrl;
    final String place =
        widget.isSealed || own == null || _brokenPictures.contains(own)
        ? ''
        : (content.place ?? '').trim();
    final double? distance = _distanceInMeters(fact.coordinates);
    final List<Widget> pills = <Widget>[
      // `factField(fact, 'ort', lang) || 'Passau'` im alten Stand. Der
      // Ersatzwert ist **nicht** übernommen, und die Quelle hat ihn im
      // Oktober selbst gestrichen. Ohne Ort entfällt die Pille.
      if (place.isNotEmpty) _pill(AppSymbols.pin, place, palette),
      // `distLabel + ' ' + t('fact.away')`, `:569`, nur mit Ortung. Bis P38
      // stand ohne Ortung hier `fact.gpsRequired`; den Satz sagt seit
      // Oktober der gesperrte Knopf unten, und nur, solange es etwas zu
      // sammeln gibt.
      if (distance != null)
        _pill(
          AppSymbols.route,
          // Genauer ist keine Ortung, und „0 m entfernt“ sagt niemand (E-560).
          distance < 10
              ? strings.text('map.cities.here')
              : '${distanceText(distance, language)} '
                    '${strings.text('fact.away')}',
          palette,
        ),
    ];
    if (pills.isEmpty) {
      return null;
    }
    return Wrap(spacing: 8, runSpacing: 8, children: pills);
  }

  Widget _pill(AppSymbol symbol, String text, FactDetailPalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border.fromBorderSide(BorderSide(color: palette.border)),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: SymbolText(
        text,
        symbol: symbol,
        style: FactTypography.bodyText.copyWith(
          fontSize: 13,
          color: palette.ink2,
        ),
      ),
    );
  }

  /// Wie weit der Nutzer von [coordinates] entfernt ist, `:143-151`.
  ///
  /// `null` heißt: es fehlt die Ortung oder die Koordinate des Fakts. Die
  /// Quelle prüft beides einzeln, weil ohne die Prüfung `NaNm` in der Pille
  /// stand (`:140-142`).
  ///
  /// Gerechnet wird mit `MapPosition.distanceInMetersTo`, also der Haversine
  /// aus `map/domain`. Dass die Nutzerposition dafür kurz in die Kartensprache
  /// übersetzt wird, ist derselbe Weg wie in `discovery`; sie verlässt diese
  /// Methode nicht, der Karten-Host bekommt sie nie zu sehen (E-07).
  double? _distanceInMeters(FactCoordinates? coordinates) {
    final DevicePosition? fix = widget.userPosition;
    if (fix == null || coordinates == null) {
      return null;
    }
    final MapPosition user = MapPosition(
      latitude: fix.latitude,
      longitude: fix.longitude,
    );
    return user.distanceInMetersTo(
      MapPosition(
        latitude: coordinates.latitude,
        longitude: coordinates.longitude,
      ),
    );
  }

  /// `:581-619`: der erste Absatz, dann je nach Lage die Hinweiskarte des
  /// fernen Fakts oder der Knopf für die weiteren Absätze.
  ///
  /// **Fern zeigt nur den ersten Absatz** (`canReadAll`, `:262`). Die
  /// weiteren drei kommen weder als Text noch als Knopf in den Baum; ein
  /// eingeklappter, aber vorhandener Absatz wäre für einen Bildschirmleser
  /// trotzdem lesbar.
  ///
  /// **Mit [FactPage.readableAnywhere] steht auch fern alles da.** Dann
  /// ([isAway], weder gesammelt noch vor Ort) folgt unter dem Text dieselbe
  /// Hinweiskarte mit `fact.teaserCollect`: der Satz zum Rest stimmte nicht
  /// mehr, der zum Sammeln und die Entfernung stimmen weiter.
  List<Widget> _body(
    Fact fact,
    FactText content,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language,
    int sourceCount, {
    required bool canReadAll,
    required bool isAway,
  }) {
    // `['text2', 'text3', 'text4'].filter(isRealProse)`, `:586-588`: seit
    // Oktober zählen `text3` und `text4` auch dann, wenn `text2` fehlt oder
    // nur ein Emotion-Tag ist.
    final List<String> more = <String>[
      for (final String? part in <String?>[
        content.bodyExtra,
        content.bodyBackground,
        content.bodyToday,
      ])
        if (part != null && isRealProse(part)) part,
    ];
    final List<Widget> widgets = <Widget>[
      _paragraph(content.body, palette, sourceCount),
    ];
    if (!canReadAll) {
      widgets.add(
        _teaserNote(
          fact,
          look,
          palette,
          strings,
          language,
          hasMore: more.isNotEmpty,
        ),
      );
      return widgets;
    }
    if (more.isNotEmpty) {
      if (_showMore) {
        for (final String part in more) {
          widgets.add(_paragraph(part, palette, sourceCount));
        }
      }
      widgets.add(_moreToggle(look, palette, strings));
    }
    if (isAway) {
      widgets.add(
        _teaserNote(fact, look, palette, strings, language, hasMore: false),
      );
    }
    return widgets;
  }

  /// Die Hinweiskarte des fernen Fakts, `:593-609`.
  ///
  /// Überschrift `fact.teaserRest`, wenn es vor Ort noch mehr zu lesen gäbe
  /// ([hasMore]), sonst `fact.teaserCollect`; darunter die Entfernung oder
  /// die Bitte, den Standort einzuschalten. Der Weg mit Ortung, der Ort ohne.
  Widget _teaserNote(
    Fact fact,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language, {
    required bool hasMore,
  }) {
    final double? distance = _distanceInMeters(fact.coordinates);
    final String line = distance == null
        ? strings.text('fact.teaserNoGps')
        : strings.text(
            'fact.teaserDist',
            params: <String, String>{'dist': distanceText(distance, language)},
          );
    return Container(
      key: FactPage.teaserNoteKey,
      // `margin: '6px 0 18px'`, `padding: '14px 16px'`, `:595-596`.
      margin: const EdgeInsets.only(top: 6, bottom: 18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        // `${cat.color}12` und `1.5px solid ${cat.color}55`, `:597`.
        color: look.color.withAlpha(0x12),
        border: Border.fromBorderSide(
          BorderSide(color: look.color.withAlpha(0x55), width: 1.5),
        ),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Semantics(
        container: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TonedSymbol(
              distance == null ? AppSymbols.pin : AppSymbols.route,
              size: _symbolSize(28, atMost: 44),
            ),
            // `gap: 12`, `:595`.
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  WholeWordText(
                    strings.text(
                      hasMore ? 'fact.teaserRest' : 'fact.teaserCollect',
                    ),
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 16,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  WholeWordText(
                    line,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 15,
                      height: 1.5,
                      color: palette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// „Mehr anzeigen“ oder „Weniger anzeigen“, `:589` und `:610-616`.
  ///
  /// Ein Knopf an derselben Stelle unter dem letzten sichtbaren Absatz, mit
  /// `aria-expanded` als `expanded` und der Mindesthöhe 44 der Quelle.
  Widget _moreToggle(
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    final bool expanded = _showMore;
    return Semantics(
      container: true,
      button: true,
      expanded: expanded,
      child: TapArea(
        key: FactPage.moreToggleKey,
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _showMore = !expanded),
        child: Container(
          constraints: const BoxConstraints(minHeight: FactPage.minTapHeight),
          // `padding: '10px 0'`, `marginBottom: 8`, `:589`.
          padding: const EdgeInsets.symmetric(vertical: 10),
          margin: const EdgeInsets.only(bottom: 8),
          alignment: Alignment.centerLeft,
          child: WholeWordText(
            strings.text(expanded ? 'fact.showLess' : 'fact.showMore'),
            style: FactTypography.heading.copyWith(
              fontSize: 15,
              color: readableCategoryColor(
                look,
                surface: palette.background,
                ink: palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Unter einer gesammelten Geschichte: sie steht im Reisebuch.
  ///
  /// Die Quelle jubelt hier mit 🎉 und „Fakt entdeckt!“ (`:621-635`), auch
  /// unter Geschichten über Verbrechen und Tote. Welche ernst sind, weiß die
  /// App nicht, deshalb ist die Zeile bei allen ruhig (P121, E-503). Gefeiert
  /// wird vorher auf der Karte, mit dem Münzflug.
  Widget _inTravelBookLine(FactDetailPalette palette, AppStrings strings) =>
      Padding(
        // `marginBottom: 16`, `:626`.
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          key: FactPage.discoveredKey,
          spacing: 8,
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(
                Icons.check_circle_outline,
                size: 18,
                color: palette.ink3,
              ),
            ),
            Expanded(
              child: WholeWordText(
                strings.text('fact.inTravelBook'),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  color: palette.ink3,
                ),
              ),
            ),
          ],
        ),
      );

  /// Ein Absatz mit Zitat-Hochziffern, `:407`.
  Widget _paragraph(String? text, FactDetailPalette palette, int sourceCount) {
    final TextStyle bodyStyle = factParagraphStyle(palette);
    return Padding(
      // `margin: '0 0 10px'`, `:407`.
      padding: const EdgeInsets.only(bottom: 10),
      child: KeepWordsWhole(
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              for (final CitedSegment segment in parseCitedText(text))
                switch (segment) {
                  CitedRun(:final String text) => TextSpan(text: text),
                  CitedReference() => _citationSpan(
                    segment,
                    sourceCount,
                    palette,
                  ),
                },
            ],
          ),
          style: bodyStyle,
          // Linksbündig und nicht im Blocksatz der PWA: Flutter trennt keine
          // Silben, dadurch rissen Lücken auf (E-132).
        ),
      ),
    );
  }

  /// Die Hochziffer, `:12-15` und `:26-35`.
  ///
  /// Ein `WidgetSpan` und kein `TextSpan`: `<sup>` hebt die Grundlinie, und
  /// das ist in Flutter nur über die Platzierung eines Kindes zu haben.
  /// `PlaceholderAlignment.top` setzt die Oberkante der Ziffer auf die
  /// Oberkante der Zeile, was optisch dem `<sup>` entspricht.
  ///
  /// **Seit der Auffüllung ist eine Ziffer aus dem Fakttext immer ein Ziel**,
  /// und das ist eine bewusst geänderte Zusicherung. Vorher fehlte der Text
  /// für die Platzhalterzeilen, ein `[5]` neben zwei Quellen zeigte ins Leere
  /// und war deshalb nicht antippbar. Jetzt füllt `factSourcesOf` bis zur
  /// höchsten Referenz auf (`:472-475`), die fünfte Zeile gibt es, und der
  /// Tipp springt auf sie.
  ///
  /// Die Prüfung auf [sourceCount] steht trotzdem noch hier, und **ihr
  /// Nein-Zweig ist im heutigen Bestand nicht mehr erreichbar**: gezählt wird
  /// über genau die vier Textfelder, aus denen auch die Absätze kommen. Das
  /// ist als Aussage ehrlicher, als die Prüfung als scharf auszugeben. Sie
  /// bleibt, weil sie genau dann wieder greift, wenn die beiden Listen
  /// auseinanderlaufen: ein fünfter Absatz aus einem anderen Feld, oder eine
  /// Auffüllung, die enger zählt als die Absatzliste. Dann zeigte die Ziffer
  /// wieder auf eine Zeile, die es nicht gibt, und dorthin zu springen wäre
  /// schlechter als sie nicht anzufassen.
  InlineSpan _citationSpan(
    CitedReference reference,
    int sourceCount,
    FactDetailPalette palette,
  ) {
    final Widget label = Padding(
      // `marginLeft: 1`, `:14`.
      padding: const EdgeInsets.only(left: 1),
      child: Text(
        reference.label,
        // Der Absatz vergrößert ein `WidgetSpan` schon selbst. Ohne diese
        // Zeile wüchse die Ziffer zweimal (E-370).
        textScaler: TextScaler.noScaling,
        style: FactTypography.mono.copyWith(
          fontSize: 11,
          // `fontWeight: 800`. JetBrains Mono liegt im Projekt bis 600 vor,
          // die Engine wählt den nächsten Schnitt.
          fontWeight: FontWeight.w800,
          color: palette.citation,
          height: 1,
        ),
      ),
    );
    return WidgetSpan(
      alignment: PlaceholderAlignment.top,
      child: reference.sourceIndex < sourceCount
          ? TapArea(
              behavior: HitTestBehavior.opaque,
              onTap: _jumpToSources,
              child: label,
            )
          : label,
    );
  }

  /// `:29-33`: `scrollIntoView({ behavior: 'smooth', block: 'center' })` auf
  /// `#fact-sources`.
  ///
  /// `alignment: 0.5` ist `block: 'center'`. Das `scrollMarginTop: 80` aus
  /// `:478` ist **nicht** nachgebaut: es vergrößert in CSS den Scroll-Kasten
  /// des Ziels nach oben, mit `block: 'center'` landet die Liste dadurch 40
  /// Pixel unterhalb der Mitte. Flutters `ensureVisible` kennt keinen
  /// Scroll-Rand, und die 40 Pixel von Hand nachzurechnen hieße, eine
  /// CSS-Feinheit zu simulieren, die hier keinen Zweck erfüllt: die Quelle
  /// setzt sie für eine klebende Kopfzeile, und diese Seite hat keine.
  void _jumpToSources() => _jumpTo(_sourcesAnchor, alignment: 0.5);

  void _jumpTo(GlobalKey anchor, {required double alignment}) {
    final BuildContext? target = anchor.currentContext;
    if (target == null) {
      return;
    }
    unawaited(
      Scrollable.ensureVisible(
        target,
        alignment: alignment,
        // P98: Flutter kürzt eine Scrollfahrt bei reduzierter Bewegung nicht
        // von selbst (`AnimationController.unbounded`).
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : FactPage.sourceJumpDuration,
        curve: Curves.easeInOut,
      ),
    );
  }

  /// `:477-498`.
}

/// Die Klammern, mit denen die Pipeline Bildunterschriften schreibt,
/// `/^\[\s*|\s*\]$/g` in `screen-fact.jsx:420`.
final RegExp _pipelineBrackets = RegExp(r'^\[\s*|\s*\]$');
