import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/widgets.dart';

/// Das Goethe-Zitat des Startbildschirms, `screen-auth.jsx:409-414`.
///
/// ## Aus den Sprachdateien
///
/// Das Zitat kommt aus `splash.quote` und `splash.quoteAuthor`
/// (`translations.jsx:1051-1052`, `:2478-2479`), damit englische Nutzer keinen
/// deutschen Satz lesen.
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
        WholeWordText(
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
        WholeWordText(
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
