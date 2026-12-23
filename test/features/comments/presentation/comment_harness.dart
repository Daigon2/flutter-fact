import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/data/key_value_comment_stores.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_reactions.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_section.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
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

import '../fake_comment_server.dart';

/// Die Geschichte in allen Tests der Oberfläche.
const int storyId = 7;

/// Eine App rund um einen [FakeCommentServer], mit wechselbarem Konto.
class CommentApp {
  CommentApp(this.server, {this.account});

  final FakeCommentServer server;
  String? account;
  AppLanguage language = AppLanguage.de;
  bool isDark = false;
  bool isCollected = true;
  bool isSyncing = false;
  FactCollectGate gate = FactCollectGate.tooFar;
  KeyValueStore device = InMemoryKeyValueStore();

  /// Was die Namenswahl tut.
  Future<bool> Function() onPickName = () async => false;

  int signIns = 0;
  int resyncs = 0;
  final List<(String, int?)> coins = <(String, int?)>[];
  final List<Uri> opened = <Uri>[];
  late GoRouter router;
  late ProviderContainer container;
  late final NotifierProvider<_Session, String?> _session =
      NotifierProvider<_Session, String?>(() => _Session(account));

  void signIn(String? name) =>
      container.read(_session.notifier).become(account = name);

  List<Override> get overrides => <Override>[
    languagePreferenceStoreProvider.overrideWithValue(
      InMemoryLanguagePreferenceStore(language),
    ),
    audioModeStoreProvider.overrideWithValue(
      InMemoryAudioModeStore(enabled: false),
    ),
    linkOpenerProvider.overrideWithValue(_Opener(opened)),
    commentAccountProvider.overrideWith((ref) => ref.watch(_session)),
    commentOwnNameProvider.overrideWith(
      (ref) => server.accounts[ref.watch(_session)]?.username,
    ),
    commentRepositoryProvider.overrideWith(
      (ref) => server.asUser(ref.watch(_session)),
    ),
    commentReviewRepositoryProvider.overrideWith(
      (ref) => server.asReviewer(ref.watch(_session)),
    ),
    commentDraftStoreProvider.overrideWithValue(
      KeyValueCommentDraftStore(device),
    ),
    guestLikeStoreProvider.overrideWithValue(KeyValueGuestLikeStore(device)),
    commentCoinsProvider.overrideWithValue(
      (String account, int? balance) => coins.add((account, balance)),
    ),
    commentCollectedHereProvider.overrideWith((ref, id) => isCollected),
    commentCollectionSyncingProvider.overrideWith((ref) => isSyncing),
    commentResyncProvider.overrideWithValue(() => resyncs++),
    factByIdProvider(const FactId(storyId)).overrideWith(
      (ref) => Fact(
        id: const FactId(storyId),
        categoryId: 'arch',
        content: const FactText(
          title: 'Der Turm',
          body: 'Er steht seit 1488 schief.',
          source: 'Stadtarchiv',
        ),
        heroColors: const <String>['#2C1810', '#0E0A06'],
      ),
    ),
    collectedFactsStoreProvider.overrideWithValue(
      InMemoryCollectedFactsStore(<FactId>[
        if (isCollected) const FactId(storyId),
      ]),
    ),
  ];

  /// Baut [routes], ab Werk nur die Akte.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool settle = true,
    List<RouteBase>? routes,
    String at = '/',
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    router = GoRouter(
      initialLocation: at,
      routes:
          routes ??
          <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext context, GoRouterState state) =>
                  factPage(),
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

  Widget factPage() => Scaffold(
    body: FactPage(
      factId: const FactId(storyId),
      userPosition: null,
      collectGate: gate,
      collectReward: const FactCollectReward(coins: 10, xp: 50),
      onCollect: () {},
      reactions: (Fact fact, VoidCallback onJump) =>
          CommentReactions(factId: fact.id.value, onJump: onJump),
      conversation: (Fact fact) => CommentSection(
        factId: fact.id.value,
        accent: FactCategory.ofId(fact.categoryId).color,
        onSignIn: () {
          signIns++;
          unawaited(router.push<void>('/login'));
        },
        onPickName: () => onPickName(),
        actions: (Comment comment) => Text('MELDEN ${comment.id}'),
      ),
    ),
  );
}

class _Session extends Notifier<String?> {
  _Session(this._start);

  final String? _start;

  @override
  String? build() => _start;

  void become(String? account) => state = account;
}

class _Opener implements LinkOpener {
  _Opener(this.opened);

  final List<Uri> opened;

  @override
  Future<bool> open(Uri address) async {
    opened.add(address);
    return true;
  }
}
