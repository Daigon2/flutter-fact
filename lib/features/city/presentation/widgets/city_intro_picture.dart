import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:flutter/material.dart';

/// Das Stadtbild aus dem Bundle, nie aus dem Netz (P95).
///
/// Eine Stelle für Anzeige und Vorladen: nur derselbe Anbieter trifft denselben
/// Eintrag im Zwischenspeicher.
ImageProvider<Object> cityPictureProvider(CityPicture picture) =>
    AssetImage(picture.assetPath);

/// Die Bildfläche einer Karte: Verlauf, darüber das Bild, darauf der Nachweis.
///
/// Hat die Karte kein eigenes Bild, steht das Stadtbild da, im Ton der Karte
/// eingefärbt (`screen-city-intro.jsx:262-268`), oder unverändert, wenn seine
/// Lizenz das Einfärben ausschließt ([CityPictureLicense.allowsTint], P95).
/// **Der Nachweis steht in jedem Fall.** Die Quelle lässt ihn auf eingefärbten
/// Karten und auf der Einladung weg, obwohl die Lizenzen ihn verlangen (E-92).
class CityIntroPicture extends StatelessWidget {
  /// [fallback] ist das Stadtbild für Karten ohne eigenes.
  const CityIntroPicture({required this.card, this.fallback, super.key});

  /// Die Karte, zu der die Fläche gehört.
  final CityIntroCard card;

  /// Das Bild der Willkommenskarte.
  final CityPicture? fallback;

  @override
  Widget build(BuildContext context) {
    final CityPicture? own = cityPictureOf(card);
    final CityPicture? picture = own ?? fallback;
    final bool tinted =
        own == null && picture != null && picture.license.allowsTint;
    final Color start = Color(card.gradientStart);
    final Color end = Color(card.gradientEnd);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(decoration: _gradient(start, end)),
        if (picture != null) ...<Widget>[
          Image(
            image: cityPictureProvider(picture),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            // Lässt sich das Bild nicht lesen, bleibt der Verlauf stehen. Ohne
            // diesen Zweig würfe `Image` bei jedem Ladefehler.
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          if (tinted)
            DecoratedBox(
              decoration: _gradient(start.withAlpha(0xE6), end.withAlpha(0xB3)),
            ),
          Align(
            alignment: Alignment.bottomRight,
            child: CityPictureCreditBadge(
              picture: picture,
              tint: tinted ? CityPictureTint.here : CityPictureTint.none,
            ),
          ),
        ],
      ],
    );
  }

  /// `linear-gradient(140deg, …)`.
  static BoxDecoration _gradient(Color start, Color end) => BoxDecoration(
    gradient: LinearGradient(
      begin: const Alignment(-0.643, -0.766),
      end: const Alignment(0.643, 0.766),
      colors: <Color>[start, end],
    ),
  );
}

/// Das runde ✕ auf dem Bild, 44 groß.
class CityIntroCloseButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const CityIntroCloseButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  /// Unsichtbarer Rand um das Rund: zu treffen sind 48 Punkte (P121, E-621).
  static const double tapInset = 2;

  /// Text für Bildschirmleser.
  final String label;

  /// Schließt.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: const Padding(
        padding: EdgeInsets.all(tapInset),
        child: SizedBox.square(
          dimension: 44,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0x8C0E0B09),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '✕',
                style: TextStyle(fontSize: 18, color: Colors.white),
                textScaler: TextScaler.noScaling,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
