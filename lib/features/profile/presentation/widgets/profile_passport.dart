import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Das Level im Pass (P123). Es gehört `progression`; die Route rechnet es aus
/// den XP und reicht es herein (Regel 8).
@immutable
final class ProfileLevelFacts {
  /// Erzeugt die Werte.
  const ProfileLevelFacts({
    required this.icon,
    required this.name,
    required this.number,
    required this.xp,
    required this.percent,
    this.nextXp,
    this.nextName,
    this.nextCoins,
  });

  /// Das Symbol des Levels.
  final String icon;

  /// Der Name in der App-Sprache.
  final String name;

  /// Die Nummer ab 1.
  final int number;

  /// Die XP, wie der Server sie führt.
  final int xp;

  /// Fortschritt zum nächsten Level, 0 bis 100.
  final double percent;

  /// Ab wie viel XP das nächste Level erreicht ist, `null` im letzten.
  final int? nextXp;

  /// Der Name des nächsten Levels, `null` im letzten.
  final String? nextName;

  /// Coins für den Aufstieg, wie der Server sie nennt. `null` ohne Konto (ein
  /// Gast bekommt keine, Runde 2) und solange der Server nicht geantwortet
  /// hat.
  final int? nextCoins;
}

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
    this.created = 0,
    this.medals = 0,
    this.level,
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

  /// Eigene Geschichten, so viele, wie unter „Meine Geschichten“ stehen
  /// (P123). `null` heißt unbekannt, wie bei [coins].
  final int? created;

  /// Verdiente Medaillen, `null` heißt unbekannt.
  final int? medals;

  /// Level und XP, `null` heißt unbekannt.
  final ProfileLevelFacts? level;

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
  /// App-Sprache. Gold wie in der Quelle: auf dem dunkelblauen Pass misst es
  /// 8,4 : 1 und mehr (P123, vorher weiß auf Rot, J61).
  final String? title;
}

/// Der dunkelblaue Pass im Profil, `screen-profil.jsx:1638-1736` (P60, P123):
/// Figur mit Rahmen, Name, Vitrine und Titel, vier Zahlen, darunter Level,
/// Balken und „Alle Level“.
///
/// Das Kopfband darüber ist `ProfileHeaderBand`, die Lese-Serie darunter
/// `ProfileStreakCard`.
///
/// ## Woher die vier Zahlen kommen
///
/// Fakten vom Gerät, Medaillen und Coins vom Server. „Erstellt“ zählt in der
/// Quelle die eigenen Fakten auf dem Gerät; hier sind es die Geschichten aus
/// „Meine Geschichten“. Was der Server noch nie genannt hat, ist ein Strich
/// (P117, E-330).
class ProfilePassport extends StatelessWidget {
  /// Erzeugt den Pass.
  const ProfilePassport({
    required this.strings,
    required this.facts,
    required this.isSignedIn,
    required this.figure,
    this.onOpenLevels,
    super.key,
  });

  /// Schlüssel der Level-Zeile, für Tests.
  static const Key levelRowKey = Key('profile-level-row');

  /// Schlüssel des gekauften Rahmens, für Tests (P44c).
  static const Key kioskFrameKey = Key('profile-passport-kiosk-frame');

  /// Der Grund des Passes, `:1639`.
  static const List<Color> gradient = <Color>[
    Color(0xFF1A2030),
    Color(0xFF252D40),
  ];

  /// Die Texte in der gewählten Sprache.
  final AppStrings strings;

  /// Was der Pass zeigt.
  final ProfilePassportFacts facts;

  /// Ob ein Konto angemeldet ist.
  final bool isSignedIn;

  /// Die Figur als Zeichen, `👦` oder `👧`.
  final String figure;

  /// Öffnet „Dein Weg“. Das Blatt gehört `progression`, die Route reicht das
  /// Ziel herein.
  final VoidCallback? onOpenLevels;

  static const Color _white = Color(0xFFFFFFFF);
  static const Color _gold = Color(0xFFF5C518);

  /// Weiß mit 65, 70 und 75 Prozent, wie die Quelle die leisen Zeilen setzt.
  /// Auf dem Pass misst das 6,7 : 1 und mehr.
  static const Color _white65 = Color(0xA6FFFFFF);
  static const Color _white70 = Color(0xB3FFFFFF);
  static const Color _white75 = Color(0xBFFFFFFF);

  /// Rahmen ohne Medaille.
  static const Color _veil = Color(0x1FFFFFFF);
  static const Color _line = Color(0x14FFFFFF);

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(22));

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: _radius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradient,
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: Color(0x66000000),
          offset: Offset(0, 12),
          blurRadius: 40,
        ),
      ],
    ),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        borderRadius: _radius,
        border: Border.fromBorderSide(BorderSide(color: Color(0x12FFFFFF))),
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Der bunte Streifen oben, `:1640`.
              const SizedBox(
                height: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        Color(0xFFE8380D),
                        Color(0xFFFF6B3D),
                        Color(0xFFA855F7),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _person(),
                    const SizedBox(height: 16),
                    const Divider(height: 1, thickness: 1, color: _line),
                    const SizedBox(height: 16),
                    _numbers(),
                    if (isSignedIn && facts.note != null) ...<Widget>[
                      const SizedBox(height: 12),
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
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1, color: _line),
              _levelRow(),
            ],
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
      width: 64,
      height: 64,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(18)),
        // `linear-gradient(145deg,#2A3548,#1B2230)`, auf dem Quadrat.
        gradient: LinearGradient(
          begin: Alignment(-0.80, -1.14),
          end: Alignment(0.80, 1.14),
          colors: <Color>[Color(0xFF2A3548), Color(0xFF1B2230)],
        ),
      ),
      child: Text(
        figure,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontSize: 32),
      ),
    );
    return Row(
      children: <Widget>[
        if (isSignedIn)
          _frame(figureBox)
        else
          ExcludeSemantics(child: figureBox),
        const SizedBox(width: 14),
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
                        // 1.1 der Quelle schneidet Unterlängen an, weil
                        // Flutter sie bei `ellipsis` abschneidet.
                        height: 1.2,
                        color: const Color(0xFFF2EEE8),
                      ),
                    ),
                  ),
                  if (isSignedIn) ?facts.showcase,
                ],
              ),
              if (isSignedIn && facts.title != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  facts.title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FactTypography.heading.copyWith(
                    fontSize: 14,
                    color: _gold,
                  ),
                ),
              ],
              if (!isSignedIn) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  strings.text('profil.notSignedIn'),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 13,
                    color: _white70,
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
              borderRadius: const BorderRadius.all(Radius.circular(24)),
              boxShadow: frame == null
                  ? null
                  : <BoxShadow>[
                      const BoxShadow(
                        color: Color(0x59000000),
                        spreadRadius: 1,
                      ),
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
                  borderRadius: const BorderRadius.all(Radius.circular(21)),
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

  /// Vier Spalten wie in der Quelle. Passt ein Wort oder eine Zahl nicht in
  /// ihre Spalte (320 Pixel mit großer Schrift), stehen sie zwei und zwei
  /// untereinander, statt mitten im Wort zu brechen.
  Widget _numbers() => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final List<(String, int?, String)> all = <(String, int?, String)>[
        ('📖', facts.facts, 'profil.facts'),
        ('📝', facts.created, 'profil.created'),
        ('🏅', facts.medals, 'profil.medals'),
        ('🪙', facts.coins, 'profil.coins'),
      ];
      final double widest = <double>[
        for (final (_, int? value, String key) in all) ...<double>[
          longestWordWidth(context, _numberText(value), _valueStyle),
          longestWordWidth(
            context,
            strings.text(key).toUpperCase(),
            _numberLabel,
          ),
        ],
      ].reduce((double a, double b) => a > b ? a : b);
      final int columns = widest <= constraints.maxWidth / all.length ? 4 : 2;
      return Column(
        spacing: 14,
        children: <Widget>[
          for (int row = 0; row < all.length; row += columns)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final (String icon, int? value, String key)
                    in all.skip(row).take(columns))
                  Expanded(child: _number(icon, value, key)),
              ],
            ),
        ],
      );
    },
  );

  static final TextStyle _valueStyle = FactTypography.displayTitle.copyWith(
    fontSize: 20,
    height: 1.1,
    color: _white,
  );

  static final TextStyle _numberLabel = FactTypography.mono.copyWith(
    fontSize: 11,
    letterSpacing: 0.3,
    color: _white65,
  );

  String _unknown(String what) => strings.text(
    'standing.unknownAria',
    params: <String, String>{'what': what},
  );

  String _numberText(int? value) => value == null ? '–' : strings.number(value);

  /// Zahl und Bedeutung als eine Ansage, „Fakten: 12“, statt drei einzelner
  /// Teile mit einem Emoji vorneweg. Mit Doppelpunkt, weil „1 Fakten“ falsch
  /// ist und die Beschriftung keine Einzahl kennt.
  Widget _number(String icon, int? value, String labelKey) {
    final String label = strings.text(labelKey);
    return Semantics(
      container: true,
      label: value == null ? _unknown(label) : '$label: $value',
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
            _numberText(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelKey == 'profil.coins'
                ? _valueStyle.copyWith(color: _gold)
                : _valueStyle,
          ),
          const SizedBox(height: 4),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _numberLabel,
          ),
        ],
      ),
    );
  }

  /// `screen-profil.jsx:1713-1734`: die ganze Zeile öffnet „Dein Weg“.
  Widget _levelRow() {
    final ProfileLevelFacts? level = facts.level;
    final String xp = switch (level) {
      null => '',
      ProfileLevelFacts(nextXp: null) => '${level.xp} XP',
      _ => '${strings.number(level.xp)} / ${strings.number(level.nextXp!)} XP',
    };
    final String next = switch (level) {
      null => '',
      ProfileLevelFacts(nextName: null) => strings.text('level.maxed'),
      ProfileLevelFacts(nextCoins: null) => strings.text(
        'profil.nextLevel',
        params: <String, String>{'name': level.nextName!},
      ),
      _ => strings.text(
        'level.nextReward',
        params: <String, String>{
          'name': level.nextName!,
          'coins': strings.number(level.nextCoins!),
        },
      ),
    };
    return Semantics(
      key: levelRowKey,
      container: true,
      button: onOpenLevels != null,
      label: <String>[
        if (level == null)
          _unknown('Level')
        else ...<String>[level.name, 'Level ${level.number}', xp, next],
        if (onOpenLevels != null) strings.text('level.pathOpenAria'),
      ].join('. '),
      onTap: onOpenLevels,
      excludeSemantics: true,
      child: InkWell(
        onTap: onOpenLevels,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                spacing: 8,
                children: <Widget>[
                  if (level != null)
                    Text(
                      level.icon,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 20),
                    ),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: <Widget>[
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              level?.name ?? '–',
                              style: FactTypography.emphasis.copyWith(
                                fontSize: 15,
                                height: 1.1,
                                color: _white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              level == null ? 'LEVEL' : 'LEVEL ${level.number}',
                              style: _numberLabel,
                            ),
                          ],
                        ),
                        if (level != null)
                          Text(
                            xp,
                            style: FactTypography.mono.copyWith(
                              fontSize: 12,
                              color: _white70,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ProfileLevelBar(
                percent: level?.percent ?? 0,
                isMaxed: level != null && level.nextXp == null,
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  Text(
                    next,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 12,
                      color: _white75,
                    ),
                  ),
                  if (onOpenLevels != null)
                    Text(
                      '${strings.text('level.pathLink')} ›',
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _gold,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Der Balken zum nächsten Level, `screen-profil.jsx:1728-1730`: 6 Pixel hoch,
/// wächst in 0,5 s (`transition: width 0.5s ease`). Mit „weniger Bewegung“
/// springt er.
class ProfileLevelBar extends StatelessWidget {
  /// Erzeugt den Balken.
  const ProfileLevelBar({
    required this.percent,
    required this.isMaxed,
    super.key,
  });

  /// Schlüssel der Füllung, für Tests.
  static const Key fillKey = Key('profile-level-fill');

  /// Füllung in Prozent, 0 bis 100.
  final double percent;

  /// Im letzten Level ist der Balken gold statt rot nach gold.
  final bool isMaxed;

  static const BorderRadius _round = BorderRadius.all(Radius.circular(999));

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: _round,
      color: Color(0x17FFFFFF),
    ),
    child: SizedBox(
      height: 6,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: percent.clamp(0, 100) / 100),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 500),
        curve: Curves.ease,
        builder: (BuildContext context, double share, Widget? child) =>
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: share,
              child: child,
            ),
        child: DecoratedBox(
          key: fillKey,
          decoration: BoxDecoration(
            borderRadius: _round,
            color: isMaxed ? const Color(0xFFF5C518) : null,
            gradient: isMaxed
                ? null
                : const LinearGradient(
                    colors: <Color>[Color(0xFFE8380D), Color(0xFFF5C518)],
                  ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}
