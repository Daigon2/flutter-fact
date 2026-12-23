/// Der Reiseführer, `02_Frontend/app/screen-wallet.jsx`.
///
/// ## Warum dieser Bildschirm `collection` gehört und nicht `library`
///
/// `lib/features/README.md` kennt kein Feature `library`: alles kommt in den
/// Wallet, also das Bücherregal mit den gesammelten Fakten, und `collection`
/// besitzt diesen Bildschirm. Die Münzen gehen ins Profil, sie
/// gehören `progression`. Siehe ADR-006.
///
/// ## Drei Zustände, eine Route
///
/// Der Kopf von `screen-wallet.jsx` nennt drei Zustände: Bibliothek,
/// Stadt-Band und Lesemodus. Der Code hält vier, und das ist die Zählung, die
/// stimmt: `view` kennt `library`, `cover`, `chapters` und `reader`
/// (`:1868-1905`). Alle vier sind gebaut.
///
/// **Der Wechsel ist Zustand und keine zweite Route.** `WalletScreen` hält
/// `view` und `cityKey` als React-State (`:1834-1835`), und E-25 hat die
/// öffentliche Routenfläche auf sieben Pfade festgelegt. Dieselbe Bauform wie
/// `ChallengesPage`, die den Assistenten und den Startpunkt-Picker ebenfalls
/// als zwei Zustände eines Reiters trägt.
///
/// Die Quelle merkt sich `cityKey` **über den Wechsel hinaus** und belegt ihn
/// mit der ersten Stadt des Regals vor. Hier ist `null` der Zustand
/// „Bibliothek". Den einzigen Fall, in dem die Stadt von außen gesetzt werden
/// muss, bringt der Lesemodus mit (`openFact` schaltet auf die Stadt des
/// geöffneten Fakts, `:1848-1852`), und der setzt sie selbst.
///
/// ## Ein Teil fehlt, und das ist keine Bequemlichkeit
///
/// Die **Weiterlesen-Pille** (`:899-912`) hängt an `Storage.getLastRead()`,
/// also an einem Leseverlauf mit Zeitstempeln. Den gibt es nicht:
/// `CollectedFactsStore` speichert Kennungen in Sammelreihenfolge, ohne Zeit.
/// Auch hier zeigt die Quelle die Pille nur bei `{lastFact && …}`.
///
/// Eine Trophäenzeile gibt es nicht: die Quelle zeigt Medaillen an ihrer
/// Stelle (`medalSlot`, ab `daf6dc0`), die Zahl in der Kopfkarte auch (P23).
///
/// ## Der Fehlschlag zeigt ein leeres Regal und sagt, warum
///
/// Scheitert das Laden der Fakten, bleibt in der PWA `window.FACTS` leer
/// (`app.jsx:227` fängt den Fehler ab), und das Regal zeigt zwei Reihen
/// Leerplätze. Hier steht ein Satz mit einem Knopf darüber (E-141), sonst
/// sähe es aus, als wäre nichts gesammelt.
///
/// ## Die 52 Pixel oben fehlen mit Grund
///
/// Die Quelle setzt `paddingTop: 52` (`:803`), und das ist dort die Höhe ihrer
/// festen Kopfleiste. Dieser Reiter hat keine, die Zahl wäre also eine leere
/// Fläche. Genommen wird das Sicherheitsgebiet des Geräts; der Innenabstand
/// der Kopfkarte steht an ihr selbst.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_header_card.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_saved_section.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_shelf_view.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Reiter mit den gesammelten Fakten.
class CollectionPage extends ConsumerStatefulWidget {
  /// Erzeugt den Reiseführer.
  const CollectionPage({
    this.overviewRequests = 0,
    this.ownRank,
    this.onOpenRanking,
    this.onOpenUncollected,
    this.todaySlot,
    this.medalsEarned = 0,
    this.medalSlot,
    this.myStoriesSlot,
    this.sealedCities = const <String>{},
    this.onFindOnMap,
    this.introCities = const <String>{},
    this.onReplayIntro,
    this.readSlotFor,
    this.moderation,
    this.currentCityKey,
    super.key,
  });

  /// „Auf der Karte suchen“ aus der Lücken-Zeile (P63), mit dem Bandschlüssel.
  /// Wohin die Karte fliegt, weiß die App-Komposition.
  final ValueChanged<String>? onFindOnMap;

  /// Bandschlüssel der Städte mit Willkommens-Intro (P63). Die Intros gehören
  /// `city`; die App-Komposition reicht die Schlüssel hinein (Regel 8).
  final Set<String> introCities;

  /// Spielt das Intro einer Stadt noch einmal ab (P63).
  final ValueChanged<String>? onReplayIntro;

  /// „Schon gelesen“ für einen Band (P63), `null` für keinen. Gehört `daily`.
  final Widget? Function(String cityKey)? readSlotFor;

  /// Melden und Blockieren unter der Buchseite (P97), oder `null`. Gehört
  /// `moderation`; die App-Komposition reicht es hinein (Regel 8), wie in
  /// die Akte.
  final Widget? Function(Fact fact)? moderation;

  /// Der Bandschlüssel der Stadt, die die Karte gerade zeigt. Ihr Buch steht im
  /// Regal, solange noch nichts gesammelt ist (P123). Gehört `city`.
  final String? currentCityKey;

  /// Wie oft der Reisebuch-Tab erneut angetippt wurde, während er aktiv war.
  ///
  /// Steigt der Wert, geht die Seite in die Bibliothek zurück: Lesemodus und
  /// Band zu, wie `screen-wallet.jsx:1744-1754` auf `fact-tab-reselect`
  /// reagiert (P32). Die Zahl selbst bedeutet nichts, nur ihre Änderung. Ein
  /// Neuaufbau mit demselben Wert, etwa nach einem Sprachwechsel, lässt den
  /// offenen Band stehen.
  final int overviewRequests;

  /// Der eigene Platz in der Rangliste, `null` ohne Platz (P10).
  final int? ownRank;

  /// Der Tipp auf den Platz.
  final VoidCallback? onOpenRanking;

  /// Öffnet einen gemerkten, noch nicht gesammelten Fakt (P09c). Das Reisebuch
  /// zeigt nur Gesammeltes, der Rest steht in der Akte über der Karte.
  final ValueChanged<Fact>? onOpenUncollected;

  /// Die Zeile unter dem Kopf, `DailyTodayRow` (P22,
  /// `screen-wallet.jsx:916-922`). Die App-Komposition reicht sie hinein, weil
  /// das Reisebuch `daily` nicht kennen darf (Regel 8).
  final Widget? todaySlot;

  /// Wie viele Medaillen verdient sind, für die Kopfkarte (P23).
  /// `null`, solange sie unbekannt sind (P117).
  final int? medalsEarned;

  /// Die Medaillen unter den Gemerkten, `screen-wallet.jsx:1169-1175`. Sie
  /// gehören `progression`; die App-Komposition reicht sie hinein (Regel 8).
  /// Sie ersetzen die Trophäenzeile, wie in der Quelle seit `daf6dc0`.
  final Widget? medalSlot;

  /// „Meine Geschichten“ unter den Gemerkten, `screen-wallet.jsx:1134-1166`
  /// (P66). Sie gehören `creator`; die App-Komposition reicht sie hinein.
  final Widget? myStoriesSlot;

  /// Bandschlüssel der Städte mit Stadtsiegel, für den Stempel am Deckel
  /// (P62). Vom Server über die App-Komposition (Regel 8).
  final Set<String> sealedCities;

  /// Die Kennung des Medaillenbereichs, für Tests.
  static const Key medalsKey = Key('library-medals');

  /// Die Kennung des Ladekreises, für Tests.
  static const Key loadingKey = Key('library-loading');

  /// Lädt die Fakten noch einmal (E-141).
  static const Key retryKey = Key('library-retry');

  /// Die Kennung der Bildlaufliste, für Tests.
  static const Key scrollKey = Key('library-scroll');

  @override
  ConsumerState<CollectionPage> createState() => _CollectionPageState();
}

/// Welcher der drei Zustände sichtbar ist, `view` in der Quelle (`:1834`).
enum _LibraryView {
  /// Das Regal.
  library,

  /// Der Buchdeckel einer Stadt.
  cover,

  /// Das Inhaltsverzeichnis einer Stadt.
  chapters,

  /// Die Buchseite eines Fakts.
  reader,
}

class _CollectionPageState extends ConsumerState<CollectionPage> {
  /// Der offene Band, oder `null` für die Bibliothek.
  String? _openCityKey;

  /// Der sichtbare Zustand.
  ///
  /// Zwei Felder statt einem: die Quelle hält `view` und `cityKey` ebenfalls
  /// getrennt (`:1834-1835`), und der Weg vom Inhaltsverzeichnis zurück führt
  /// auf den Deckel **derselben** Stadt. Ein einziges Feld müsste die Stadt
  /// dabei mitschleppen.
  _LibraryView _view = _LibraryView.library;

  /// Welcher Fakt im Lesemodus offen ist, als Zahlwert seiner Kennung.
  ///
  /// `null` heißt „der erste der Folge". Die Kapitelliste kann ihn nicht
  /// mitgeben: welcher Fakt der erste ist, hängt an der Sortierung der
  /// gesammelten Fakten, und die kennt erst der Lesemodus.
  int? _readerFactId;

  /// In welchem Kapitel geblättert wird, oder `null` für den ganzen Band.
  ///
  /// Das ist `ctx` der Quelle (`:1837`, `{ type: 'chapter', cat }` in `:1727`).
  /// Getrennt von [_readerFactId], weil Blättern den Fakt ändert und den
  /// Zusammenhang nicht.
  String? _readerCategoryKey;

  /// Kam der Lesemodus aus „Gemerkt“? Dann führt Zurück in die Bibliothek.
  /// `readerReturn` der Quelle.
  bool _readerFromSaved = false;

  void _openSaved(Fact fact, {required bool isCollected}) {
    final String? cityKey = libraryCityKeyOf(fact);
    if (!isCollected || cityKey == null) {
      widget.onOpenUncollected?.call(fact);
      return;
    }
    setState(() {
      _openCityKey = cityKey;
      _readerCategoryKey = null;
      _readerFactId = fact.id.value;
      _readerFromSaved = true;
      _view = _LibraryView.reader;
    });
  }

  @override
  void didUpdateWidget(CollectionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.overviewRequests != widget.overviewRequests) {
      // Kein `setState`: `didUpdateWidget` läuft unmittelbar vor `build`.
      _openCityKey = null;
      _view = _LibraryView.library;
      _readerFactId = null;
      _readerCategoryKey = null;
      _readerFromSaved = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    // P44d: mit Einband. Regal, Deckel, Kapitel und Leser bekommen ihre
    // Farben von hier, die Aufnäher der Figur nicht.
    final AsyncValue<List<LibraryVolume>> shelf = ref.watch(
      libraryShownShelfProvider,
    );
    final List<LibraryVolume>? volumes = shelf.value;

    // Der Kreis dreht sich nur bis zum ersten Fehlschlag (E-141). Das Regal
    // selbst meldet ihn erst, wenn Riverpod alle Wiederholungen aufgibt.
    final bool failed = ref.watch(
      allFactsProvider.select((AsyncValue<List<Fact>> facts) => facts.hasError),
    );
    if (volumes == null && shelf.isLoading && !failed) {
      return ColoredBox(
        color: colors.bg,
        child: const Center(
          child: CircularProgressIndicator(key: CollectionPage.loadingKey),
        ),
      );
    }

    final String? openKey = _openCityKey;
    if (openKey != null) {
      // Der Band kann verschwinden, während er offen ist: ein Neuladen ohne
      // seine Fakten lässt ihn aus dem Regal fallen. Dann führt der Weg
      // zurück in die Bibliothek, statt ein Cover ohne Band zu zeichnen.
      final LibraryVolume? open = volumes
          ?.where((LibraryVolume v) => v.cityKey == openKey)
          .firstOrNull;
      if (open != null) {
        return switch (_view) {
          _LibraryView.reader => _reader(open),
          _LibraryView.chapters => _chapters(open),
          _LibraryView.cover || _LibraryView.library => _cover(open),
        };
      }
    }

    return _library(colors, volumes);
  }

  Widget _library(FactColors colors, List<LibraryVolume>? volumes) {
    final shelf = libraryShelfSplit(
      volumes ?? const <LibraryVolume>[],
      currentCityKey: widget.currentCityKey,
    );
    return ColoredBox(
      color: colors.bg,
      child: SafeArea(
        child: SingleChildScrollView(
          key: CollectionPage.scrollKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              LibraryHeaderCard(
                collectedCount: ref.watch(collectedFactCountProvider),
                cityCount: ref.watch(knownCityCountProvider),
                rank: widget.ownRank,
                onRankTap: widget.onOpenRanking,
                medalsEarned: widget.medalsEarned,
              ),
              ?widget.todaySlot,
              if (volumes == null) _loadFailed(colors),
              LibraryShelfView(
                volumes: shelf.onShelf,
                moreVolumes: shelf.more,
                onOpenVolume: (LibraryVolume volume) => setState(() {
                  _openCityKey = volume.cityKey;
                  _view = _LibraryView.cover;
                }),
              ),
              LibrarySavedSection(onOpen: _openSaved),
              ?widget.myStoriesSlot,
              if (widget.medalSlot case final Widget medals)
                Padding(
                  key: CollectionPage.medalsKey,
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  child: medals,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ohne diesen Satz sähe das leere Regal aus, als wäre nichts gesammelt.
  Widget _loadFailed(FactColors colors) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.text('library.loadFailed'),
            style: FactTypography.bodyText.copyWith(
              fontSize: 14,
              height: 1.45,
              color: colors.ink2,
            ),
          ),
          TextButton(
            key: CollectionPage.retryKey,
            onPressed: () => ref.invalidate(allFactsProvider),
            child: Text(strings.text('creator.locationRetry')),
          ),
        ],
      ),
    );
  }

  Widget _cover(LibraryVolume volume) {
    // Die Kapitelzahl ist eine zweite Abfrage über dieselben Fakten. Solange
    // sie lädt, steht auf der Kachel eine Null; das Cover wartet **nicht**,
    // weil sonst der ganze Deckel für eine von drei Zahlen flackerte.
    final List<LibraryChapter> chapters =
        ref.watch(libraryChaptersProvider(volume.cityKey)).value ??
        const <LibraryChapter>[];

    void toShelf() => setState(() {
      _openCityKey = null;
      _view = _LibraryView.library;
    });
    return _step(
      onBack: toShelf,
      child: SafeArea(
        child: LibraryCoverView(
          volume: volume,
          startedChapters: chapters
              .where((LibraryChapter chapter) => chapter.isStarted)
              .length,
          sealed: widget.sealedCities.contains(volume.cityKey),
          onFindOnMap: _findOnMap(volume),
          onReplayIntro: switch ((
            widget.onReplayIntro,
            widget.introCities.contains(volume.cityKey),
          )) {
            (final ValueChanged<String> replay, true) => () => replay(
              volume.cityKey,
            ),
            _ => null,
          },
          readSlot: widget.readSlotFor?.call(volume.cityKey),
          onBack: toShelf,
          onOpenChapters: () => setState(() => _view = _LibraryView.chapters),
        ),
      ),
    );
  }

  /// Eine Stufe im Buch. Die Stufen sind Zustand und keine Routen; ohne den
  /// [PopScope] schloss die Zurück-Taste von Android hier die App (P115).
  Widget _step({required VoidCallback onBack, required Widget child}) =>
      PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, _) {
          if (!didPop) {
            onBack();
          }
        },
        child: child,
      );

  VoidCallback? _findOnMap(LibraryVolume volume) =>
      switch (widget.onFindOnMap) {
        final ValueChanged<String> find => () => find(volume.cityKey),
        null => null,
      };

  void _toCover() => setState(() => _view = _LibraryView.cover);

  Widget _chapters(LibraryVolume volume) => _step(
    onBack: _toCover,
    child: SafeArea(
      child: LibraryChaptersView(
        volume: volume,
        // Auch hier ohne Warten, und mit demselben Grund wie beim Cover: die
        // Fakten liegen schon geladen da, `libraryChaptersProvider` rechnet nur
        // eine Schleife darüber. Ein Ladekreis für eine Rechnung im
        // Mikrosekundenbereich wäre ein Flackern und keine Rückmeldung.
        chapters:
            ref.watch(libraryChaptersProvider(volume.cityKey)).value ??
            const <LibraryChapter>[],
        onBack: _toCover,
        onFindOnMap: _findOnMap(volume),
        onOpenChapter: (String categoryKey) => setState(() {
          _readerCategoryKey = categoryKey;
          // Ohne Fakt: der Lesemodus nimmt den ersten seiner Folge. Was der
          // erste ist, steht in `libraryReaderOrder`.
          _readerFactId = null;
          _view = _LibraryView.reader;
        }),
      ),
    ),
  );

  /// Die Buchseite.
  ///
  /// ## Zwei Wege führen zurück auf die Kapitelliste, und beide sind hier
  ///
  /// Der eine ist der Zurück-Knopf. Der andere ist der Fall, dass die Seite
  /// **unter dem Leser verschwindet**: der Sammelzustand ist ein Notifier, die
  /// Folge enthält nur Gesammeltes, und ein zurückgenommener Fakt fällt heraus.
  /// Dann gibt `libraryReaderPageOf` `null` zurück, und statt einer leeren
  /// Buchseite steht wieder das Inhaltsverzeichnis da.
  ///
  /// **Der Zustand wird dabei nicht umgeschrieben**, es wird nur etwas anderes
  /// gezeichnet. Ein `setState` mitten im Bildaufbau wäre ein Fehler, und die
  /// nächste Berührung des Bildschirms räumt ohnehin auf.
  /// Die Seite, die zuletzt als gelesen gemeldet wurde.
  int? _readFactId;

  /// Meldet die aufgeschlagene Seite für die Lese-Serie (P60), wie `markRead`
  /// in `screen-wallet.jsx:1198`.
  ///
  /// Nach dem Bildaufbau und nicht in ihm: ein Provider, der sich mitten im
  /// `build` ändert, ist in Riverpod ein Fehler. Je Seite einmal, damit ein
  /// Neuaufbau derselben Seite nichts anstößt.
  void _noteRead(int factId) {
    if (_readFactId == factId) {
      return;
    }
    _readFactId = factId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      reportDetached(
        ref.read(readDaysProvider.notifier).markRead(),
        origin: 'collection.reader.read',
      );
    });
  }

  Widget _reader(LibraryVolume volume) {
    final List<Fact> order = ref.watch(
      libraryReaderOrderProvider(
        LibraryReaderKey(
          cityKey: volume.cityKey,
          categoryKey: _readerCategoryKey,
        ),
      ),
    );
    final int? factId = _readerFactId ?? order.firstOrNull?.id.value;
    final LibraryReaderPage? page = factId == null
        ? null
        : libraryReaderPageOf(order: order, factId: factId);

    if (page == null) {
      return _chapters(volume);
    }
    _noteRead(page.fact.id.value);

    void close() => setState(() {
      _readerFactId = null;
      _readerCategoryKey = null;
      if (_readerFromSaved) {
        _readerFromSaved = false;
        _openCityKey = null;
        _view = _LibraryView.library;
      } else {
        _view = _LibraryView.chapters;
      }
    });
    return _step(
      onBack: close,
      child: LibraryReaderView(
        volume: volume,
        page: page,
        onBack: close,
        onOpenFact: (FactId id) => setState(() => _readerFactId = id.value),
        moderation: widget.moderation,
      ),
    );
  }
}
