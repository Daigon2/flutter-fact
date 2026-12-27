import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Der Router, der nach dem Abräumen durch Android nur einfache Seiten wieder
/// öffnet (P121, E-697).
///
/// Android hebt den Stand der App auf, wenn es sie aus dem Speicher räumt.
/// go_router schreibt darin den ganzen Stapel auf; [RestoredPagesParser] nimmt
/// davon nur, was hier steht. Wem der Stand gehört, prüft [RestoredForAccount].
final appRouterConfigProvider = Provider<RouterConfig<RouteMatchList>>((ref) {
  final GoRouter router = ref.watch(appRouterProvider);
  return RouterConfig<RouteMatchList>(
    routeInformationProvider: router.routeInformationProvider,
    routeInformationParser: RestoredPagesParser(router.routeInformationParser),
    routerDelegate: router.routerDelegate,
    backButtonDispatcher: router.backButtonDispatcher,
  );
});

/// Ob die Seite [path] nach dem Abräumen wieder aufgeht.
///
/// Eine Liste der erlaubten und nicht der verbotenen Seiten: eine neue Route
/// kommt erst dazu, wenn jemand daran gedacht hat. Eine angefangene Jagd oder
/// Runde und der Entwurf im Creator haben eigene Speicher und eigene Wege
/// zurück. Kauf und Feier sind Dialoge und kommen nie wieder.
bool isRestoredPage(String path) {
  final List<String> parts = Uri.parse(path).pathSegments;
  return path == const SplashRoute().location ||
      path == const MapRoute().location ||
      path == const DiscoverRoute().location ||
      path == const CollectionRoute().location ||
      path == const ChallengesRoute().location ||
      path == const ProfileRoute().location ||
      path == const KioskRoute().location ||
      path == const SignupRoute().location ||
      (parts.length == 3 && parts.first == 'map' && parts[1] == 'fact') ||
      (parts.length == 3 && parts.first == 'puzzle');
}

/// Wirft den aufgehobenen Stand weg, wenn er einem anderen gehört: endete die
/// Sitzung, während die App abgeräumt war, stünde sonst die Seite eines Kontos
/// vor einem Gast oder vor dem nächsten Konto.
class RestoredForAccount extends StatelessWidget {
  /// Erzeugt ihn um die ganze App.
  const RestoredForAccount({
    required this.account,
    required this.child,
    super.key,
  });

  /// `MaterialApp.restorationScopeId` in [child].
  static const String pagesId = 'pages';

  /// Wer angemeldet ist, `null` für einen Gast.
  final String? account;

  /// Die App.
  final Widget child;

  @override
  Widget build(BuildContext context) => RootRestorationScope(
    restorationId: 'app',
    child: _Owner(account: account, child: child),
  );
}

class _Owner extends StatefulWidget {
  const _Owner({required this.account, required this.child});

  final String? account;
  final Widget child;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> with RestorationMixin {
  final RestorableStringN _account = RestorableStringN(null);

  @override
  String? get restorationId => 'owner';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_account, 'account');
    if (_account.value != widget.account) {
      _account.value = widget.account;
      RestorationScope.maybeOf(
        context,
      )?.claimChild(RestoredForAccount.pagesId, debugOwner: this).dispose();
    }
  }

  /// Wer sich in der laufenden App an- oder abmeldet, nimmt die offene Seite
  /// mit.
  @override
  void didUpdateWidget(_Owner oldWidget) {
    super.didUpdateWidget(oldWidget);
    _account.value = widget.account;
  }

  @override
  void dispose() {
    _account.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Lässt vom aufgehobenen Stapel nur stehen, was [isRestoredPage] erlaubt.
class RestoredPagesParser extends RouteInformationParser<RouteMatchList> {
  /// Erzeugt ihn um den Parser von go_router.
  RestoredPagesParser(this._router);

  final RouteInformationParser<RouteMatchList> _router;

  /// Nur die erste Anfrage kann aus dem Aufgehobenen kommen. Später liest
  /// go_router denselben Stand bei jedem `refresh()` ein, etwa beim Anmelden,
  /// und dann muss jede Seite stehen bleiben.
  bool _hasStarted = false;

  @override
  Future<RouteMatchList> parseRouteInformationWithDependencies(
    RouteInformation routeInformation,
    BuildContext context,
  ) {
    final Future<RouteMatchList> parsed = _router
        .parseRouteInformationWithDependencies(routeInformation, context);
    final Object? state = routeInformation.state;
    final bool isStart = !_hasStarted;
    _hasStarted = true;
    // Ohne etwas Aufgehobenes steht hier der Startort von go_router.
    if (!isStart || state == null || state is RouteInformationState) {
      return parsed;
    }
    return parsed.then((RouteMatchList stack) {
      if (stack.isError || !isRestoredPage(stack.uri.path)) {
        return context.mounted
            ? _router.parseRouteInformationWithDependencies(
                RouteInformation(uri: Uri.parse(const MapRoute().location)),
                context,
              )
            : stack;
      }
      // Was über einer ausgelassenen Seite lag, gehörte zu ihr.
      return _pushed(stack.matches)
          .skipWhile(
            (ImperativeRouteMatch page) =>
                isRestoredPage(page.matches.uri.path),
          )
          .fold<RouteMatchList>(
            stack,
            (RouteMatchList left, ImperativeRouteMatch page) =>
                left.remove(page),
          );
    });
  }

  /// Die Seiten, die mit `push` darüberliegen, auch die in einem Tab.
  static List<ImperativeRouteMatch> _pushed(List<RouteMatchBase> matches) =>
      <ImperativeRouteMatch>[
        for (final RouteMatchBase match in matches)
          if (match is ImperativeRouteMatch)
            match
          else if (match is ShellRouteMatch)
            ..._pushed(match.matches),
      ];

  @override
  Future<RouteMatchList> parseRouteInformation(
    RouteInformation routeInformation,
  ) => _router.parseRouteInformation(routeInformation);

  @override
  RouteInformation? restoreRouteInformation(RouteMatchList configuration) =>
      _router.restoreRouteInformation(configuration);
}
