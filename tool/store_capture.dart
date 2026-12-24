/// Nimmt die Bildschirme für die Store-Bilder ohne Emulator auf (E-822).
///
/// ```
/// flutter test tool/store_capture.dart --dart-define=STORE_OUT=<Ordner> \
///     --dart-define=STORE_MAP=<Ordner>
/// ```
///
/// Gestartet von `tool/store_screenshots.dart --rows --map=<Ordner>`. Es ist
/// dieselbe App mit demselben Spielstand wie in `store_mockup_main.dart`, nur
/// gezeichnet im Testlauf mit den echten Schriften. Seit P140 malt die App ihre
/// Zeichen selbst, deshalb fehlt hier keine Emoji-Schrift mehr.
///
/// **Die Karte ist ein Bild.** Sie ist eine native Ansicht und die Figur eine
/// Webseite, beide gibt es im Testlauf nicht. Unter der App liegt deshalb eine
/// geleerte Aufnahme vom Emulator aus `STORE_MAP`, gemacht von
/// `tool/store_bilder/karten.py`. Alles darüber zeichnet die App von heute, auch
/// die Unschärfe hinter Leiste und Pille.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:fact_app/app/app.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/map_atmosphere.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/presentation/avatar/avatar_providers.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../test/store_screenshots/store_scenes.dart';
import '../test/support/accessibility.dart';
import '../test/support/app_fonts.dart';
import '../test/support/recording_map_host.dart';
import 'store_mockup_main.dart';
import 'store_screenshots.dart';

/// Wohin die Aufnahmen kommen.
const String _out = String.fromEnvironment('STORE_OUT');

/// Der Ordner mit den Kartenbildern `handy`, `tablet-7` und `tablet-10`.
const String _map = String.fromEnvironment('STORE_MAP');

/// Nur Bilder, deren Pfad diesen Text enthält.
const String _only = String.fromEnvironment('STORE_ONLY');

void main() {
  setUpAll(() async {
    if (_out.isEmpty || isInsideDirectory(_out, '.')) {
      throw StateError('--dart-define=STORE_OUT=<Ordner außerhalb des Repos>');
    }
    await loadAppFonts();
    // Die Symbole von Material lädt der Testlauf nicht von selbst.
    final FontLoader icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    await _loadFallbackFonts();
  });

  for (final StoreImage image in <StoreImage>[
    ...storeRowCaptures(),
    ...storeTabletCaptures(),
  ]) {
    if (!image.pathIn('').contains(_only)) {
      continue;
    }
    testWidgets(image.pathIn(''), (WidgetTester tester) async {
      // Sonst zeichnet der Testlauf statt Schatten schwarze Kanten.
      debugDisableShadows = false;
      try {
        await _capture(tester, image);
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}

/// Woher Zeichen kommen, die in den Schriften der App fehlen, seit E-841 noch
/// das č in Ortsnamen und die Emojis aus J189. Am Gerät springt dafür eine
/// Systemschrift ein, im Testlauf stünden dort Kästchen.
const List<String> _fallbackFamilies = <String>['StoreRoboto', 'StoreSymbols'];

Future<void> _loadFallbackFonts() async {
  // `flutter_tester` liegt unter `bin/cache/artifacts/engine/<System>/`.
  final Directory artifacts = File(
    Platform.resolvedExecutable,
  ).parent.parent.parent;
  final Map<String, String> files = <String, String>{
    'StoreRoboto': '${artifacts.path}/material_fonts/Roboto-Regular.ttf',
    'StoreSymbols': 'C:/Windows/Fonts/seguisym.ttf',
  };
  for (final MapEntry<String, String> font in files.entries) {
    final File file = File(font.value);
    if (!file.existsSync()) {
      throw StateError('Die Ersatzschrift ${font.value} fehlt.');
    }
    final FontLoader loader = FontLoader(font.key)
      ..addFont(
        Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    await loader.load();
  }
}

/// [span] mit den Ersatzschriften hinter der eigenen.
InlineSpan _withFallback(InlineSpan span, [String? inherited]) {
  if (span is! TextSpan) {
    return span;
  }
  final String? family = span.style?.fontFamily ?? inherited;
  return TextSpan(
    text: span.text,
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
    style: (span.style ?? const TextStyle()).copyWith(
      fontFamily: family,
      fontFamilyFallback: _fallbackFamilies,
    ),
    children: <InlineSpan>[
      for (final InlineSpan child in span.children ?? const <InlineSpan>[])
        _withFallback(child, family),
    ],
  );
}

void _applyFallbackFonts(RenderObject at) {
  if (at is RenderParagraph) {
    at.text = _withFallback(at.text);
  }
  at.visitChildren(_applyFallbackFonts);
}

Future<void> _capture(WidgetTester tester, StoreImage image) async {
  final StoreTarget target = image.target;
  final StoreScene scene = StoreScene.values.firstWhere(
    (StoreScene scene) => scene.fileName == image.scene,
  );
  final AppLanguage language = image.language == 'en'
      ? AppLanguage.en
      : AppLanguage.de;
  final double pixelRatio = target.density / 160;
  holdPlatformViews(tester);
  tester.view
    ..physicalSize = Size(image.width.toDouble(), image.height.toDouble())
    ..devicePixelRatio = pixelRatio
    ..padding = FakeViewPadding(
      top: target.top * pixelRatio,
      bottom: target.bottom * pixelRatio,
    )
    ..viewPadding = FakeViewPadding(
      top: target.top * pixelRatio,
      bottom: target.bottom * pixelRatio,
    );
  addTearDown(tester.view.reset);

  final bool isPhone = target == StoreTarget.mockup;
  final ui.Image? map = scene == StoreScene.map
      ? await tester.runAsync(
          () => _mapImage(isPhone ? 'handy' : target.folder.substring(7)),
        )
      : null;

  const Key frame = ValueKey<String>('store-capture');
  await tester.pumpWidget(
    RepaintBoundary(
      key: frame,
      child: Stack(
        textDirection: TextDirection.ltr,
        fit: StackFit.expand,
        children: <Widget>[
          if (map != null) RawImage(image: map, fit: BoxFit.fill),
          ProviderScope(
            overrides: <Override>[
              ...mockupOverrides(
                scene,
                language,
                mapStandpoint: isPhone ? null : tabletMapStandpoint,
              ),
              mapHostProvider.overrideWithValue(RecordingMapHost()),
              avatarFigureBuilderProvider.overrideWithValue(
                (_) => const SizedBox.shrink(),
              ),
            ],
            child: const FactApp(),
          ),
        ],
      ),
    ),
  );
  await _advance(tester);
  await openStoreScene(tester.binding.rootElement!, scene);
  await _advance(tester);
  final Future<void> settled = settleMockupScene(
    tester.binding,
    scene,
    language,
  );
  await _advance(tester);
  await settled;
  if (!isPhone) {
    // Auf dem Tablet passt das Titelbild mit Nachweis noch dazu.
    for (final ScrollableState page in tester.stateList(
      find.byType(Scrollable),
    )) {
      page.position.jumpTo(0);
    }
  }
  await _advance(tester);
  if (scene == StoreScene.map) {
    _clearMap(tester);
  }
  _applyFallbackFonts(tester.renderObject(find.byType(FactApp)));
  await tester.pump();

  await tester.runAsync(() async {
    final RenderRepaintBoundary box = tester.renderObject(find.byKey(frame));
    final ui.Image picture = await box.toImage(pixelRatio: pixelRatio);
    final ByteData? png = await picture.toByteData(
      format: ui.ImageByteFormat.png,
    );
    picture.dispose();
    File(image.pathIn(_out))
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<ui.Image> _mapImage(String name) async {
  final File file = File('$_map/$name.png');
  if (!file.existsSync()) {
    throw StateError(
      '${file.path} fehlt, siehe docs/rebuild/p100-store-bilder.md',
    );
  }
  final ui.Codec codec = await ui.instantiateImageCodec(file.readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

/// Macht alles durchsichtig, was unter der Karte liegt oder für sie steht.
///
/// Himmel und Rand (`MapAtmosphere`) sind schon im Kartenbild. Die Pille malt
/// `szene.js` groß vor das Gerät, sonst stünde sie zweimal im Bild.
void _clearMap(WidgetTester tester) {
  const Color clear = Color(0x00000000);
  for (final RenderOpacity pill
      in find
          .descendant(
            of: find.byType(FactNextPill),
            matching: find.byType(Opacity),
          )
          .evaluate()
          .map((Element element) => element.renderObject)
          .whereType<RenderOpacity>()) {
    pill.opacity = 0;
  }
  final Finder surface = find.byType(MapSurface);
  for (final Element box
      in find
          .descendant(of: surface, matching: find.byType(ColoredBox))
          .evaluate()) {
    // Das RenderObject der ColoredBox ist privat, die Farbe nur so zu setzen.
    // ignore: avoid_dynamic_calls
    (box.renderObject! as dynamic).color = clear;
  }
  for (final Element paint
      in find
          .descendant(
            of: find.byType(MapAtmosphere),
            matching: find.byType(CustomPaint),
          )
          .evaluate()) {
    (paint.renderObject! as RenderCustomPaint).painter = null;
  }
  for (final RenderPhysicalModel model
      in find
          .ancestor(
            of: find.byType(MapPage),
            matching: find.byType(PhysicalModel),
          )
          .evaluate()
          .map((Element element) => element.renderObject)
          .whereType<RenderPhysicalModel>()) {
    model.color = clear;
  }
}

/// Lässt Abrufe und Übergänge zu Ende laufen, ohne auf Stillstand zu warten.
Future<void> _advance(WidgetTester tester) async {
  for (int frame = 0; frame < 30; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
