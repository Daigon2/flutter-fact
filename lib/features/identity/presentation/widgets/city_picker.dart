import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/identity/presentation/state/home_city_choices.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/material.dart';

/// Der Stadt-Picker der Registrierung.
///
/// Suchfeld plus Liste. Die Auswahl gehört dem Aufrufer, dieses Widget hält
/// nichts außer dem Text im Suchfeld, und den auch nur über den mitgegebenen
/// [searchController].
///
/// Freiwillig: [selected] darf `null` sein, und ein Tipp auf die gewählte Stadt
/// meldet sich genauso wie jeder andere, der Aufrufer nimmt sie dann zurück.
/// Die PWA hat hier seit Oktober ein Textfeld; warum es eine Auswahl bleibt,
/// steht in `docs/rebuild/p12b-heimatort.md`.
class CityPicker extends StatelessWidget {
  /// [cities] ist die Liste, aus der gewählt wird, [selected] der aktuelle
  /// Eintrag.
  const CityPicker({
    required this.cities,
    required this.selected,
    required this.languageCode,
    required this.searchController,
    required this.onTapped,
    required this.label,
    required this.optionalSuffix,
    required this.searchPlaceholder,
    required this.noMatchLabel,
    super.key,
  });

  /// `marginBottom: 16` am Wrapper.
  static const double bottomSpacing = 16;

  /// `padding: '10px 14px'` der Suchbox.
  static const EdgeInsets searchPadding = EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 14,
  );

  /// `borderRadius: 14` der Suchbox.
  static const double searchRadius = 14;

  /// `border: 1.5px solid` der Suchbox.
  static const double searchBorderWidth = 1.5;

  /// Tippfläche des „×“ zum Leeren der Suche (J46, P57). Vorher war sie so
  /// groß wie das Zeichen, 9 × 21 Pixel. Das Zeichen bleibt rechts stehen,
  /// die Fläche wächst nach links ins Eingabefeld.
  static const double clearTapSize = 48;

  /// `gap: 10` in der Suchbox.
  static const double searchGap = 10;

  /// `marginBottom: 8` unter der Suchbox.
  static const double searchBottomSpacing = 8;

  /// `fontSize: 16` der Sucheingabe, wie die übrigen Felder.
  static const double searchFontSize = 16;

  /// `fontSize: 15` des Zeichens links.
  static const double magnifierFontSize = 15;

  /// `opacity: 0.75` des Zeichens links.
  static const double magnifierOpacity = 0.75;

  /// `fontSize: 16` des Löschen-Zeichens.
  static const double clearFontSize = 16;

  /// `gap: 6` zwischen den Karten.
  static const double cardGap = 6;

  /// `padding: '10px 12px'` einer Karte.
  static const EdgeInsets cardPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 10,
  );

  /// `borderRadius: 12` einer Karte.
  static const double cardRadius = 12;

  /// `gap: 12` in einer Karte.
  static const double cardGapInner = 12;

  /// Kantenlänge des Stadt-Symbols, `width/height: 32`.
  static const double markSize = 32;

  /// `borderRadius: 10` am Symbol.
  static const double markRadius = 10;

  /// `fontSize: 14` der Symbol-Glyphe.
  static const double markFontSize = 14;

  /// Kantenlänge der Auswahlmarke, `width/height: 20`.
  static const double badgeSize = 20;

  /// `fontSize: 11` in der Auswahlmarke.
  static const double badgeFontSize = 11;

  /// `fontSize: 14` des Stadtnamens.
  static const double nameFontSize = 14;

  /// Der Ländercode, 11: kleiner steht nirgends Schrift (P123).
  static const double countryFontSize = 11;

  /// Die Lupe, in der Quelle als Zeichen hingeschrieben.
  static const String magnifierGlyph = '🔍';

  /// Das Löschen-Zeichen, ebenfalls ein Zeichen und kein Symbol.
  static const String clearGlyph = '×';

  /// Die Glyphe im Stadt-Symbol.
  static const String markGlyph = '🏛';

  /// Das Häkchen der Auswahlmarke.
  static const String badgeGlyph = '✓';

  /// `linear-gradient(145deg,#E8380Dcc,#E8380D)` am ausgewählten Symbol.
  ///
  /// Literale und keine Tokens, wie in der Quelle. `#E8380Dcc` ist `--red` mit
  /// 80 Prozent Deckkraft, es gibt dafür kein Token.
  static const Color markGradientStart = Color(0xCCE8380D);

  /// Zweiter Halt des Verlaufs, `#E8380D`.
  static const Color markGradientEnd = Color(0xFFE8380D);

  /// `boxShadow: '0 2px 0 #A82508'` an Symbol und Auswahlmarke.
  static const Color markShadowColor = Color(0xFFA82508);

  /// Die Winkel des Verlaufs, einmal gerechnet.
  static final ({Alignment begin, Alignment end}) _markGradient =
      cssLinearGradientEnds(
        angleDegrees: 145,
        box: const Size.square(markSize),
      );

  /// Die angebotenen Städte.
  final List<City> cities;

  /// Die gewählte Stadt, oder `null`.
  final City? selected;

  /// In welcher Sprache die Städte heißen.
  final String languageCode;

  /// Der Text im Suchfeld. Gehört dem Aufrufer.
  final TextEditingController searchController;

  /// Wird mit der angetippten Stadt aufgerufen.
  final ValueChanged<City> onTapped;

  /// `signup.homeCity`.
  final String label;

  /// `signup.optional`.
  final String optionalSuffix;

  /// `signup.citySearchPlaceholder`.
  final String searchPlaceholder;

  /// Was dasteht, wenn keine Stadt zur Suche passt.
  final String noMatchLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: bottomSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AuthLabel(text: label, suffix: optionalSuffix, namesField: true),
          const SizedBox(height: AuthLabel.bottomSpacing),
          _searchBox(context, colors),
          const SizedBox(height: searchBottomSpacing),
          // `ValueListenableBuilder` und kein `setState` beim Aufrufer: das
          // Suchfeld filtert nur diese Liste, ein Neubau des ganzen Formulars
          // wäre dafür zu viel.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: searchController,
            builder: (context, value, _) => _list(colors, value.text),
          ),
        ],
      ),
    );
  }

  Widget _searchBox(BuildContext context, FactColors colors) {
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    final inputStyle = FactTypography.bodyText.copyWith(
      fontSize: searchFontSize,
      color: colors.ink,
    );
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: const BorderRadius.all(
                Radius.circular(searchRadius),
              ),
              border: Border.fromBorderSide(
                BorderSide(color: colors.border2, width: searchBorderWidth),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: searchPadding.left + searchBorderWidth,
          ),
          child: Row(
            children: <Widget>[
              const ExcludeSemantics(
                child: Opacity(
                  opacity: magnifierOpacity,
                  child: WholeWordText(
                    magnifierGlyph,
                    style: TextStyle(fontSize: magnifierFontSize),
                  ),
                ),
              ),
              const SizedBox(width: searchGap),
              Expanded(
                child: Semantics(
                  label: label,
                  child: TextField(
                    controller: searchController,
                    style: inputStyle,
                    cursorColor: colors.red,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        vertical: searchPadding.top + searchBorderWidth,
                      ),
                      // Bei großer Schrift bliebe sonst nur „Mind…“ übrig (P121, E-620).
                      hintText: isLarge ? null : searchPlaceholder,
                      hint: isLarge
                          ? OneLineHint(
                              searchPlaceholder,
                              style: inputStyle.copyWith(
                                color: colors.ink3Text,
                              ),
                            )
                          : null,
                      hintStyle: inputStyle.copyWith(color: colors.ink3Text),
                    ),
                  ),
                ),
              ),
              // Nur bei gefüllter Suche, wie in der Quelle (`{cityQuery && ...}`).
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: searchController,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(left: searchGap),
                        child: SplashPressable(
                          onPressed: searchController.clear,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: clearTapSize,
                              minHeight: clearTapSize,
                            ),
                            child: Align(
                              alignment: Alignment.centerRight,
                              widthFactor: 1,
                              heightFactor: 1,
                              child: WholeWordText(
                                clearGlyph,
                                style: FactTypography.bodyText.copyWith(
                                  fontSize: clearFontSize,
                                  color: colors.ink3Text,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _list(FactColors colors, String query) {
    final List<City> matches = homeCityChoices(
      cities,
      query: query,
      selected: selected,
    );
    if (matches.isEmpty) {
      return Padding(
        padding: cardPadding,
        child: WholeWordText(
          noMatchLabel,
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            color: colors.ink3Text,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < matches.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: cardGap),
          _card(colors, matches[i]),
        ],
      ],
    );
  }

  Widget _card(FactColors colors, City city) {
    final isSelected = city.id == selected?.id;
    return SplashPressable(
      onPressed: () => onTapped(city),
      selected: isSelected,
      child: Container(
        padding: cardPadding,
        decoration: BoxDecoration(
          color: isSelected ? colors.surface2 : null,
          borderRadius: const BorderRadius.all(Radius.circular(cardRadius)),
          // Auch unausgewählt ein Rahmen, nur durchsichtig: sonst wackelte die
          // Höhe der Karte beim Auswählen um zwei Pixel.
          border: Border.fromBorderSide(
            BorderSide(
              color: isSelected ? colors.border2 : const Color(0x00000000),
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            _mark(colors, isSelected: isSelected),
            const SizedBox(width: cardGapInner),
            Expanded(child: _label(colors, city)),
            if (isSelected) ...<Widget>[
              const SizedBox(width: cardGapInner),
              _selectionBadge(colors),
            ],
          ],
        ),
      ),
    );
  }

  Widget _mark(FactColors colors, {required bool isSelected}) {
    return Container(
      width: markSize,
      height: markSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isSelected ? null : colors.surface3,
        gradient: isSelected
            ? LinearGradient(
                begin: _markGradient.begin,
                end: _markGradient.end,
                colors: const <Color>[markGradientStart, markGradientEnd],
              )
            : null,
        borderRadius: const BorderRadius.all(Radius.circular(markRadius)),
        boxShadow: isSelected
            ? const <BoxShadow>[
                BoxShadow(color: markShadowColor, offset: Offset(0, 2)),
              ]
            : const <BoxShadow>[],
      ),
      child: const WholeWordText(
        markGlyph,
        style: TextStyle(fontSize: markFontSize),
      ),
    );
  }

  Widget _label(FactColors colors, City city) {
    return KeepWordsWhole(
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(text: city.nameIn(languageCode)),
            // Der Ländercode gehört in dieselbe Zeile, nur kleiner.
            if (city.countryCode case final String country)
              TextSpan(
                text: ' $country',
                style: FactTypography.mono.copyWith(
                  fontSize: countryFontSize,
                  color: colors.ink3Text,
                ),
              ),
          ],
        ),
        style: FactTypography.heading.copyWith(
          fontSize: nameFontSize,
          color: colors.ink,
          height: 1.1,
        ),
      ),
    );
  }

  Widget _selectionBadge(FactColors colors) {
    return Container(
      width: badgeSize,
      height: badgeSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.red,
        // `borderRadius: 999` auf einer 20-Pixel-Fläche ist ein Kreis.
        shape: BoxShape.circle,
        boxShadow: const <BoxShadow>[
          BoxShadow(color: markShadowColor, offset: Offset(0, 2)),
        ],
      ),
      // DM Sans und nicht Nunito: die Auswahlmarke setzt in der Quelle nur
      // `fontWeight: 700` und erbt die Familie vom `body`, also DM Sans
      // (`styles.css:116`). Geladen sind davon 400, 500 und 600
      // (`pubspec.yaml`), die Engine nimmt für 700 den nächstliegenden Schnitt.
      // Einen siebten Schnitt für eine Glyphe zu schneiden wäre der falsche
      // Preis.
      child: WholeWordText(
        badgeGlyph,
        style: FactTypography.bodyText.copyWith(
          fontSize: badgeFontSize,
          fontWeight: FontWeight.w700,
          color: const Color(0xFFFFFFFF),
          height: 1,
        ),
      ),
    );
  }
}
