import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:flutter/material.dart';

/// Höchste Breite, in der ein Bild entpackt wird.
///
/// Das Bild zu Rom ist in der Quelle das Original mit 4 MB. Ohne Grenze läge es
/// in voller Auflösung im Speicher, für eine Fläche von knapp 400 Punkten.
const int _decodeWidth = 1280;

/// Das Bild unter [url], begrenzt auf [_decodeWidth].
///
/// Eine Stelle für Anzeige und Vorladen: nur derselbe Anbieter trifft denselben
/// Eintrag im Zwischenspeicher.
ImageProvider<Object> cityIntroImageProvider(String url) =>
    ResizeImage(NetworkImage(url), width: _decodeWidth);

/// Die Bildfläche einer Karte: Verlauf, darüber das Bild, darauf der Nachweis.
///
/// Hat die Karte kein eigenes Bild, steht das Stadtbild da, im Ton der Karte
/// eingefärbt (`screen-city-intro.jsx:262-268`). **Der Nachweis steht in beiden
/// Fällen.** Die Quelle lässt ihn auf eingefärbten Karten und auf der Einladung
/// weg, obwohl die Lizenzen ihn verlangen (E-92).
class CityIntroPicture extends StatelessWidget {
  /// [fallback] ist das Stadtbild für Karten ohne eigenes.
  const CityIntroPicture({required this.card, this.fallback, super.key});

  /// Die Karte, zu der die Fläche gehört.
  final CityIntroCard card;

  /// Das Bild der Willkommenskarte.
  final CityIntroImage? fallback;

  @override
  Widget build(BuildContext context) {
    final CityIntroImage? image = card.image ?? fallback;
    final Color start = Color(card.gradientStart);
    final Color end = Color(card.gradientEnd);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(decoration: _gradient(start, end)),
        if (image != null) ...<Widget>[
          Image(
            image: cityIntroImageProvider(image.url),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            // Ohne Netz bleibt der Verlauf stehen. Ohne diesen Zweig würfe
            // `Image` bei jedem Ladefehler.
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          if (card.image == null)
            DecoratedBox(
              decoration: _gradient(start.withAlpha(0xE6), end.withAlpha(0xB3)),
            ),
          Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: const EdgeInsets.all(8),
              // Auf dunklem Grund: die Quelle schreibt den Nachweis im hellen
              // Aussehen cremefarben auf einen cremefarbenen Auslauf.
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Color(0x99000000),
                  borderRadius: BorderRadius.all(Radius.circular(6)),
                ),
                child: Padding(
                  // Oben und unten 4 statt 2 (P67): mit 2 lag der Rand des
                  // Schilds so knapp an der Schrift, dass die Kontrastprüfung
                  // neben dem Schild maß, auf dem Bild selbst (`#4A7FA5`,
                  // 4,0 : 1). Auf dem Schild steht die Schrift auch über
                  // reinem Weiß noch bei 5,3 : 1.
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    image.credit,
                    textAlign: TextAlign.end,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 11,
                      color: const Color(0xFFFDF5E8),
                    ),
                  ),
                ),
              ),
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

  /// Text für Bildschirmleser.
  final String label;

  /// Schließt.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: const SizedBox.square(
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
  );
}
