import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/facts/domain/spoken_fact_text.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/cited_text.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/fact_detail_palette.dart';
import 'package:fact_app/features/facts/presentation/fact_sources.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/map/domain/map_position.dart';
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
/// ## Was hier bewusst fehlt, jedes mit seinem Auslöser
///
/// * **Herz und Kommentare** (`:637-652`, `:717-759`). Kein Feature, kein
///   Datenvertrag, keine Entscheidung.
/// * **Damals/Heute** (`:701-715`). Schritt 24, braucht die
///   Kamera-Berechtigung (E-20).
/// * **Das Reveal nach dem Sammeln in der Akte** (`:764-871`). Heute führt
///   jeder Weg hierher über den Münzflug der Karte; wer in der Akte sammelt,
///   sieht das Banner.
/// * **Die Lightbox** (`:906-927`) und die Wisch-nach-unten-Geste
///   (`:218-223`). Beide hängen an der Blatt-Darstellung, die diese Route
///   nicht hat.
/// * **Die Streifentextur des Hero ohne Bild** (`:411`,
///   `repeating-linear-gradient(135deg, rgba(255,255,255,0.02) 0 16px,
///   transparent 16px 32px)`). Rein dekorativ und braucht einen eigenen
///   `CustomPainter`; wer sie nachzieht, findet die Werte hier.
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
/// ## Die zwei Texte ohne PWA-Schlüssel
///
/// Zwei sichtbare Texte der Quelle führt die PWA nicht als i18n-Schlüssel:
/// die Zeile „Akte #" (`:367`) und die Platzhalterzeile der Quellenliste
/// (`:474`). Beide liegen als `fact.fileNumber` und `fact.sourceMissing` in
/// `core/localization/app_strings_supplement.dart`, wörtlich aus der Quelle.
/// Der Wortlaut ist dort begründet, hier stehen nur die Aufrufe.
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
    required this.collectReward,
    required this.onCollect,
    this.userPosition,
    this.puzzles,
    this.moderation,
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

  /// `minHeight: 44` für Vorlesen und Mehr/Weniger, `:553`, `:589`.
  static const double minTapHeight = 44;

  /// `top: 54` der Navigationszeile, `:302`, gezählt ab der sicheren Fläche.
  static const double navigationRowTop = 54;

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

  /// `height: 96` der Verdunkelung am oberen Hero-Rand, `:280`.
  static const double heroTopDimHeight = 96;

  /// `height: 140` der Aufblendung am unteren Hero-Rand, `:284`.
  static const double heroBottomFadeHeight = 140;

  /// `bottom: 72` der Bildunterschrift, `:286`.
  static const double heroCaptionBottom = 72;

  /// `bottom: 74` der Urheberangabe, `:294`.
  static const double heroAttributionBottom = 74;

  /// `right: 80` der Bildunterschrift, sobald ein Bild da ist, `:286`.
  static const double heroCaptionRightWithImage = 80;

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
  /// Ein Schlüssel und nicht die Suche über das Emoji: das `⏸` wechselt mit
  /// dem Zustand, und ein Test, der über den Text sucht, prüfte dann die
  /// Beschriftung statt den Knopf.
  static const Key listenKey = Key('fact-listen');

  /// Mehr oder weniger anzeigen, `:610-616`.
  @visibleForTesting
  static const Key moreToggleKey = Key('fact-more-toggle');

  /// Die Hinweiskarte des fernen Fakts, `:593-609`.
  @visibleForTesting
  static const Key teaserNoteKey = Key('fact-teaser-note');

  /// Der schwebende Knopf unten: sammeln, hinlaufen oder gesperrt, `:873-902`.
  @visibleForTesting
  static const Key collectButtonKey = Key('fact-collect');

  /// Das Banner nach dem Sammeln, `:621-635`.
  @visibleForTesting
  static const Key discoveredKey = Key('fact-discovered');

  /// Das Medienbild, solange es lädt.
  @visibleForTesting
  static const Key heroImageLoadingKey = Key('fact-hero-image-loading');

  /// Das Medienbild, wenn es nicht geladen werden konnte.
  @visibleForTesting
  static const Key heroImageErrorKey = Key('fact-hero-image-error');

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

  /// Was der Sammelknopf verspricht, die Regel `discover` des Servers.
  final FactCollectReward collectReward;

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

  /// Melden und Blockieren unter der Geschichte (P84), oder `null`. Von
  /// außen, weil beides `moderation` gehört. Nicht an einem archivierten
  /// Fakt: der ist für niemanden mehr öffentlich.
  final Widget? Function(Fact fact)? moderation;

  @override
  ConsumerState<FactPage> createState() => _FactPageState();
}

class _FactPageState extends ConsumerState<FactPage> {
  /// `React.useState(false)`, `:76`. Beim Öffnen ist der Text eingeklappt.
  bool _showMore = false;

  final GlobalKey _sourcesAnchor = GlobalKey();

  /// Die Rückmeldung zum Merken, solange sie sichtbar ist.
  String? _notice;
  Timer? _noticeTimer;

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

  /// Der Besitzer des Vortrags, beim Aufbau gemerkt (P39).
  ///
  /// **Gemerkt und nicht in `dispose` gelesen:** Riverpod erlaubt `ref` im
  /// `dispose` eines Widgets nicht mehr (`flutter_riverpod 3.4.2`,
  /// `consumer.dart:469-477`), und genau dort wird er gebraucht.
  late final FactSpeechNotifier _speech;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(factSpeechProvider.notifier);
    // **Im Hintergrund endet der Vortrag** (P39). `inactive` zählt als
    // Vordergrund (`isForegroundLifecycle`): eine heruntergezogene
    // Mitteilungsleiste soll nicht mitten im Satz abbrechen. Ob ein Vortrag
    // bei gesperrtem Bildschirm weiterlaufen soll, ist J15.
    ref.listenManual(appForegroundProvider, (bool? previous, bool next) {
      if (!next) {
        reportDetached(_speech.stop(), origin: 'facts.speech.background');
      }
    });
    // **`listenManual` mit `fireImmediately` und nicht `ref.listen` im
    // `build`**, dieselbe Begründung wie in `map_page.dart` und
    // `fact_collect_overlay.dart`: `ref.listen` kennt den Schalter in
    // `flutter_riverpod 3.4.2` nicht und meldet nur Änderungen. Diese Seite
    // wird beim zweiten Besuch desselben Fakts mit einem längst geladenen
    // Provider gebaut, und dann käme nie eine Ausgabe.
    _listenToFact();
    // Die Sprache ist die zweite Abhängigkeit der Quelle. Ein Wechsel während
    // der geöffneten Akte liest neu vor, weil der Text ein anderer ist.
    ref.listenManual(
      appLanguageProvider,
      (AppLanguage? previous, AppLanguage next) => _maybeSpeakOnOpen(),
    );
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
      _saveTaps++;
      _noticeTimer?.cancel();
      _notice = null;
      _listenToFact();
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

  @override
  void dispose() {
    _noticeTimer?.cancel();
    _factSubscription?.close();
    _factSubscription = null;
    // **Wer die Akte verlässt, beendet ihren Vortrag** (P39), aber nur ihren
    // eigenen (`stopFor`). Die Quelle lässt ihn weiterlaufen, weil ihr
    // Mini-Player ein ✕ hat; der Platz dafür ist hier leer.
    //
    // **In einer Mikroaufgabe und nicht sofort:** `dispose` läuft im Abbau
    // des Baums, und Riverpod verbietet, dort einen Provider zu ändern
    // (`provider_scope.dart:370-385` nennt `dispose` ausdrücklich).
    final FactSpeechNotifier speech = _speech;
    final FactId factId = widget.factId;
    reportDetached(
      Future<void>.microtask(() => speech.stopFor(factId)),
      origin: 'facts.speech.leave',
    );
    super.dispose();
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
    if (!mounted) {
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
    _autoSpokenFor = key;
    _speak(fact, language);
  }

  /// Schickt die Vorlesefassung an den Sprachdienst.
  ///
  /// Der Text kommt aus `spokenFactText` und nicht aus den Widgets: die
  /// gleiche Sprachfassung wie auf dem Bildschirm, aber ohne die
  /// Zitat-Hochziffern, siehe die Begründung dort.
  ///
  /// Fern nur Titel und erster Absatz ([spokenFactTeaser], G15), derselbe
  /// Schnitt wie auf dem Bildschirm.
  ///
  /// **Die Stimme folgt dem Text, nicht der App** (P39, [spokenFactVersion]):
  /// ein Fakt ohne Übersetzung wird in einer englischen App deutsch und mit
  /// deutscher Stimme gelesen, samt deutschem „Den Rest hörst du vor Ort.“.
  void _speak(Fact fact, AppLanguage language) {
    final SpokenFactVersion version = spokenFactVersion(
      fact,
      languageCode: language.code,
      fallbackLanguageCode: AppLanguage.fallback.code,
    );
    final AppLanguage spokenLanguage =
        AppLanguage.fromCode(version.languageCode) ?? AppLanguage.fallback;
    final String text = _canReadAll(ref.read(isFactCollectedProvider(fact.id)))
        ? spokenFactText(version.content)
        : spokenFactTeaser(
            version.content,
            restNote: AppStrings.of(spokenLanguage).text('audio.teaserRest'),
          );
    reportDetached(
      ref
          .read(factSpeechProvider.notifier)
          .speak(
            factId: fact.id,
            text: text,
            languageTag: speechLanguageTagFor(version.languageCode),
          ),
      origin: 'facts.speech.speak',
    );
  }

  /// `canReadAll` aus `screen-fact.jsx:262`: gesammelt oder vor Ort.
  bool _canReadAll(bool collected) => collected || widget.collectGate.onSite;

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
                Text(
                  strings.text('fact.loadFailed'),
                  style: FactTypography.bodyText.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  key: FactPage.retryKey,
                  label: strings.text('creator.locationRetry'),
                  onPressed: () =>
                      ref.invalidate(fetchedFactProvider(widget.factId)),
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
        child: Text(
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
    // `min(50dvh, 480px)` mit `minHeight: 280`. Bezug ist die ganze
    // Bildschirmhöhe und nicht die Fläche innerhalb der sicheren Kanten:
    // `dvh` zählt in CSS den Viewport.
    final double heroHeight = math.max(
      math.min(
        MediaQuery.sizeOf(context).height * FactPage.heroHeightFraction,
        FactPage.heroMaxHeight,
      ),
      FactPage.heroMinHeight,
    );

    final bool collected = ref.watch(isFactCollectedProvider(fact.id));
    final double safeBottom = MediaQuery.paddingOf(context).bottom;

    return ColoredBox(
      color: palette.background,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          SafeArea(
            // Nur oben. Die Quelle zählt `top: 54` ab der Oberkante der
            // `.app-frame`, und die liegt unterhalb der Notch
            // (`index.html:101-107`, `padding-top: env(safe-area-inset-top)`).
            // Unten holt sich das Inhaltsblatt den Freiraum der Tab-Leiste
            // selbst.
            bottom: false,
            child: SingleChildScrollView(
              child: Stack(
                children: <Widget>[
                  // Der Hero liegt hinten und in voller Höhe, das Blatt
                  // darüber beginnt 40 Pixel höher: `marginTop: -40`
                  // (`:346`). In einer `Column` ginge das nicht, ein
                  // negativer Abstand ist dort verboten.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _hero(
                      context,
                      fact,
                      content,
                      look,
                      palette,
                      strings,
                      heroHeight,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(height: heroHeight - FactPage.sheetOverlap),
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
                      ),
                    ],
                  ),
                ],
              ),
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
              top: MediaQuery.paddingOf(context).top + 110,
              left: 20,
              right: 20,
              child: Center(child: _noticePill(notice)),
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
        return ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: FactPage.collectButtonMinHeight,
          ),
          child: PrimaryButton(
            key: FactPage.collectButtonKey,
            // `fillReward(t('fact.collect'), collectCoins)`, `:244`, `:881`.
            label: strings.text(
              'fact.collect',
              params: <String, String>{
                'coins': '${widget.collectReward.coins}',
                'xp': '${widget.collectReward.xp}',
              },
            ),
            onPressed: widget.onCollect,
            padding: const EdgeInsets.all(16),
            fontSize: 17,
          ),
        );
      case FactCollectGate.tooFar when distance != null:
        return _walkThereButton(
          context,
          strings.text(
            'fact.walkThere',
            params: <String, String>{
              'dist': formatFactDetailDistance(distance, language),
            },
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
        return _lockedButton(strings.text('fact.gpsRequired'), palette);
    }
  }

  /// „Noch {dist} · Hinlaufen“, `:883-892`.
  ///
  /// Die Quelle schließt die Akte und zentriert die Karte auf den Fakt
  /// (`handleWalkThere`, `:267-270`, Ereignis `fact-focus`). Hier geht es
  /// zurück auf die Karte; das Zentrieren fehlt noch, weil die Karte dafür
  /// keine Absicht von außen annimmt. Heute erreicht kein ferner Fakt die
  /// Akte über einen eigenen Einstieg (`docs/rebuild/p38-akte.md`,
  /// Abschnitt 2), wer den ersten baut, bringt das Zentrieren mit.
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
      child: GestureDetector(
        key: FactPage.collectButtonKey,
        behavior: HitTestBehavior.opaque,
        onTap: context.pop,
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
          child: Text(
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
  Widget _lockedButton(String label, FactDetailPalette palette) {
    final bool light = palette == FactDetailPalette.light;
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
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: FactTypography.heading.copyWith(
            fontSize: 15,
            color: palette.ink2,
          ),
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

  // ── Hero ───────────────────────────────────────────────────────────────

  Widget _hero(
    BuildContext context,
    Fact fact,
    FactText content,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
    double height,
  ) {
    final FactMedia? media = fact.media;
    final String? imageUrl = media?.previewUrl;
    final Size box = Size(MediaQuery.sizeOf(context).width, height);
    // `linear-gradient(160deg, hero[0] 0%, hero[1] 100%)`, `:269`.
    final ({Alignment begin, Alignment end}) heroGradient =
        cssLinearGradientEnds(angleDegrees: 160, box: box);
    // `linear-gradient(135deg, ${cat.color}22 0%, transparent 50%)`, `:282`.
    final ({Alignment begin, Alignment end}) tintGradient =
        cssLinearGradientEnds(angleDegrees: 135, box: box);

    return SizedBox(
      key: FactPage.heroKey,
      height: height,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: heroGradient.begin,
                  end: heroGradient.end,
                  colors: _heroColors(fact),
                ),
              ),
            ),
            if (imageUrl != null)
              Image.network(
                imageUrl,
                key: FactPage.heroImageKey,
                fit: BoxFit.cover,
                // `objectPosition: 'center 25%'`, `:276`. In Alignment-Einheiten
                // ist 25 Prozent von oben `2 * 0.25 - 1 = -0.5`.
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
                    : const SizedBox.shrink(key: FactPage.heroImageLoadingKey),
                // Ohne diesen Zweig wirft `Image` im Debug-Build bei jedem
                // Ladefehler, und in `flutter test` scheitert **jede**
                // Netzanfrage. Die Quelle zeigt bei einem kaputten Bild den
                // Verlauf darunter, also tut es das hier auch.
                errorBuilder: (_, _, _) =>
                    const SizedBox.shrink(key: FactPage.heroImageErrorKey),
              ),
            // `linear-gradient(rgba(0,0,0,0.35), transparent)`, `:280-281`.
            // Ohne Winkel heißt in CSS `to bottom`.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: FactPage.heroTopDimHeight,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0x59000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: tintGradient.begin,
                  end: tintGradient.end,
                  // `${cat.color}22` ist die Kategoriefarbe mit Alpha 0x22.
                  colors: <Color>[
                    look.color.withAlpha(0x22),
                    const Color(0x00000000),
                  ],
                  stops: const <double>[0, 0.5],
                ),
              ),
            ),
            // `linear-gradient(transparent, ${bg})`, `:284`.
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: FactPage.heroBottomFadeHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      palette.background.withAlpha(0),
                      palette.background,
                    ],
                  ),
                ),
              ),
            ),
            ?_heroCaption(content, media, strings, imageUrl != null),
            if (media?.sourceUrl != null) _heroAttribution(media!),
            _navigationRow(context, strings),
            // P96: ein archivierter Fakt lässt sich nicht mehr merken
            // (`set_saved(true)` lehnt ab) und nicht teilen: der Link führte
            // auf eine Seite, die außer dem Sammler niemand öffnen kann. Ein
            // schon gemerkter behält das Lesezeichen, damit es sich entfernen
            // lässt.
            ?_saveButton(fact, strings),
            if (!fact.isArchived) _shareButton(fact.id, content.title, strings),
          ],
        ),
      ),
    );
  }

  /// `hero: text[] default array['#2C3E50','#4A6741']` in der Datenbank, in der
  /// Quelle `fact.hero?.[0] || '#2A1A30'` und `fact.hero?.[1] || '#1C1408'`
  /// (`:269`).
  ///
  /// Der Mapper lässt nur Hex-Werte durch und setzt sonst `Fact.defaultHeroColors`,
  /// die Liste hat hier also im Regelfall genau zwei Einträge. Der Notnagel
  /// deckt einen dritten Fall ab, den die Quelle nicht kennt: eine Liste mit
  /// einem einzigen Wert ergäbe in Flutter einen `LinearGradient` mit einer
  /// Farbe, und der wirft.
  List<Color> _heroColors(Fact fact) {
    final List<Color> parsed = <Color>[
      for (final String value in fact.heroColors)
        if (_hexColor(value) case final Color color) color,
    ];
    if (parsed.length >= 2) {
      return parsed;
    }
    return <Color>[
      for (final String value in Fact.defaultHeroColors) _hexColor(value)!,
    ];
  }

  /// Die Bildzeile, `:414-426`, oder `null`, wenn sie nichts zu sagen hat.
  Widget? _heroCaption(
    FactText content,
    FactMedia? media,
    AppStrings strings,
    bool hasImage,
  ) {
    // Liegt eine Bildbeschreibung vor, steht sie in Klammern und bei mehr als
    // 60 Zeichen mit Auslassungszeichen. Sonst seit `70314b3` Ort und
    // Bildunterschrift: die Klammern der Pipeline („[ Ort ]“) fallen weg, ein
    // Ort steht nicht doppelt, und „Historisches Foto“ springt **nur mit
    // Bild** ein. Ohne beides gibt es keine Zeile.
    final String? mediaCaption = media?.caption;
    final String text;
    if (mediaCaption != null && mediaCaption.isNotEmpty) {
      final String clipped = mediaCaption.length > 60
          ? '${mediaCaption.substring(0, 60)}…'
          : mediaCaption;
      text = '[ $clipped ]';
    } else {
      final String place = (content.place ?? '').trim();
      final String caption = (content.caption ?? '')
          .replaceAll(_pipelineBrackets, '')
          .trim();
      final String second =
          caption.isNotEmpty && caption.toLowerCase() != place.toLowerCase()
          ? caption
          : hasImage && caption.isEmpty
          ? strings.text('fact.historicalPhoto')
          : '';
      final String label = <String>[
        place,
        second,
      ].where((String part) => part.isNotEmpty).join(' · ');
      if (label.isEmpty) {
        return null;
      }
      text = '[ $label ]';
    }

    const EdgeInsets pad = FactPage.heroCaptionScrimPadding;
    return Positioned(
      bottom: FactPage.heroCaptionBottom - pad.bottom,
      left: FactPage.heroCaptionInset - pad.left,
      right:
          (hasImage
              ? FactPage.heroCaptionRightWithImage
              : FactPage.heroCaptionInset) -
          pad.right,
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
                fontSize: 9,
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

  /// `© {attribution|Wikimedia}`, `:292-299`.
  ///
  /// In der Quelle ein `<a>` auf `hint_media.source_url`. Ohne `url_launcher`
  /// lässt sich die Seite nicht öffnen, und ein Link, der nichts tut, wäre
  /// schlechter als die reine Angabe. Die Urheberangabe selbst bleibt, sie ist
  /// eine Lizenzpflicht und keine Zierde.
  Widget _heroAttribution(FactMedia media) {
    final String attribution = media.attribution ?? 'Wikimedia';
    final String clipped = attribution.length > 20
        ? attribution.substring(0, 20)
        : attribution;
    return Positioned(
      bottom: FactPage.heroAttributionBottom,
      right: FactPage.heroCaptionInset,
      child: ConstrainedBox(
        // `maxWidth: 72`, `:295`.
        constraints: const BoxConstraints(maxWidth: 72),
        child: Text(
          '© $clipped',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: FactTypography.mono.copyWith(
            fontSize: 8,
            // `rgba(255,255,255,0.28)`, 0.28 * 255 = 71.4.
            color: const Color(0x47FFFFFF),
          ),
        ),
      ),
    );
  }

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
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: FactTypography.heading.copyWith(
          fontSize: 13,
          color: const Color(0xFFFDF5E8),
        ),
      ),
    ),
  );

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
      top: FactPage.navigationRowTop - FactPage.tapInset,
      // Links neben Teilen, `gap: 8`.
      right:
          FactPage.navigationRowInset -
          FactPage.tapInset +
          FactPage.backButtonSize +
          FactPage.navigationGap,
      child: Semantics(
        button: true,
        label: strings.text(isSaved ? 'fact.unsaveAria' : 'fact.saveAria'),
        child: GestureDetector(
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
                // Gemerkt `rgba(232,56,13,0.55)`, sonst `rgba(0,0,0,0.28)`.
                color: isSaved
                    ? const Color(0x8CE8380D)
                    : const Color(0x47000000),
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
      top: FactPage.navigationRowTop - FactPage.tapInset,
      right: FactPage.navigationRowInset - FactPage.tapInset,
      child: Semantics(
        button: true,
        label: strings.text('fact.shareAria'),
        child: Builder(
          builder: (BuildContext context) => GestureDetector(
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
                  color: const Color(0x47000000),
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
      top: FactPage.navigationRowTop - FactPage.tapInset,
      left: FactPage.navigationRowInset - FactPage.tapInset,
      child: Semantics(
        button: true,
        label: strings.text('fact.back'),
        child: GestureDetector(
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
                // `rgba(0,0,0,0.28)`, Rand `rgba(255,255,255,0.2)`, wie rechts.
                color: const Color(0x47000000),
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
      child: Padding(
        padding: FactPage.sheetPadding.copyWith(
          // Die Tab-Leiste schwebt über dem Inhalt; `Scaffold.extendBody`
          // meldet ihre Höhe als unteres `MediaQuery`-Padding
          // (`app/shell/app_shell.dart`). Ein eigenes `padding` hebelt das
          // aus, wenn es die Zahl nicht dazurechnet.
          bottom:
              (collected
                  ? FactPage.sheetBottomPadding
                  : FactPage.sheetBottomPaddingWithButton) +
              MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _pullHandle(palette),
            _categoryRow(fact, content, look, palette, strings),
            if (fact.isArchived) ...<Widget>[
              const SizedBox(height: 10),
              _archivedNote(palette, strings),
            ],
            const SizedBox(height: 12),
            _title(content, palette),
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
              ),
            ),
            if (collected) _discoveredBanner(look, palette, strings),
            if (collected) ?widget.puzzles,
            if (sources.isNotEmpty)
              _sourcesCard(sources, palette, strings)
            else
              const SizedBox.shrink(),
            if (!fact.isArchived) ?widget.moderation?.call(fact),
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
  Widget _archivedNote(FactDetailPalette palette, AppStrings strings) => Text(
    strings.text('fact.archivedNote'),
    key: FactPage.archivedNoteKey,
    style: FactTypography.bodyText.copyWith(
      fontSize: 13,
      height: 1.4,
      color: palette.ink2,
    ),
  );

  /// `:348-350`: 36 mal 4, Radius 2, `padding: '12px 0 8px'`.
  Widget _pullHandle(FactDetailPalette palette) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          // `rgba(0,0,0,0.12)` hell, `rgba(255,255,255,0.15)` dunkel, `:349`.
          color: palette == FactDetailPalette.light
              ? const Color(0x1F000000)
              : const Color(0x26FFFFFF),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
      ),
    ),
  );

  /// `:353-369`.
  Widget _categoryRow(
    Fact fact,
    FactText content,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    final String place = content.place ?? '';
    return Row(
      children: <Widget>[
        // Der Chip ist das einzige starre Kind der Zeile, und das ist
        // gemessen und nicht geraten: er ist bei doppelter Systemschrift auf
        // einem 360er Gerät 171,4 Pixel breit und passt damit in den
        // Satzspiegel von 320. Gäbe man ihm auch einen Flex-Anteil, teilte er
        // sich den freien Platz mit Nummer und Ort, und der Kategoriename
        // bekäme ein Auslassungszeichen, obwohl er Platz hätte. Der
        // Skalierungstest sichert die Messung zu.
        _categoryChip(fact, look, palette, strings),
        // `gap: 8` an der Zeile, `:353`.
        const SizedBox(width: 8),
        _fileNumber(fact, palette, strings),
        if (place.isNotEmpty) ...<Widget>[
          const SizedBox(width: 8),
          // `marginLeft: 'auto'`, `:368`: der Ort wird an den rechten Rand
          // geschoben und schrumpft, wenn der Platz knapp wird. Zum
          // Flex-Verhältnis 2 zu 1 siehe `_fileNumber`.
          Expanded(
            flex: 2,
            child: Text(
              place,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FactTypography.mono.copyWith(
                fontSize: 9,
                color: palette.ink3,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Die Aktennummer, `:367`: `Akte #{fact.nr || fact.id}`.
  ///
  /// `fact.nr` ist die redaktionelle Nummer mit Stadt-Präfix (`MUC_004`), und
  /// sie ist nullbar. Der Notnagel der Quelle, `|| fact.id`, ist übernommen
  /// und nicht durch ein Weglassen der Zeile ersetzt: `fact.id` ist in beiden
  /// Programmen dieselbe Zahl aus `facts.id`, die Zeile steht also in der PWA
  /// immer da und trägt immer eine Nummer.
  ///
  /// ## Warum die Zeile `Expanded` ist und nicht starr
  ///
  /// **Starr läuft sie über.** Gemessen mit den echten Schriften: der
  /// Kategorie-Chip ist bei doppelter Systemschrift 171,4 Pixel breit,
  /// „Akte #MUC_004" 141,7, dazu zwei Abstände von 8. Zusammen 329,1 Pixel
  /// in einem Satzspiegel von 320 auf einem 360er Gerät, also 9,1 Pixel
  /// Überlauf, und der `Expanded` des Orts kann ihn nicht mehr abfangen,
  /// weil er schon bei null steht. In CSS schrumpfen die Flex-Kinder von
  /// selbst (`flex-shrink` steht auf 1), in Flutter muss man es
  /// hinschreiben.
  ///
  /// **`Flexible` statt `Expanded` bricht dafür den rechten Rand.** Ein
  /// lose gefülltes Flex-Kind bekommt seinen Anteil trotzdem zugeteilt und
  /// gibt den ungenutzten Teil nicht zurück; die Zeile bliebe kürzer als
  /// ihre Spur, und der Ort stünde nicht mehr am Satzspiegel. Mit zwei
  /// festen Kindern geht die Zeile genau auf: die Nummer steht links in
  /// ihrem Kasten, der Ort rechts in seinem, und der freie Platz liegt
  /// dazwischen. Das ist genau das Bild, das `marginLeft: 'auto'` in `:368`
  /// erzeugt.
  ///
  /// **Das Verhältnis 1 zu 2 ist die Nachbildung von `flex-shrink: 1`.**
  /// CSS kürzt jedes Kind im Verhältnis seiner Inhaltsbreite. Gemessen sind
  /// das 71,5 Pixel für „Akte #MUC_004" gegen 135,0 für den längsten Ort im
  /// Prüfbestand, also rund eins zu zwei. Bei 390 Pixeln und Skalierung 1
  /// reicht die Aufteilung für beide vollständig (75,8 gegen 71,5 und 151,5
  /// gegen 135,0); erst darunter kürzt sie, und dann beide zugleich.
  Widget _fileNumber(Fact fact, FactDetailPalette palette, AppStrings strings) {
    return Expanded(
      child: Text(
        strings.text(
          'fact.fileNumber',
          params: <String, String>{'nr': fact.number ?? '${fact.id.value}'},
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: FactTypography.mono.copyWith(
          fontSize: 9,
          color: palette.ink3,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  /// `:354-366`.
  Widget _categoryChip(
    Fact fact,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    final Color fill = look.color.withAlpha(factCategoryChipFillAlpha);
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 10, 4),
      decoration: BoxDecoration(
        // `${cat.color}18` und `1px solid ${cat.color}44`, `:357`.
        color: fill,
        border: Border.fromBorderSide(
          BorderSide(color: look.color.withAlpha(0x44)),
        ),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _categoryGlyph(look),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              // `t('cat.' + catKey, lang)`, `:365`. Bei einer unbekannten
              // Kategorie der Name vom Server.
              unlistedCategoryLabel(
                    fact,
                    languageCode: strings.language.code,
                    fallbackLanguageCode: AppLanguage.fallback.code,
                  ) ??
                  strings.text(look.nameKey),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FactTypography.heading.copyWith(
                fontSize: 12,
                color: readableCategoryColor(
                  look,
                  surface: Color.alphaBlend(fill, palette.background),
                  ink: palette.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// `:359-364`: 20 mal 20, Radius 6, Verlauf `145deg`, harter Schatten
  /// `0 2px 0 ${cat.dk}`, Zeichen in Größe 11.
  Widget _categoryGlyph(FactCategory look) {
    const Size box = Size.square(20);
    final ({Alignment begin, Alignment end}) gradient = cssLinearGradientEnds(
      angleDegrees: 145,
      box: box,
    );
    return MediaQuery.withNoTextScaling(
      // Die Kachel hat eine feste Kantenlänge; ein mitwachsendes Zeichen
      // sprengte sie. Dieselbe Regel wie bei `AuthWordmarkSmall`.
      child: Container(
        width: box.width,
        height: box.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: gradient.begin,
            end: gradient.end,
            colors: <Color>[look.color.withAlpha(0xcc), look.color],
          ),
          borderRadius: const BorderRadius.all(Radius.circular(6)),
          boxShadow: <BoxShadow>[
            BoxShadow(color: look.darkColor, offset: const Offset(0, 2)),
          ],
        ),
        child: Text(
          look.emoji,
          style: const TextStyle(fontSize: 11, height: 1),
        ),
      ),
    );
  }

  /// Der Titel, `:534`. Seit `d7474cf` allein in seiner Zeile; der
  /// Vorlesen-Knopf steht darunter ([_listenButton]).
  Widget _title(FactText content, FactDetailPalette palette) => Text(
    content.title ?? '',
    style: FactTypography.emphasis.copyWith(
      fontSize: 24,
      height: 1.2,
      color: palette.ink,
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
    final Color foreground = showPause ? const Color(0xFFFFFFFF) : palette.ink;
    return Semantics(
      button: true,
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        key: FactPage.listenKey,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          final FactSpeechNotifier notifier = ref.read(
            factSpeechProvider.notifier,
          );
          if (showPause) {
            reportDetached(notifier.pause(), origin: 'facts.speech.pause');
            return;
          }
          if (showResume) {
            reportDetached(notifier.resume(), origin: 'facts.speech.resume');
            return;
          }
          _speak(fact, language);
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: FactPage.minTapHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            // `showPause ? cat.color : card2`, `:554-556`.
            color: showPause ? look.color : palette.card,
            border: Border.fromBorderSide(
              BorderSide(
                color: showPause ? look.color : palette.border,
                width: 1.5,
              ),
            ),
            borderRadius: const BorderRadius.all(Radius.circular(999)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // `⏸` und `🎧`, `:560`. Emoji und kein `Icons`-Symbol: die
              // Quelle zeichnet den Knopf so.
              Text(
                showPause ? '⏸' : '🎧',
                style: const TextStyle(fontSize: 18, height: 1),
              ),
              // `gap: 8`, `:552`.
              const SizedBox(width: 8),
              Flexible(
                child: Text(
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

  /// `:564-579`, die Pillen unter dem Vorlesen-Knopf, oder `null` ohne Ort
  /// und ohne Entfernung.
  Widget? _pills(
    Fact fact,
    FactText content,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language,
  ) {
    final String place = content.place ?? '';
    final double? distance = _distanceInMeters(fact.coordinates);
    final List<Widget> pills = <Widget>[
      // `factField(fact, 'ort', lang) || 'Passau'` im alten Stand. Der
      // Ersatzwert ist **nicht** übernommen, und die Quelle hat ihn im
      // Oktober selbst gestrichen. Ohne Ort entfällt die Pille.
      if (place.isNotEmpty) _pill('📍', place, palette),
      // `distLabel + ' ' + t('fact.away')`, `:569`, nur mit Ortung. Bis P38
      // stand ohne Ortung hier `fact.gpsRequired`; den Satz sagt seit
      // Oktober der gesperrte Knopf unten, und nur, solange es etwas zu
      // sammeln gibt.
      if (distance != null)
        _pill(
          '📏',
          '${formatFactDetailDistance(distance, language)} '
              '${strings.text('fact.away')}',
          palette,
        ),
    ];
    if (pills.isEmpty) {
      return null;
    }
    return Wrap(spacing: 8, runSpacing: 8, children: pills);
  }

  Widget _pill(String? icon, String text, FactDetailPalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border.fromBorderSide(BorderSide(color: palette.border)),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Text(icon, style: const TextStyle(fontSize: 11)),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              style: FactTypography.bodyText.copyWith(
                fontSize: 11,
                color: palette.ink2,
              ),
            ),
          ),
        ],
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
  List<Widget> _body(
    Fact fact,
    FactText content,
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
    AppLanguage language,
    int sourceCount, {
    required bool canReadAll,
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
    if (more.isEmpty) {
      return widgets;
    }
    if (_showMore) {
      for (final String part in more) {
        widgets.add(_paragraph(part, palette, sourceCount));
      }
    }
    widgets.add(_moreToggle(look, palette, strings));
    return widgets;
  }

  /// Die Hinweiskarte des fernen Fakts, `:593-609`.
  ///
  /// Überschrift `fact.teaserRest`, wenn es noch mehr zu lesen gäbe, sonst
  /// `fact.teaserCollect`; darunter die Entfernung oder die Bitte, den
  /// Standort einzuschalten. 🚶 mit Ortung, 📍 ohne.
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
            params: <String, String>{
              'dist': formatFactDetailDistance(distance, language),
            },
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
            ExcludeSemantics(
              child: Text(
                distance == null ? '📍' : '🚶',
                style: const TextStyle(fontSize: 22, height: 1.2),
              ),
            ),
            // `gap: 12`, `:595`.
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    strings.text(
                      hasMore ? 'fact.teaserRest' : 'fact.teaserCollect',
                    ),
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 16,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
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
      button: true,
      expanded: expanded,
      child: GestureDetector(
        key: FactPage.moreToggleKey,
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _showMore = !expanded),
        child: Container(
          constraints: const BoxConstraints(minHeight: FactPage.minTapHeight),
          // `padding: '10px 0'`, `marginBottom: 8`, `:589`.
          padding: const EdgeInsets.symmetric(vertical: 10),
          margin: const EdgeInsets.only(bottom: 8),
          alignment: Alignment.centerLeft,
          child: Text(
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

  /// Das Banner nach dem Sammeln, `:621-635`.
  ///
  /// **Ohne Zahl**, wie die ehrliche Münzanzeige der Quelle (`d7474cf`): ein
  /// fester Wert wie `fact.xpCoins` stimmt nicht mit dem überein, was
  /// gebucht wurde. Was gutgeschrieben ist, zeigt die Münzpille der Karte
  /// mit dem Stand des Servers.
  Widget _discoveredBanner(
    FactCategory look,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    final ({Alignment begin, Alignment end}) gradient = cssLinearGradientEnds(
      angleDegrees: 135,
      box: const Size(320, 64),
    );
    return Padding(
      // `marginBottom: 16`, `:626`.
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        key: FactPage.discoveredKey,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          // `linear-gradient(135deg, ${cat.color}18, transparent)` und
          // `1px solid ${cat.color}30`, `:625-626`.
          gradient: LinearGradient(
            begin: gradient.begin,
            end: gradient.end,
            colors: <Color>[
              look.color.withAlpha(0x18),
              look.color.withAlpha(0),
            ],
          ),
          border: Border.fromBorderSide(
            BorderSide(color: look.color.withAlpha(0x30)),
          ),
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        child: Row(
          children: <Widget>[
            const ExcludeSemantics(
              child: Text('🎉', style: TextStyle(fontSize: 28)),
            ),
            // `gap: 12`, `:624`.
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    strings.text('fact.discovered'),
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 15,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    strings.text('fact.inTravelBook'),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 13,
                      color: palette.ink3,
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

  /// Ein Absatz mit Zitat-Hochziffern, `:407`.
  Widget _paragraph(String? text, FactDetailPalette palette, int sourceCount) {
    final TextStyle bodyStyle = FactTypography.bodyText.copyWith(
      fontSize: 15,
      height: 1.65,
      color: palette.ink2,
    );
    return Padding(
      // `margin: '0 0 10px'`, `:407`.
      padding: const EdgeInsets.only(bottom: 10),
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
        style: FactTypography.mono.copyWith(
          fontSize: 10,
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
          ? GestureDetector(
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
  void _jumpToSources() {
    final BuildContext? target = _sourcesAnchor.currentContext;
    if (target == null) {
      return;
    }
    unawaited(
      Scrollable.ensureVisible(
        target,
        alignment: 0.5,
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
  Widget _sourcesCard(
    List<FactSource> sources,
    FactDetailPalette palette,
    AppStrings strings,
  ) {
    return Container(
      key: FactPage.sourcesKey,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border.fromBorderSide(BorderSide(color: palette.border)),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
      ),
      child: Column(
        key: _sourcesAnchor,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            // `textTransform: 'uppercase'`, `:479`.
            strings.text('fact.sources').toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontSize: 9,
              color: palette.ink3,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 6),
          for (final (int index, FactSource source) in sources.indexed) ...[
            if (index > 0) const SizedBox(height: 5),
            _sourceRow(index, source, palette),
          ],
        ],
      ),
    );
  }

  /// `:482-494`, ohne die Verlinkung. Begründung in `fact_sources.dart`.
  Widget _sourceRow(int index, FactSource source, FactDetailPalette palette) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        ConstrainedBox(
          // `width: 18, flexShrink: 0`, `:483`. Als Mindestbreite und nicht
          // als feste: bei doppelter Systemschrift passt "[10]" sonst nicht
          // mehr hinein, und CSS hätte an dieser Stelle dasselbe Problem, nur
          // ohne mitwachsende Schrift.
          constraints: const BoxConstraints(minWidth: 18),
          child: Text(
            '[${index + 1}]',
            style: FactTypography.mono.copyWith(
              fontSize: 9,
              color: palette.ink3,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            source.name,
            style: FactTypography.bodyText.copyWith(
              fontSize: 13,
              height: 1.4,
              // `q.url ? cat.color : (q.missing ? ink3 : ink2)`, `:486` und
              // `:490`. Ohne Verlinkung bleiben die beiden hinteren Fälle.
              color: source.missing ? palette.ink3 : palette.ink2,
              // `fontStyle: q.missing ? 'italic' : 'normal'`, `:490`.
              //
              // **Nicht gemessen, ob daraus auf dem Schirm eine Schräge
              // wird:** `pubspec.yaml` führt für DM Sans nur Regular, Medium
              // und SemiBold, keinen kursiven Schnitt, und ob die Engine
              // für eine eigene Schriftfamilie eine Kursive nachbildet, ist
              // hier nicht nachgeprüft. Die Zeile steht trotzdem, weil sie
              // der Quelle entspricht und mit einem kursiven Schnitt sofort
              // wirkt. Tragendes Unterscheidungsmerkmal ist die blassere
              // Farbe eine Zeile darüber, und die ist gemessen.
              fontStyle: source.missing ? FontStyle.italic : FontStyle.normal,
            ),
          ),
        ),
      ],
    );
  }
}

/// Die Klammern, mit denen die Pipeline Bildunterschriften schreibt,
/// `/^\[\s*|\s*\]$/g` in `screen-fact.jsx:420`.
final RegExp _pipelineBrackets = RegExp(r'^\[\s*|\s*\]$');

/// `#RRGGBB` in eine Farbe, oder `null`.
///
/// Der Mapper lässt in `Fact.heroColors` nur Hex-Werte durch, dieser Weg ist
/// also der Normalfall und keine Rettung.
Color? _hexColor(String value) {
  if (value.length != 7 || !value.startsWith('#')) {
    return null;
  }
  final int? rgb = int.tryParse(value.substring(1), radix: 16);
  if (rgb == null) {
    return null;
  }
  return Color(0xFF000000 | rgb);
}
