import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/data/key_value_place_question_store.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_section.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../fake_place_question_server.dart';

/// Eine App rund um einen [FakePlaceQuestionServer], mit wechselbarem Konto.
class PlaceQuestionApp {
  PlaceQuestionApp(this.server, this.factId, {this.account});

  final FakePlaceQuestionServer server;
  final int factId;
  String? account;
  AppLanguage language = AppLanguage.de;
  bool isDark = false;
  bool isCollectedHere = true;
  KeyValueStore device = InMemoryKeyValueStore();

  /// Wie weit die Uhr des Geräts falsch geht.
  Duration clockError = Duration.zero;

  /// Ob ein Link aufgeht.
  bool linksOpen = true;

  int signIns = 0;
  int kioskVisits = 0;
  int resyncs = 0;
  final List<Uri> opened = <Uri>[];

  /// Die Geschichten, zu denen im Buch geblättert wurde.
  final List<int> turnedTo = <int>[];
  late GoRouter router;
  late ProviderContainer container;
  late final NotifierProvider<_Session, String?> _session =
      NotifierProvider<_Session, String?>(() => _Session(account));

  void signIn(String? name) =>
      container.read(_session.notifier).become(account = name);

  Fact fact(int id) => Fact(
    id: FactId(id),
    categoryId: 'arch',
    content: FactText(
      title: 'Der Turm $id',
      body: 'Er steht seit 1488 schief.',
      source: 'Stadtarchiv',
    ),
    heroColors: const <String>['#2C1810', '#0E0A06'],
  );

  List<Override> get overrides => <Override>[
    languagePreferenceStoreProvider.overrideWithValue(
      InMemoryLanguagePreferenceStore(language),
    ),
    audioModeStoreProvider.overrideWithValue(
      InMemoryAudioModeStore(enabled: false),
    ),
    linkOpenerProvider.overrideWithValue(_Opener(this)),
    placeQuestionAccountProvider.overrideWith((ref) => ref.watch(_session)),
    placeQuestionRepositoryProvider.overrideWith(
      (ref) => server.user(ref.watch(_session)),
    ),
    placeQuestionStoreProvider.overrideWithValue(
      KeyValuePlaceQuestionStore(device),
    ),
    placeQuestionClockProvider.overrideWithValue(
      () => server.now.add(clockError),
    ),
    placeQuestionCollectedHereProvider.overrideWith(
      (ref, id) => isCollectedHere,
    ),
    placeQuestionResyncProvider.overrideWithValue(() => resyncs++),
    factByIdProvider(FactId(factId)).overrideWith((ref) => fact(factId)),
    collectedFactsStoreProvider.overrideWithValue(
      InMemoryCollectedFactsStore(<FactId>[
        if (isCollectedHere) FactId(factId),
      ]),
    ),
  ];

  /// Öffnet die Akte, mit [inBook] die Buchseite, oder [home].
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 1600),
    double textScale = 1,
    bool inBook = false,
    bool settle = true,
    Widget? home,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) =>
              Scaffold(body: home ?? (inBook ? _BookPage(this) : _factPage())),
        ),
        GoRoute(
          path: '/login',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Text('ANMELDUNG')),
        ),
      ],
    );
    addTearDown(router.dispose);
    container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: isDark ? FactTheme.dark() : FactTheme.light(),
          routerConfig: router,
          // Wie `app.dart`: Datum und Uhrzeit in der App-Sprache.
          locale: Locale(language.code),
          supportedLocales: const <Locale>[Locale('de'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Widget section(int id, Color accent) => PlaceQuestionSection(
    key: ValueKey<int>(id),
    factId: id,
    accent: accent,
    onSignIn: () {
      signIns++;
      unawaited(router.push<void>('/login'));
    },
    onOpenKiosk: () => kioskVisits++,
  );

  Widget _factPage() => FactPage(
    factId: FactId(factId),
    collectGate: FactCollectGate.tooFar,
    collectReward: const FactCollectReward(coins: 10, xp: 50),
    onCollect: () {},
    placeQuestions: (Fact fact) =>
        section(fact.id.value, const Color(0xFF7B4FBF)),
  );
}

/// Zwei Seiten eines Buchs: die Geschichte und ihre Nachbarin.
class _BookPage extends StatefulWidget {
  const _BookPage(this.app);

  final PlaceQuestionApp app;

  @override
  State<_BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<_BookPage> {
  late int _shown = widget.app.factId;

  @override
  Widget build(BuildContext context) {
    final Fact first = widget.app.fact(widget.app.factId);
    final Fact second = widget.app.fact(widget.app.factId + 1);
    final bool isFirst = _shown == first.id.value;
    return LibraryReaderView(
      volume: LibraryVolume(
        cityKey: 'muenchen',
        name: 'München',
        palette: (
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
        hasOwnPalette: true,
        collected: 2,
        total: 20,
      ),
      page: LibraryReaderPage(
        fact: isFirst ? first : second,
        number: isFirst ? 1 : 2,
        count: 2,
        previous: isFirst ? null : first,
        next: isFirst ? second : null,
      ),
      onOpenFact: (FactId id) {
        widget.app.turnedTo.add(id.value);
        setState(() => _shown = id.value);
      },
      placeQuestions: (Fact fact, Color accent) =>
          widget.app.section(fact.id.value, accent),
    );
  }
}

class _Session extends Notifier<String?> {
  _Session(this._start);

  final String? _start;

  @override
  String? build() => _start;

  void become(String? account) => state = account;
}

class _Opener implements LinkOpener {
  _Opener(this.app);

  final PlaceQuestionApp app;

  @override
  Future<bool> open(Uri address) async {
    app.opened.add(address);
    return app.linksOpen;
  }
}
