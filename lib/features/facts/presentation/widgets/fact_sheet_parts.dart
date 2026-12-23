/// Was die Fakt-Seite und die Vorschau einer eigenen Geschichte gemeinsam
/// zeichnen (P107).
///
/// Bis P107 lagen diese Stücke in `fact_page.dart`. Die Vorschau im Creator
/// verspricht, wie die Geschichte später aussieht; das hält sie nur, wenn
/// beide Seiten dieselben Widgets benutzen. Alle Zeilenangaben meinen
/// `02_Frontend/app/screen-fact.jsx`.
library;

import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_detail_palette.dart';
import 'package:fact_app/features/facts/presentation/fact_sources.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Wie hoch der dunkle Rand oben im Kopf ist, `:280`.
const double factHeroTopDimHeight = 96;

/// Wie hoch der Kopf unten in das Blatt ausläuft, `:284`.
const double factHeroBottomFadeHeight = 140;

/// `hero: text[] default array['#2C3E50','#4A6741']` in der Datenbank, in der
/// Quelle `fact.hero?.[0] || '#2A1A30'` und `fact.hero?.[1] || '#1C1408'`
/// (`:269`).
///
/// Der Mapper lässt nur Hex-Werte durch und setzt sonst `Fact.defaultHeroColors`,
/// die Liste hat hier also im Regelfall genau zwei Einträge. Der Notnagel
/// deckt einen dritten Fall ab, den die Quelle nicht kennt: eine Liste mit
/// einem einzigen Wert ergäbe in Flutter einen `LinearGradient` mit einer
/// Farbe, und der wirft.
List<Color> factHeroGradientOf(List<String> hero) {
  final List<Color> parsed = <Color>[
    for (final String value in hero)
      if (_hexColor(value) case final Color color) color,
  ];
  if (parsed.length >= 2) {
    return parsed;
  }
  return <Color>[
    for (final String value in Fact.defaultHeroColors) _hexColor(value)!,
  ];
}

/// Der Hintergrund des Kopfes: Verlauf, Bild und die drei Schichten darüber.
class FactHeroBackdrop extends StatelessWidget {
  /// Erzeugt ihn.
  const FactHeroBackdrop({
    required this.colors,
    required this.palette,
    required this.height,
    this.tint,
    this.image,
    super.key,
  });

  /// Der Verlauf ohne Bild, mindestens zwei Farben.
  final List<Color> colors;

  /// Die Kategoriefarbe, `null` ohne Kategorie.
  final Color? tint;

  /// Farben der Akte.
  final FactDetailPalette palette;

  /// Höhe des Kopfes; der Winkel der Verläufe hängt daran.
  final double height;

  /// Das Bild über dem Verlauf.
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final Size box = Size(MediaQuery.sizeOf(context).width, height);
    // `linear-gradient(160deg, hero[0] 0%, hero[1] 100%)`, `:269`.
    final ({Alignment begin, Alignment end}) heroGradient =
        cssLinearGradientEnds(angleDegrees: 160, box: box);
    // `linear-gradient(135deg, ${cat.color}22 0%, transparent 50%)`, `:282`.
    final ({Alignment begin, Alignment end}) tintGradient =
        cssLinearGradientEnds(angleDegrees: 135, box: box);
    final Color? tint = this.tint;
    // Der Kopf ist in beiden Modi dunkel. Uhr und Akku stehen darauf, solange
    // er oben liegt, und brauchen dann helle Zeichen.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: heroGradient.begin,
                end: heroGradient.end,
                colors: colors,
              ),
            ),
          ),
          ?image,
          // `linear-gradient(rgba(0,0,0,0.35), transparent)`, `:280-281`.
          // Ohne Winkel heißt in CSS `to bottom`.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: factHeroTopDimHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0x59000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
          if (tint != null)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: tintGradient.begin,
                  end: tintGradient.end,
                  // `${cat.color}22` ist die Kategoriefarbe mit Alpha 0x22.
                  colors: <Color>[
                    tint.withAlpha(0x22),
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
            height: factHeroBottomFadeHeight,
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
        ],
      ),
    );
  }
}

/// `:348-350`: 36 mal 4, Radius 2, `padding: '12px 0 8px'`.
class FactPullHandle extends StatelessWidget {
  /// Erzeugt den Griff.
  const FactPullHandle({required this.palette, super.key});

  /// Farben der Akte.
  final FactDetailPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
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
}

/// Die Kapsel mit Zeichen und Namen der Kategorie, `:355-366`.
class FactCategoryChip extends StatelessWidget {
  /// Erzeugt sie.
  const FactCategoryChip({
    required this.look,
    required this.label,
    required this.palette,
    super.key,
  });

  /// Farbe und Zeichen.
  final FactCategory look;

  /// Der Name.
  final String label;

  /// Farben der Akte.
  final FactDetailPalette palette;

  @override
  Widget build(BuildContext context) {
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
          _CategoryGlyph(look),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FactTypography.heading.copyWith(
                fontSize: 13,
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
}

/// `:359-364`: 20 mal 20, Radius 6, Verlauf `145deg`, harter Schatten
/// `0 2px 0 ${cat.dk}`, Zeichen in Größe 11.
class _CategoryGlyph extends StatelessWidget {
  const _CategoryGlyph(this.look);

  final FactCategory look;

  @override
  Widget build(BuildContext context) {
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
}

/// Der Titel, `:534`. Seit `d7474cf` allein in seiner Zeile; der
/// Vorlesen-Knopf steht darunter.
class FactTitle extends StatelessWidget {
  /// Erzeugt ihn.
  const FactTitle(this.text, {required this.palette, super.key});

  /// Der Titel.
  final String text;

  /// Farben der Akte.
  final FactDetailPalette palette;

  @override
  Widget build(BuildContext context) => WholeWordText(
    text,
    style: FactTypography.emphasis.copyWith(
      fontSize: 24,
      height: 1.2,
      color: palette.ink,
    ),
  );
}

/// „Erzählt von …“ unter dem Titel (P111). Die Quelle hat das nicht. Ohne Namen
/// steht dort nichts, auch kein „anonym“.
class FactAuthorLine extends StatelessWidget {
  /// Erzeugt sie.
  const FactAuthorLine(this.text, {required this.palette, super.key});

  /// Der ganze Satz.
  final String text;

  /// Farben der Akte.
  final FactDetailPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: FactTypography.bodyText.copyWith(
        fontSize: 14,
        height: 1.4,
        color: palette.ink2,
      ),
    ),
  );
}

/// Ein Schild wie „Stopp 2 von 9“ über dem Titel.
class FactTourNote extends StatelessWidget {
  /// Erzeugt es.
  const FactTourNote(this.text, {super.key});

  /// Die Aufschrift.
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      color: Color(0xFF006B5E),
      shape: StadiumBorder(),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Text(
        text,
        style: FactTypography.heading.copyWith(
          fontSize: 13,
          height: 1.3,
          color: Colors.white,
        ),
      ),
    ),
  );
}

/// Die Schrift eines Absatzes, `:407`.
TextStyle factParagraphStyle(FactDetailPalette palette) => FactTypography
    .bodyText
    .copyWith(fontSize: 16, height: 1.65, color: palette.ink2);

/// Die Karte mit den Quellen, `:476-499`.
class FactSourcesCard extends StatelessWidget {
  /// Erzeugt sie.
  const FactSourcesCard({
    required this.heading,
    required this.sources,
    required this.palette,
    this.anchor,
    super.key,
  });

  /// „Quellen“.
  final String heading;

  /// Die Zeilen.
  final List<FactSource> sources;

  /// Farben der Akte.
  final FactDetailPalette palette;

  /// Wohin eine Hochziffer im Text springt.
  final Key? anchor;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: palette.card,
      border: Border.fromBorderSide(BorderSide(color: palette.border)),
      borderRadius: const BorderRadius.all(Radius.circular(14)),
    ),
    child: Column(
      key: anchor,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          // `textTransform: 'uppercase'`, `:479`.
          heading.toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            color: palette.ink3,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        for (final (int index, FactSource source) in sources.indexed) ...[
          if (index > 0) const SizedBox(height: 5),
          _SourceRow(index, source, palette),
        ],
      ],
    ),
  );
}

/// `:482-494`, ohne die Verlinkung. Begründung in `fact_sources.dart`.
class _SourceRow extends StatelessWidget {
  const _SourceRow(this.index, this.source, this.palette);

  final int index;
  final FactSource source;
  final FactDetailPalette palette;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: <Widget>[
      ConstrainedBox(
        // `width: 22, flexShrink: 0`. Als Mindestbreite und nicht
        // als feste: bei doppelter Systemschrift passt "[10]" sonst nicht
        // mehr hinein, und CSS hätte an dieser Stelle dasselbe Problem, nur
        // ohne mitwachsende Schrift.
        constraints: const BoxConstraints(minWidth: 22),
        child: Text(
          '[${index + 1}]',
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            color: palette.ink3,
          ),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          source.name,
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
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
