/// Die Seite statt der grauen Fläche, wenn ein Bildschirm beim Bauen
/// scheitert (P131d, `FactErrorBoundary` in `02_Frontend/app/app.jsx:20-68`).
///
/// ## Drei Größen
///
/// Flutter setzt [ErrorWidget.builder] genau an die Stelle des Widgets, das
/// geworfen hat. Das kann eine ganze Seite sein, eine Karte in einer Liste
/// oder ein Zeichen von 20 Pixeln. Die Quelle kennt nur die ganze Seite.
///
/// ## Was anders ist als in der Quelle
///
/// Keine technische Meldung (die geht an Sentry, falls eingeschaltet) und
/// kein „Neu laden“, das es in einer App nicht gibt. „Zur Karte“ baut den
/// Router neu auf, damit eine kaputte Seite nicht in ihrem Reiter stehen
/// bleibt.
library;

import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Setzt [BrokenScreen] ein. In der Entwicklung bleibt Flutters rote Fläche,
/// weil dort die Meldung zählt.
void installBrokenScreen({required bool debugBuild}) {
  if (!debugBuild) {
    ErrorWidget.builder = brokenScreenBuilder;
  }
}

/// Für [ErrorWidget.builder]. Der Fehler selbst ist hier längst gemeldet
/// (`FlutterError.onError` läuft vor dem Ersatz).
Widget brokenScreenBuilder(FlutterErrorDetails details) => const BrokenScreen();

/// Ersatz für ein Widget, das beim Bauen geworfen hat.
///
/// **Setzt nichts voraus:** kein Theme, keine Leserichtung, keinen Router. Was
/// hier selbst scheitert, ergibt die nächste Fehlerfläche.
class BrokenScreen extends StatelessWidget {
  /// Erzeugt den Ersatz.
  const BrokenScreen({super.key});

  /// Die Kennung des Knopfs, für Tests.
  static const Key toMapKey = Key('broken-screen-to-map');

  /// Ab dieser Größe steht die ganze Seite da, darunter nur eine Zeile.
  static const Size minPageSize = Size(240, 260);

  /// Darunter hat auch die Zeile keinen Platz.
  static const Size minNoteSize = Size(120, 40);

  @override
  Widget build(BuildContext context) {
    final ProviderContainer? container = _containerOf(context);
    final AppStrings strings = AppStrings.of(_languageOf(container));
    final ThemeData theme = _themeOf(context);
    final FactColors colors = theme.extension<FactColors>()!;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Theme(
        data: theme,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            if (constraints.maxWidth < minNoteSize.width ||
                constraints.maxHeight < minNoteSize.height) {
              return const SizedBox.shrink();
            }
            final bool isPage =
                constraints.hasBoundedHeight &&
                constraints.hasBoundedWidth &&
                constraints.maxHeight >= minPageSize.height &&
                constraints.maxWidth >= minPageSize.width;
            return isPage
                ? _page(context, strings, colors, container)
                : _note(strings, colors);
          },
        ),
      ),
    );
  }

  Widget _page(
    BuildContext context,
    AppStrings strings,
    FactColors colors,
    ProviderContainer? container,
  ) {
    final EdgeInsets safe = MediaQuery.maybePaddingOf(context) ?? .zero;
    return Material(
      color: colors.bg,
      child: Center(
        child: SingleChildScrollView(
          padding: safe + const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ExcludeSemantics(
                  child: Text(
                    '🧭',
                    textAlign: TextAlign.center,
                    style: FactTypography.heading.copyWith(fontSize: 42),
                  ),
                ),
                const SizedBox(height: 14),
                Semantics(
                  header: true,
                  child: Text(
                    strings.text('app.broken.title'),
                    textAlign: TextAlign.center,
                    style: FactTypography.heading.copyWith(
                      fontSize: 22,
                      color: colors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  strings.text(
                    container == null
                        ? 'app.broken.restart'
                        : 'app.broken.body',
                  ),
                  textAlign: TextAlign.center,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 15,
                    height: 1.5,
                    color: colors.ink2,
                  ),
                ),
                if (container != null) ...<Widget>[
                  const SizedBox(height: 22),
                  PrimaryButton(
                    key: toMapKey,
                    label: strings.text('app.broken.toMap'),
                    // Ein neuer Router beginnt auf der Karte und baut jede
                    // Seite neu. `go` allein ließe die kaputte Seite in ihrem
                    // Reiter stehen, und auf der Karte täte es gar nichts.
                    onPressed: () => container.invalidate(appRouterProvider),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _note(AppStrings strings, FactColors colors) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(
      strings.text('app.broken.part'),
      style: FactTypography.bodyText.copyWith(
        fontSize: 14,
        height: 1.4,
        color: colors.ink2,
        decoration: TextDecoration.none,
      ),
    ),
  );

  static ProviderContainer? _containerOf(BuildContext context) {
    try {
      return ProviderScope.containerOf(context, listen: false);
    } on Object {
      // Der Fehler liegt über der App.
      return null;
    }
  }

  static AppLanguage _languageOf(ProviderContainer? container) {
    try {
      final AppLanguage? chosen = container?.read(appLanguageProvider);
      if (chosen != null) {
        return chosen;
      }
    } on Object {
      // Weiter mit der Sprache des Geräts.
    }
    return AppLanguage.forDevice(
      WidgetsBinding.instance.platformDispatcher.locale.languageCode,
    );
  }

  static ThemeData _themeOf(BuildContext context) {
    final ThemeData found = Theme.of(context);
    if (found.extension<FactColors>() != null) {
      return found;
    }
    return found.brightness == Brightness.dark
        ? FactTheme.dark()
        : FactTheme.light();
  }
}
