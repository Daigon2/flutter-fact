import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:flutter/material.dart';

/// Was der Pass zeigt. Die Werte gehören anderen Features (Name: `identity`,
/// Münzen: `progression`, Fakten und Serie: `facts`); die Route reicht sie
/// herein, `profile` importiert keines davon (Regel 8).
@immutable
final class ProfilePassportFacts {
  /// Erzeugt die Werte.
  const ProfilePassportFacts({
    required this.facts,
    required this.coins,
    required this.streakDays,
    this.username,
    this.usernameKnown = true,
    this.note,
    this.medalFrame,
    this.medalFrameTier,
    this.sealed = false,
    this.showcase,
    this.kioskFrame,
    this.title,
  });

  /// Ein Gast ohne Zahlen, Vorgabe, solange die Route nichts reicht.
  static const ProfilePassportFacts empty = ProfilePassportFacts(
    facts: 0,
    coins: 0,
    streakDays: 0,
  );

  /// Der Benutzername, `null` ohne Namen.
  final String? username;

  /// `false`, solange der Name weder geladen noch von früher bekannt ist. Dann
  /// bleibt die Zeile leer, statt „Entdecker“ zu behaupten; steht eine [note]
  /// da, zeigt sie einen Strich.
  final bool usernameKnown;

  /// Ein Satz unter den Zahlen, wenn sie gerade nicht vom Server kommen (P117,
  /// E-330).
  final String? note;

  /// Gesammelte Fakten.
  final int facts;

  /// Münzen, wie der Server sie führt. `null` heißt unbekannt: dann steht ein
  /// Strich da und keine Null (P117, E-330).
  final int? coins;

  /// Tage in Folge mit einer gelesenen Geschichte.
  final int streakDays;

  /// Farbe der besten Medaillenstufe für den Rahmen um die Figur, `null`
  /// ohne Stufe (P62, `screen-profil.jsx:1644-1652`).
  final Color? medalFrame;

  /// Name dieser Stufe für den Screenreader, `null` ohne Stufe.
  final String? medalFrameTier;

  /// Ob eine Stadt das Stadtsiegel hat; dann trägt der Rahmen die
  /// Siegel-Ecke (`:1663-1669`).
  final bool sealed;

  /// Die Vitrine neben dem Namen. Sie gehört `progression`; die Route
  /// reicht sie fertig herein.
  final Widget? showcase;

  /// Der gekaufte Profilrahmen als Verlauf von, bis (P44c), innen im
  /// Medaillenrahmen wie `screen-profil.jsx:1653-1656`. `null` ohne Rahmen.
  final (Color, Color)? kioskFrame;

  /// Der gekaufte Titel unter dem Namen (P44c, `:1683-1687`), schon in der
  /// App-Sprache. Weiß statt des Golds der PWA: Gold erreicht auf dem roten
  /// Pass nur etwa 3,9 : 1 (J61).
  final String? title;
}

/// Der Pass oben im Profil, P60.
///
/// Quelle: Kopf, Spielerkarte und Lese-Serie in `screen-profil.jsx:1612-1758`,
/// hier zu einer Karte zusammengezogen. Übernommen sind Überschrift, Knopf
/// für das Design, Figur, Name, Fakten, Münzen und die Serie mit ihrer
/// Erklärung, dazu seit P62 Rahmen in Medaillenfarbe, Siegel-Ecke und die
/// kleine Vitrine. Was anderswo im Profil steht oder fehlt, bleibt weg: Level
/// (Pfad im Reisebuch), Medaillen (eigener Bereich), Titel und Kiosk (P44),
/// eigene Geschichten (P66).
///
/// ## Abweichungen von der Quelle, beide mit Grund
///
/// * **Keine Passnummer.** Die PWA rechnet `#1234` aus der Konto-ID
///   (`profPassNo`, `screen-profil.jsx:1309-1314`): eine Prüfsumme modulo
///   10.000, die sich bei jedem zehntausendsten Konto wiederholt und doch wie
///   eine Kennung aussieht (J52).
/// * **Dunkles Rot statt Orange nach Gelb.** Weiß auf dem Verlauf
///   `#E8380D` nach `#F5C518` misst am gelben Ende 1,6 : 1. Genommen ist der
///   Verlauf der Kopfkarte im Reisebuch nach J47, Weiß darauf 6,1 bis 9,0.
class ProfilePassport extends StatelessWidget {
  /// Erzeugt den Pass.
  const ProfilePassport({
    required this.strings,
    required this.facts,
    required this.isSignedIn,
    required this.isDark,
    required this.figure,
    required this.onToggleTheme,
    super.key,
  });

  /// Schlüssel des Design-Knopfs, für Tests.
  static const Key themeToggleKey = Key('profile-passport-theme');

  /// Schlüssel des gekauften Rahmens, für Tests (P44c).
  static const Key kioskFrameKey = Key('profile-passport-kiosk-frame');

  /// Verlauf der Kopfkarte im Reisebuch (`library_look.dart`, J47). Als
  /// Wert und nicht als Import: `profile` sieht `collection/presentation`
  /// nicht.
  static const List<Color> gradient = <Color>[
    Color(0xFFB8300A),
    Color(0xFF8E1E05),
  ];

  /// Die Texte in der gewählten Sprache.
  final AppStrings strings;

  /// Was der Pass zeigt.
  final ProfilePassportFacts facts;

  /// Ob ein Konto angemeldet ist.
  final bool isSignedIn;

  /// Ob gerade das dunkle Design gilt.
  final bool isDark;

  /// Die Figur als Zeichen, `👦` oder `👧`.
  final String figure;

  /// Der Knopf für das Design.
  final VoidCallback onToggleTheme;

  static const Color _white = Color(0xFFFFFFFF);
  static const Color _veil = Color(0x29FFFFFF);
  static const Color _line = Color(0x33FFFFFF);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(20)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradient,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _heading(),
          const SizedBox(height: 14),
          _person(),
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1, color: _line),
          const SizedBox(height: 12),
          _numbers(),
          if (isSignedIn && facts.note != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              facts.note!,
              textAlign: TextAlign.center,
              style: FactTypography.bodyText.copyWith(
                fontSize: 13,
                height: 1.4,
                color: _white,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, thickness: 1, color: _line),
          const SizedBox(height: 12),
          _streak(),
        ],
      ),
    ),
  );

  Widget _heading() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              strings.text('profil.passport').toUpperCase(),
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                letterSpacing: 0.5,
                color: _white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              strings.text('profil.myProfile'),
              style: FactTypography.displayTitle.copyWith(
                fontSize: 26,
                height: 1.1,
                color: _white,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      _themeToggle(),
    ],
  );

  /// `screen-profil.jsx:1631-1635`. Die Quelle sagt nur „Design“; hier sagt
  /// der Knopf auch, welches gerade gilt.
  Widget _themeToggle() => Semantics(
    key: themeToggleKey,
    container: true,
    button: true,
    label: strings.text('profil.theme'),
    value: strings.text(isDark ? 'profil.themeDark' : 'profil.themeLight'),
    onTap: onToggleTheme,
    excludeSemantics: true,
    child: Material(
      color: _veil,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        side: BorderSide(color: _line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggleTheme,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Text(
              isDark ? '☀️' : '🌙',
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _person() {
    final String name = !isSignedIn
        ? strings.text('profil.guest')
        : facts.usernameKnown
        ? facts.username ?? strings.text('profil.explorer')
        : facts.note == null
        ? ''
        : '–';
    final Widget figureBox = Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: _veil,
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      child: Text(
        figure,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontSize: 30),
      ),
    );
    return Row(
      children: <Widget>[
        if (isSignedIn)
          _frame(figureBox)
        else
          ExcludeSemantics(child: figureBox),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                spacing: 8,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      name,
                      semanticsLabel: name == '–'
                          ? _unknown(strings.text('username.label'))
                          : null,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FactTypography.displayTitle.copyWith(
                        fontSize: 20,
                        height: 1.2,
                        color: _white,
                      ),
                    ),
                  ),
                  if (isSignedIn) ?facts.showcase,
                ],
              ),
              if (isSignedIn && facts.title != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  facts.title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 14,
                    color: _white,
                  ),
                ),
              ],
              if (!isSignedIn) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  strings.text('profil.notSignedIn'),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 13,
                    height: 1.35,
                    color: _white,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Der Rahmen in der Farbe der besten Stufe (P62), „nie kaufbar“ wie
  /// in der Quelle. Ohne Stufe der helle Schleier, mit Siegel eine Ecke mit
  /// Medaille.
  Widget _frame(Widget figureBox) {
    final Color? frame = facts.medalFrame;
    return Semantics(
      image: true,
      label: <String>[
        strings.text(
          'profil.frameAria',
          params: <String, String>{
            'tier': facts.medalFrameTier ?? strings.text('medal.none'),
          },
        ),
        if (facts.sealed) strings.text('medal.seal'),
      ].join(', '),
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: frame ?? _veil,
              borderRadius: const BorderRadius.all(Radius.circular(19)),
              boxShadow: frame == null
                  ? null
                  : <BoxShadow>[
                      // `0 0 14px ${color}66`, `:1651`.
                      BoxShadow(
                        color: frame.withValues(alpha: 0.4),
                        blurRadius: 14,
                      ),
                    ],
            ),
            child: switch (facts.kioskFrame) {
              null => figureBox,
              (final Color from, final Color to) => Container(
                key: ProfilePassport.kioskFrameKey,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(17)),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[from, to],
                  ),
                ),
                child: figureBox,
              ),
            },
          ),
          if (facts.sealed)
            Positioned(
              right: -6,
              bottom: -6,
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1A2030),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD4A017), width: 2),
                ),
                child: const Text(
                  '🏅',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _numbers() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Expanded(child: _number('📖', facts.facts, 'profil.facts')),
      Expanded(child: _number('🪙', facts.coins, 'profil.coins')),
    ],
  );

  String _unknown(String what) => strings.text(
    'standing.unknownAria',
    params: <String, String>{'what': what},
  );

  /// Zahl und Bedeutung als eine Ansage, „12 Fakten“, statt drei einzelner
  /// Teile mit einem Emoji vorneweg.
  Widget _number(String icon, int? value, String labelKey) {
    final String label = strings.text(labelKey);
    return Semantics(
      container: true,
      label: value == null ? _unknown(label) : '$value $label',
      excludeSemantics: true,
      child: Column(
        children: <Widget>[
          Text(
            icon,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 2),
          Text(
            '${value ?? '–'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FactTypography.displayTitle.copyWith(
              fontSize: 20,
              height: 1.1,
              color: _white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              letterSpacing: 0.3,
              color: _white,
            ),
          ),
        ],
      ),
    );
  }

  /// `screen-profil.jsx:1751-1758`, ohne das schwebende Feuer: eine
  /// Daueranimation am Rand des Blicks lenkt vom Lesen ab.
  Widget _streak() => Row(
    children: <Widget>[
      const ExcludeSemantics(
        child: Text(
          '🔥',
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontSize: 26),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              strings.plural('profil.streakN', facts.streakDays),
              style: FactTypography.displayTitle.copyWith(
                fontSize: 16,
                height: 1.25,
                color: _white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              strings.text('profil.streakSub'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 13,
                height: 1.4,
                color: _white,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
