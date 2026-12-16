import 'package:fact_app/app/theme/fact_typography.dart';
import 'package:flutter/widgets.dart';

/// Das Goethe-Zitat des Startbildschirms, `screen-auth.jsx:409-414`.
///
/// ## Seit P34b aus den Sprachdateien
///
/// Bis P34b stand das Zitat hier hartcodiert und deutsch, wie in der PWA vom
/// Juni: „Man sieht nur, was man **weiß.**" mit geradem Schlusszeichen und
/// `— Goethe`. Englische Nutzer lasen damit einen deutschen Satz. Die Quelle
/// hat das im Oktober behoben und liest `splash.quote` und
/// `splash.quoteAuthor` (`translations.jsx:1051-1052`, `:2478-2479`); damit
/// sind auch das gerade Schlusszeichen und das hervorgehobene Wort weg.
///
/// Der Aufrufer reicht beide Texte herein, damit dieses Widget keine
/// Sprachauswahl kennen muss.
///
/// ## Eine Eigenheit, die nicht umsetzbar ist
///
/// `textWrap: 'balance'` verteilt den Umbruch in CSS gleichmäßig über die
/// Zeilen. Flutter hat dafür kein Gegenstück. Der Umbruch fällt damit bei
/// schmalen Bildschirmen möglicherweise anders als in der PWA.
class SplashQuote extends StatelessWidget {
  /// Erzeugt das Zitat aus [quote] und der Verfasserzeile [author].
  const SplashQuote({required this.quote, required this.author, super.key});

  /// Das Zitat samt Anführungszeichen, `splash.quote`.
  final String quote;

  /// Die Verfasserzeile, `splash.quoteAuthor`.
  final String author;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // `fontStyle: 'italic', fontSize: 15, lineHeight: 1.4`,
        // `color: 'rgba(255,255,255,0.75)'`.
        Text(
          quote,
          textAlign: TextAlign.center,
          style: FactTypography.bodyText.copyWith(
            fontSize: 15,
            height: 1.4,
            fontStyle: FontStyle.italic,
            color: const Color.fromRGBO(255, 255, 255, 0.75),
          ),
        ),
        const SizedBox(height: 4),
        // `fontSize: 11, color: 'rgba(255,255,255,0.55)'`.
        Text(
          author,
          textAlign: TextAlign.center,
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            color: const Color.fromRGBO(255, 255, 255, 0.55),
          ),
        ),
      ],
    );
  }
}
