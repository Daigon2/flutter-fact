/// Das Bild zum Teilen der Geschichte des Tages (P131f, J49),
/// `daily-story.jsx:226-258` und `:643-666`.
///
/// Frage und eigenes Ergebnis, nie die Lösung. Die Stadt kommt deshalb nur
/// aus der Frage und nicht aus der Auflösung, und bei „Welche Stadt?“ steht
/// auch der Farbverlauf der Stadt nicht da.
///
/// Gezeichnet wird auf eine Leinwand und nicht als Baustein auf dem
/// Bildschirm: so ist das Bild auf jedem Gerät gleich groß, und Schriftgröße
/// und Nachtmodus der App ändern es nicht. Ein Foto der Stadt gibt es wie in
/// der Quelle nicht.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_number_text.dart';
import 'package:fact_app/services/share/share_links.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Verlauf für „Welche Stadt?“, `DAILY_MYSTERY_GRAD` (`:117`).
const (int, int) dailyShareMysteryGradient = (0xFF3B2A1E, 0xFF8A6A4A);

/// Verlauf für eine Stadt ohne eigenen, `:121`.
const (int, int) dailyShareDefaultGradient = (0xFF5C4A30, 0xFFA08860);

/// Der Schleier über dem Verlauf, `rgba(14,11,9,…)`.
const Color dailyShareVeilColor = Color(0xFF0E0B09);

/// Die Farbe des eigenen Ergebnisses.
const Color dailyShareGold = Color(0xFFF5C518);

/// Was auf dem Bild steht, fertig übersetzt.
final class DailyShareCard {
  /// Erzeugt die Karte.
  const DailyShareCard({
    required this.kicker,
    required this.question,
    required this.line,
    required this.address,
    required this.gradient,
    this.city,
  });

  /// „Geschichte des Tages“.
  final String kicker;

  /// Name der Stadt, „Rätselstadt“ oder `null`.
  final String? city;

  /// Die Frage.
  final String question;

  /// Das eigene Ergebnis als Frage an den anderen.
  final String line;

  /// Die Adresse unten. Manche Apps übernehmen nur das Bild ohne den Text.
  final String address;

  /// Anfang und Ende des Farbverlaufs, ARGB.
  final (int, int) gradient;
}

/// Stellt die Karte zu [question] zusammen.
DailyShareCard dailyShareCard({
  required DailyQuestion question,
  required DailyRecord record,
  required DailyReveal reveal,
  required AppStrings strings,
  required Map<String, DailyCityInfo> cities,
}) {
  final bool mystery = question.format == DailyFormat.city;
  final DailyCityInfo? city = mystery ? null : cities[question.cityId];
  return DailyShareCard(
    kicker: strings.text('daily.kicker'),
    city: mystery
        ? strings.text('daily.mystery')
        : city?.nameIn(strings.language.code),
    question: question.question,
    line: _line(question, record, reveal, strings),
    address: shareHost,
    gradient: mystery
        ? dailyShareMysteryGradient
        : city == null
        ? dailyShareDefaultGradient
        : (city.gradientStart, city.gradientEnd),
  );
}

String _line(
  DailyQuestion question,
  DailyRecord record,
  DailyReveal reveal,
  AppStrings strings,
) {
  if (record.action != DailyAction.answer) {
    return strings.text('daily.img.open');
  }
  final num? guess = record.number;
  final num? real = reveal.expectedNumber;
  if (question.format == DailyFormat.estimate &&
      guess != null &&
      real != null) {
    // Auf drei Stellen, sonst steht 0,20000000000000018 da.
    final double off = double.parse((guess - real).abs().toStringAsFixed(3));
    return off == 0
        ? strings.text('daily.img.right')
        : strings.text(
            'daily.img.estimate',
            params: <String, String>{
              'd': dailyNumberText(off, strings.language.code),
              'unit': question.unit ?? '',
            },
          );
  }
  return switch (record.correct) {
    true => strings.text('daily.img.right'),
    false => strings.text('daily.img.wrong'),
    null => strings.text('daily.img.open'),
  };
}

/// Wie dicht der Schleier über [gradient] liegt: 0,38 wie in der Quelle, und
/// mehr, bis die goldene Zeile überall 4,5 : 1 hat. Weiß hat dann mehr.
double dailyShareVeil((int, int) gradient) {
  final double ink = dailyShareGold.computeLuminance() + 0.05;
  double veil = 0.38;
  while (veil < 0.9 &&
      <int>[gradient.$1, gradient.$2].any((int stop) {
        final Color ground = Color.alphaBlend(
          dailyShareVeilColor.withValues(alpha: veil),
          Color(stop),
        );
        return ink / (ground.computeLuminance() + 0.05) < 4.5;
      })) {
    veil += 0.02;
  }
  return veil;
}

const double _width = 1080;
const double _height = 1350;
const double _edge = 96;
const double _textWidth = _width - 2 * _edge;

/// Die gesetzten Texte mit ihren Plätzen, von oben nach unten.
final class DailyShareLayout {
  /// Erzeugt die Anordnung.
  const DailyShareLayout(this.texts);

  /// Text und linke obere Ecke.
  final List<(TextPainter, Offset)> texts;

  /// Gibt die Texte frei.
  void dispose() {
    for (final (TextPainter painter, _) in texts) {
      painter.dispose();
    }
  }
}

/// Setzt [card] auf 1080 mal 1350.
DailyShareLayout layoutDailyShareCard(DailyShareCard card) {
  const Color white = Color(0xFFFFFFFF);
  final TextStyle mono = FactTypography.mono.copyWith(
    fontSize: 32,
    color: white,
  );
  final TextPainter kicker = _fit(
    card.kicker.toUpperCase(),
    mono,
    maxHeight: 44,
  );
  final TextPainter? city = switch (card.city) {
    final String name => _fit(
      name,
      FactTypography.displayTitle.copyWith(
        fontSize: 92,
        height: 1.1,
        letterSpacing: 0,
        color: white,
      ),
      maxHeight: 112,
    ),
    null => null,
  };
  final TextPainter line = _fit(
    card.line,
    FactTypography.displayTitle.copyWith(
      fontSize: 46,
      height: 1.26,
      letterSpacing: 0,
      color: dailyShareGold,
    ),
    maxHeight: 174,
  );
  final TextPainter address = _fit(card.address, mono, maxHeight: 44);

  const double kickerTop = 328;
  final double cityTop = kickerTop + kicker.height + 24;
  final double questionTop = cityTop + (city == null ? 0 : city.height + 36);
  final double addressTop = _height - _edge - address.height;
  final double lineTop = addressTop - 48 - line.height;
  final TextPainter question = _fit(
    card.question,
    FactTypography.heading.copyWith(
      fontSize: 54,
      height: 1.3,
      letterSpacing: 0,
      color: white,
    ),
    maxHeight: lineTop - 40 - questionTop,
  );
  return DailyShareLayout(<(TextPainter, Offset)>[
    (kicker, const Offset(_edge, kickerTop)),
    if (city != null) (city, Offset(_edge, cityTop)),
    (question, Offset(_edge, questionTop)),
    (line, Offset(_edge, lineTop)),
    (address, Offset(_edge, addressTop)),
  ]);
}

/// Setzt [text] so groß wie [style] und kleiner, bis er in [maxHeight] passt.
///
/// Die Quelle schneidet nach sieben Zeilen ab, dann fehlt der Frage ihr Ende.
TextPainter _fit(String text, TextStyle style, {required double maxHeight}) {
  double size = style.fontSize!;
  while (true) {
    final bool smallest = size <= 24;
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(fontSize: size),
      ),
      textDirection: TextDirection.ltr,
      maxLines: smallest
          ? (maxHeight / (size * (style.height ?? 1.4))).floor().clamp(1, 99)
          : null,
      ellipsis: smallest ? '…' : null,
    )..layout(maxWidth: _textWidth);
    if (smallest || painter.height <= maxHeight) {
      return painter;
    }
    painter.dispose();
    size -= 2;
  }
}

/// Zeichnet [card] und gibt sie als PNG zurück.
Future<Uint8List> renderDailyShareCard(DailyShareCard card) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  const Rect all = Rect.fromLTWH(0, 0, _width, _height);
  canvas
    ..drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(card.gradient.$1), Color(card.gradient.$2)],
        ).createShader(all),
    )
    ..drawRect(
      all,
      Paint()
        ..color = dailyShareVeilColor.withValues(
          alpha: dailyShareVeil(card.gradient),
        ),
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(_edge, _edge, 92, 92),
        const Radius.circular(22),
      ),
      Paint()..color = const Color(0xFFE8380D),
    );
  void mark(String text, double size, Offset Function(TextPainter) at) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: FactTypography.displayTitle.copyWith(
          fontSize: size,
          letterSpacing: 0,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, at(painter))
      ..dispose();
  }

  const double markCenter = _edge + 46;
  mark(
    '!',
    64,
    (TextPainter p) =>
        Offset(markCenter - p.width / 2, markCenter - p.height / 2),
  );
  mark(
    'FACT',
    56,
    (TextPainter p) => Offset(_edge + 116, markCenter - p.height / 2),
  );
  final DailyShareLayout layout = layoutDailyShareCard(card);
  for (final (TextPainter painter, Offset at) in layout.texts) {
    painter.paint(canvas, at);
  }
  layout.dispose();

  final ui.Picture picture = recorder.endRecording();
  try {
    final ui.Image image = await picture.toImage(
      _width.toInt(),
      _height.toInt(),
    );
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

/// Wie aus der Karte ein Bild wird. Ein Test setzt hier etwas ein, das keine
/// echte Zeit braucht.
final Provider<Future<Uint8List> Function(DailyShareCard card)>
dailyShareRendererProvider =
    Provider<Future<Uint8List> Function(DailyShareCard card)>(
      (ref) => renderDailyShareCard,
    );
