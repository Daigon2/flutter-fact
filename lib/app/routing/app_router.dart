import 'dart:async';

import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/routing/route_guards.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/ended_session_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/password_reset_notifiers.dart';
import 'package:fact_app/features/moderation/presentation/moderation_dialog.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Zentrale Routing-Komposition (ADR-004). Der Routenbaum selbst steht in
/// `app_routes.dart` und wird von `go_router_builder` zu `$appRoutes`
/// übersetzt, die Weichenregeln stehen in `route_guards.dart`.
///
/// ## Warum die beiden Zustände hier nicht gewatcht werden
///
/// Ein `ref.watch(firstLaunchProvider)` im Rumpf dieses Providers würde bei
/// jeder Zustandsänderung einen **neuen** `GoRouter` erzeugen. Das
/// `ref.onDispose` unten entsorgt den alten, und mit ihm die vier unabhängigen
/// Zweig-Navigatoren der `StatefulShellRoute`: der Nutzer verliert jeden
/// Routenstapel, den er in einem Tab aufgebaut hat.
///
/// Deshalb zwei getrennte Wege:
///
/// - die Redirect-Closure liest mit `ref.read`, also ohne Abhängigkeit;
/// - `ref.listen` stößt `router.refresh()` an, damit go_router die Weiche neu
///   auswertet, ohne den Router zu ersetzen.
///
/// Bewusst **kein** `refreshListenable`: dafür bräuchte es eine
/// `ChangeNotifier`-Brücke, und ADR-003 schließt `ChangeNotifier` für neuen
/// Code aus.
final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    // Die PWA startet auf der Karte: `app.jsx:68-70` setzt `'map'`, sofern
    // nicht der Erstlauf offen ist. Diese Bedingung steht hier absichtlich
    // nicht im Startort, sondern in der Weiche: ein zweiter Ort, der über den
    // Erstlauf entscheidet, wäre ein zweiter Ort, der falsch sein kann. Deep
    // Links kommen ohnehin nicht über `initialLocation` herein.
    //
    // Einzige Ausnahme (P121, E-690): endete die Sitzung von außen und hat das
    // noch niemand gelesen, steht zuerst die Anmeldung mit dem Hinweis da.
    initialLocation: ref.read(endedSessionProvider) == null
        ? const MapRoute().location
        : const LoginRoute().location,
    routes: $appRoutes,
    // P121, E-697: damit eine Seite ihren eigenen Stand behalten kann.
    restorationScopeId: 'router',
    redirect: (context, state) => resolveRedirect(
      hasLaunched: ref.read(firstLaunchProvider),
      isSignedIn: ref.read(authSessionProvider).isSignedIn,
      location: state.matchedLocation,
      isRecoveringPassword: ref.read(passwordRecoveryProvider),
    ),
  );
  // Ohne das hält jeder Provider-Container in Tests einen Router samt
  // Delegate und Listenern fest.
  ref.onDispose(router.dispose);
  // Erst nach dem Erzeugen: `refresh()` braucht den Router.
  //
  // Zwei Listener, weil die Weiche zwei Zustände liest. Beide sind nötig: ohne
  // den zweiten bliebe ein Nutzer, der sich anmeldet, auf dem Startbildschirm
  // stehen, bis er von sich aus navigiert. Riverpod ruft einen Listener nur bei
  // einer **Änderung** nach `==` auf; dass eine Token-Erneuerung deshalb keine
  // Neuauswertung auslöst, hängt an `AuthSession ==` und ist dort begründet.
  ref.listen(firstLaunchProvider, (_, _) => router.refresh());
  ref.listen(authSessionProvider, (_, _) => router.refresh());
  // P40: der dritte Zustand der Weiche, der Passwort-Reset.
  ref.listen(passwordRecoveryProvider, (_, _) => router.refresh());
  // P74: ein Link aus der Rücksetz-Mail, der sich nicht einlösen ließ, öffnet
  // die Anmeldung, außer man ist angemeldet (P121, E-693); dort steht die
  // Meldung und „Vergessen?“ für einen neuen.
  // Ein Ereignis und kein Zustand der Weiche: die Meldung ist mit der ersten
  // Handlung verbraucht, eine Weiche hielte den Nutzer auf `/login` fest.
  //
  // Dieser Listener hält den Provider außerdem ab dem Start am Leben, und nur
  // solange er lebt, werden Links eingelöst.
  ref.listen(passwordResetLinkFailureProvider, (_, AuthFailure? next) {
    if (next == null) {
      return;
    }
    if (ref.read(authSessionProvider).isSignedIn) {
      unawaited(_tellLinkFailure(ref, router, next));
      return;
    }
    router.go(const LoginRoute().location);
  });
  // P121, E-690: endet die Sitzung, während die App läuft, legt sich die
  // Anmeldung über die offene Seite. Danach steht man wieder dort.
  ref.listen<String?>(endedSessionProvider, (String? previous, String? next) {
    if (previous == null && next != null) {
      unawaited(_openLogin(ref, router));
    }
  });
  return router;
});

/// Wer angemeldet ist, bleibt auf seiner Seite und liest dort, was mit dem
/// Link ist (P121, E-693).
Future<void> _tellLinkFailure(
  Ref ref,
  GoRouter router,
  AuthFailure failure,
) async {
  // Beim Kaltstart aus der Mail gibt es den Navigator noch nicht.
  await WidgetsBinding.instance.endOfFrame;
  if (!ref.mounted) {
    return;
  }
  ref.read(passwordResetLinkFailureProvider.notifier).dismiss();
  final BuildContext? context =
      router.routerDelegate.navigatorKey.currentContext;
  if (context == null || !context.mounted) {
    return;
  }
  final AppStrings strings = ref.read(appStringsProvider);
  await tellModeration(
    context,
    strings,
    strings.text(switch (failure) {
      AuthResetLinkInvalid() => 'auth.resetLink.invalidSignedIn',
      AuthResetLinkOtherDevice() => 'auth.resetLink.otherDeviceSignedIn',
      _ => authFailureTextKey(failure),
    }),
  );
}

/// Wartet ein Bild ab, aus demselben Grund wie `returnToOrigin`: das
/// `refresh()` zur neuen Sitzung nähme eine Seite aus demselben Bild zurück.
Future<void> _openLogin(Ref ref, GoRouter router) async {
  await WidgetsBinding.instance.endOfFrame;
  if (!ref.mounted || ref.read(endedSessionProvider) == null) {
    return;
  }
  await router.push<void>(const LoginRoute(returnToOrigin: true).location);
  // Auch die Zurück-Taste des Handys schließt die Seite.
  if (ref.mounted) {
    ref.read(endedSessionProvider.notifier).dismiss();
  }
}
