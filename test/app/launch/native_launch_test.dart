import 'dart:io';
import 'dart:typed_data';

import 'package:fact_app/app/launch/launch_veil.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der native Startbildschirm und die App-Symbole, P34.
///
/// Bis der erste Flutter-Frame steht, zeichnen Android und iOS ein eigenes
/// Startbild. Weicht dessen Farbe oder Marke von [LaunchVeil] ab, blitzt beim
/// Kaltstart etwas auf. Bis P34 war der iOS-Startbildschirm weiß und trug das
/// Flutter-Logo der Vorlage, das App-Symbol ebenso.
///
/// **Was diese Prüfungen können und was nicht:** sie vergleichen Werte in
/// Dateien. `flutter test` startet kein Gerät und sieht kein Bild; der
/// optische Nachweis gehört in den Gerätelauf (Liste in
/// `docs/rebuild/p34-splash.md`). Ohne diese Prüfungen überlebte eine Mutation
/// der Farbe auf Weiß alle Gates, nachgewiesen vor P34 mit der Vorgängerin
/// dieser Datei in `splash_page_test.dart`.
///
/// Gelesen wird über relative Pfade: `flutter test` läuft im
/// Wurzelverzeichnis des Pakets.
void main() {
  String read(String path) => File(path).readAsStringSync();

  /// Breite, Höhe und Farbtyp aus dem IHDR-Block einer PNG-Datei.
  ({int width, int height, int colorType}) png(String path) {
    final Uint8List bytes = File(path).readAsBytesSync();
    final data = ByteData.sublistView(bytes);
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits, reason: path);
    return (
      width: data.getUint32(16),
      height: data.getUint32(20),
      colorType: bytes[25],
    );
  }

  const res = 'android/app/src/main/res';
  const densities = <String, double>{
    'mdpi': 1,
    'hdpi': 1.5,
    'xhdpi': 2,
    'xxhdpi': 3,
    'xxxhdpi': 4,
  };

  group('Android', () {
    test('die Farbe ist die des ersten Flutter-Frames', () {
      final match = RegExp(
        r'<color name="fact_splash_background">#([0-9A-Fa-f]{8})</color>',
      ).firstMatch(read('$res/values/colors.xml'));

      expect(match, isNotNull);
      expect(
        int.parse(match!.group(1)!, radix: 16),
        LaunchVeil.background.toARGB32(),
        reason: 'colors.xml und LaunchVeil.background müssen gleich sein',
      );
    });

    test('kein Theme und kein Fensterbild fällt auf die Vorlage zurück', () {
      // Wirksam ist bis Android 11 `drawable-v21/`, ab Android 12 die
      // `-v31`-Themes; im Dunkelmodus die `night`-Fassungen. Deshalb alle.
      for (final path in <String>[
        '$res/values/styles.xml',
        '$res/values-night/styles.xml',
        '$res/values-v31/styles.xml',
        '$res/values-night-v31/styles.xml',
        '$res/drawable/launch_background.xml',
        '$res/drawable-v21/launch_background.xml',
      ]) {
        final content = read(path);
        expect(
          content,
          contains('@color/fact_splash_background'),
          reason: '$path benutzt die benannte Farbe nicht',
        );
        expect(
          content.replaceAll(RegExp('<!--.*?-->', dotAll: true), ''),
          isNot(anyOf(contains('color/white'), contains('colorBackground'))),
          reason: '$path fällt auf einen Vorlagenwert zurück',
        );
      }
    });

    test('kein Theme lässt Android das ganze Fenster einrahmen (E-907)', () {
      for (final String folder in <String>[
        'values',
        'values-night',
        'values-v31',
        'values-night-v31',
      ]) {
        expect(
          read('$res/$folder/styles.xml').split('NormalTheme"').last,
          matches(
            RegExp('android:defaultFocusHighlightEnabled"[^>]*>false</item>'),
          ),
          reason: folder,
        );
      }
    });

    test('beide Startwege zeigen die Marke', () {
      for (final path in <String>[
        '$res/drawable/launch_background.xml',
        '$res/drawable-v21/launch_background.xml',
      ]) {
        expect(read(path), contains('@drawable/launch_mark'), reason: path);
      }
      for (final path in <String>[
        '$res/values-v31/styles.xml',
        '$res/values-night-v31/styles.xml',
      ]) {
        final content = read(path);
        expect(
          content,
          contains(
            '<item name="android:windowSplashScreenBackground">'
            '@color/fact_splash_background</item>',
          ),
          reason: path,
        );
        expect(
          content,
          contains(
            '<item name="android:windowSplashScreenAnimatedIcon">'
            '@drawable/launch_splash_icon</item>',
          ),
          reason: path,
        );
      }
      expect(
        read('$res/drawable/launch_splash_icon.xml'),
        allOf(
          contains('android:drawable="@drawable/launch_mark"'),
          contains('android:width="64dp"'),
          contains('android:height="72dp"'),
        ),
      );
    });

    test('die Marke ist 64 x 72 dp, in jeder Dichte', () {
      // 64 breit wie die Kachel von `LaunchVeil`, 72 hoch, damit der Schatten
      // unten Platz hat und die Mitte der Kachel in der Bildmitte steht.
      expect(LaunchVeil.markExtent, 64);
      expect(LaunchVeil.markShadowOffset, 4);
      for (final MapEntry(key: density, value: f) in densities.entries) {
        final image = png('$res/drawable-$density/launch_mark.png');
        expect(image.width, (64 * f).round(), reason: density);
        expect(image.height, (72 * f).round(), reason: density);
      }
    });

    test('Launcher-Symbole: Kachel 48 dp, adaptive Ebenen 108 dp', () {
      expect(
        read('$res/mipmap-anydpi-v26/ic_launcher.xml'),
        allOf(
          contains('@drawable/ic_launcher_background'),
          contains('@drawable/ic_launcher_foreground'),
        ),
      );
      for (final MapEntry(key: density, value: f) in densities.entries) {
        final legacy = png('$res/mipmap-$density/ic_launcher.png');
        expect(legacy.width, (48 * f).round(), reason: density);
        for (final layer in <String>['background', 'foreground']) {
          final image = png('$res/drawable-$density/ic_launcher_$layer.png');
          expect(image.width, (108 * f).round(), reason: '$density $layer');
          expect(image.height, (108 * f).round(), reason: '$density $layer');
        }
      }
    });
  });

  group('iOS', () {
    const assets = 'ios/Runner/Assets.xcassets';

    test('der Startbildschirm hat die Farbe des ersten Flutter-Frames', () {
      final content = read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
      final match = RegExp(
        r'<color key="backgroundColor" red="([\d.]+)" green="([\d.]+)" '
        r'blue="([\d.]+)" alpha="1"',
      ).firstMatch(content);
      expect(match, isNotNull);
      int channel(int group) =>
          (double.parse(match!.group(group)!) * 255).round();
      final color = LaunchVeil.background;
      expect(channel(1), (color.r * 255).round(), reason: 'rot');
      expect(channel(2), (color.g * 255).round(), reason: 'grün');
      expect(channel(3), (color.b * 255).round(), reason: 'blau');
      expect(content, contains('<image name="LaunchImage" width="64" '));
    });

    test('die Marke ist 64 x 72 Punkte in drei Auflösungen', () {
      for (final (name, f) in <(String, int)>[
        ('LaunchImage.png', 1),
        ('LaunchImage@2x.png', 2),
        ('LaunchImage@3x.png', 3),
      ]) {
        final image = png('$assets/LaunchImage.imageset/$name');
        expect(image.width, 64 * f, reason: name);
        expect(image.height, 72 * f, reason: name);
      }
    });

    test('jedes App-Symbol hat seine Größe und keinen Alphakanal', () {
      // Das 1024er-Symbol weist App Store Connect mit Alphakanal zurück; die
      // übrigen sind randlos, iOS rundet selbst ab. Farbtyp 2 heißt RGB.
      final contents = read('$assets/AppIcon.appiconset/Contents.json');
      final entries = RegExp(
        r'"size" : "([\d.]+)x[\d.]+",\s*"idiom" : "[^"]+",\s*'
        r'"filename" : "([^"]+)",\s*"scale" : "(\d)x"',
      ).allMatches(contents).toList();
      expect(entries, isNotEmpty);
      for (final entry in entries) {
        final file = entry.group(2)!;
        final pixels =
            (double.parse(entry.group(1)!) * int.parse(entry.group(3)!))
                .round();
        final image = png('$assets/AppIcon.appiconset/$file');
        expect(image.width, pixels, reason: file);
        expect(image.colorType, 2, reason: '$file hat einen Alphakanal');
      }
      expect(
        entries.map((e) => e.group(2)),
        contains('Icon-App-1024x1024@1x.png'),
      );
    });
  });
}
