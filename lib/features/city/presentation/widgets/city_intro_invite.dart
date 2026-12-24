import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/focus_trap.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/presentation/widgets/city_heading.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Willkommen in {Stadt}“: die Einladung zum Stadt-Intro (P43),
/// `CityIntroInvite` in `screen-city-intro.jsx:74-149`.
///
/// Liegt als Ebene über der Karte und nicht als Route: öffnet sich darunter
/// die Fakt-Akte, verschwindet sie und kommt danach wieder, wie in der Quelle.
/// Wann sie erscheint, entscheidet `lib/app/city/city_intro_host.dart`.
class CityIntroInvite extends ConsumerWidget {
  /// Erzeugt die Einladung zu [intro].
  const CityIntroInvite({
    required this.intro,
    required this.storyCount,
    required this.onOpen,
    required this.onDismiss,
    super.key,
  });

  /// Das runde ✕.
  static const Key closeKey = ValueKey<String>('city-intro-invite-close');

  /// Das Intro, zu dem eingeladen wird.
  final CityIntro intro;

  /// Geschichten in der Stadt. Bei `null` und 0 fehlt die Zeile: „0
  /// Geschichten hier“ lädt niemanden ein (E-93).
  final int? storyCount;

  /// „Ansehen“.
  final VoidCallback onOpen;

  /// „Nicht jetzt“, ✕, Tipp daneben, Zurück-Taste, Escape.
  final VoidCallback onDismiss;

  static const Color _ink = Color(0xFF13100E);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String title = strings.text(
      'cityintro.invite.title',
      params: <String, String>{
        'city': intro.welcome.title.inLanguage(strings.language.code),
      },
    );

    Widget card = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(24)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Color(0x73140C06),
              offset: Offset(0, 24),
              blurRadius: 60,
            ),
          ],
        ),
        child: Material(
          color: const Color(0xFFFDF5E8),
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: <Widget>[
              SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      height: 170,
                      child: CityIntroPicture(card: intro.welcome),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                      child: _text(strings, title),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 10 - CityIntroCloseButton.tapInset,
                right: 10 - CityIntroCloseButton.tapInset,
                child: CityIntroCloseButton(
                  key: closeKey,
                  label: strings.text('common.close'),
                  onTap: onDismiss,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Ein Tipp auf die Karte bleibt in der Karte.
    card = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () {},
      child: card,
    );

    if (!MediaQuery.disableAnimationsOf(context)) {
      // `cityInviteIn .45s cubic-bezier(.2,.8,.2,1)`.
      card = TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: const Cubic(0.2, 0.8, 0.2, 1),
        builder: (BuildContext context, double t, Widget? child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - t)),
            child: child,
          ),
        ),
        child: card,
      );
    }

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          onDismiss();
        }
      },
      child: BlockSemantics(
        child: CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): onDismiss,
          },
          child: FocusTrap(
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: title,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onDismiss,
                child: ColoredBox(
                  color: const Color(0x8C0E0B09),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(child: card),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _text(AppStrings strings, String title) {
    final int count = storyCount ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (count > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              strings
                  .text(
                    count == 1
                        ? 'cityintro.invite.count.one'
                        : 'cityintro.invite.count.other',
                    params: <String, String>{'n': '$count'},
                  )
                  .toUpperCase(),
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 11 * 0.08,
                color: const Color(0xFFB83A2E),
              ),
            ),
          ),
        Semantics(
          header: true,
          child: CityHeading(
            title,
            style: FactTypography.emphasis.copyWith(
              fontSize: 24,
              height: 1.15,
              letterSpacing: -0.24,
              color: _ink,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          strings.text('cityintro.invite.sub'),
          style: FactTypography.bodyText.copyWith(
            fontSize: 15,
            height: 1.4,
            color: _ink.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 18),
        _OpenButton(
          label: strings.text('cityintro.invite.open'),
          onPressed: onOpen,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onDismiss,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            foregroundColor: _ink.withValues(alpha: 0.7),
            textStyle: FactTypography.bodyText.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Text(
            strings.text('cityintro.invite.later'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

/// „Ansehen“, mit der harten Kante der Quelle (`0 4px 0 #A82508`).
class _OpenButton extends StatelessWidget {
  const _OpenButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      boxShadow: <BoxShadow>[
        BoxShadow(color: Color(0xFFA82508), offset: Offset(0, 4)),
      ],
    ),
    child: FilledButton(
      autofocus: true,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 50),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: const Color(0xFFE8380D),
        foregroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        textStyle: FactTypography.emphasis.copyWith(fontSize: 17),
      ),
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}
