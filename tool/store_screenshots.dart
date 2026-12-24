/// Erzeugt die Bilder für Google Play und den App Store (P87).
///
/// Aufruf, mit laufendem Android-Emulator:
///
/// ```
/// dart run tool/store_screenshots.dart
/// ```
///
/// Baut die Bilder-App (`test/store_screenshots/store_main.dart`), stellt den
/// Emulator auf die Pixelmaße der Stores, öffnet jede Szene in beiden Sprachen
/// und legt die PNG-Dateien unter `docs/store/screenshots/` ab. Am Ende hat der
/// Emulator wieder seine eigene Größe.
///
/// Schalter:
///
/// * `--skip-build` nimmt die zuletzt gebaute App.
/// * `--only=<Text>` erzeugt nur Bilder, deren Pfad den Text enthält.
/// * `--device=<Kennung>` wählt den Emulator, Vorgabe `emulator-5554`.
///
/// Die beschrifteten Bilder mit Handy, helle und dunkle Reihe, für beide Stores
/// und beide Sprachen (P100, `docs/rebuild/p100-store-bilder.md`):
///
/// ```
/// dart run tool/store_screenshots.dart --rows --out=<Ordner außerhalb des Repos>
/// ```
///
/// Dazu gehören:
///
/// * `--map=<Ordner>` nimmt die Bildschirme im Testlauf auf, ohne Emulator, für
///   Handy und beide Tablets (E-822). Im Ordner liegen `roh-handy.png` und
///   `roh-tablet.png`, zwei Aufnahmen der Karte. Ohne den Schalter kommen nur
///   die Handys neu, vom Emulator.
/// * `--photo=<Ordner>` mit `stadt.png` und `turm.png` für die dunkle Reihe. Das
///   Foto liegt nicht im Repo. Ohne den Schalter entsteht nur die helle Reihe.
/// * `--skip-capture` nimmt die Aufnahmen, die schon in `--out` liegen, und
///   braucht dann keinen Emulator.
///
/// Läuft **nur** auf einem Emulator: das Werkzeug ändert Auflösung und Dichte.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'store_bilder/zeichen.dart';

/// Wohin die Bilder gehören.
const String storeImageDirectory = 'docs/store/screenshots';

/// Höchstens so viele Bytes dürfen die Bilder im Repo zusammen haben.
///
/// Im Repo liegt nur der Satz für Google Play. Beide Sätze zusammen wären zu
/// groß, und der für den App Store ist vom Android-Emulator ohnehin nur
/// vorläufig. `.gitignore` hält ihn draußen.
const int storeImageBudgetBytes = 8 * 1024 * 1024;

/// Die Sprachen, in denen es jedes Bild gibt.
const List<String> storeLanguages = <String>['de', 'en'];

/// Dateinamen der Szenen, gleich mit `StoreScene.fileName`. Ein Test hält die
/// beiden Listen zusammen, denn dieses Werkzeug kann kein Flutter laden.
const List<String> storeSceneNames = <String>[
  '01-karte',
  '02-geschichte',
  '03-reisebuch',
  '04-raetsel',
  '05-schnitzeljagd',
  '06-tagesgeschichte',
  '07-stadt',
  '08-rangliste',
];

/// Der Name der Feature-Grafik.
const String storeFeatureGraphicName = 'feature-grafik';

/// Ein Zielgerät mit den Pixelmaßen, die der Store verlangt.
enum StoreTarget {
  /// Google Play, Handy, 9:16.
  googlePlay(
    folder: 'google-play',
    width: 1080,
    height: 1920,
    density: 420,
    top: 24,
    bottom: 16,
  ),

  /// App Store, iPhone mit Dynamic Island (groß). Apple rechnet daraus alle
  /// kleineren Größen.
  appStore(
    folder: 'app-store',
    width: 1320,
    height: 2868,
    density: 480,
    top: 62,
    bottom: 34,
  ),

  /// Kein Store, sondern der Bildschirm im gezeichneten Handy der Reihen (P100).
  ///
  /// 19,5 zu 9 wie bei heutigen Handys. In 16:9 sah das Handy zu breit aus.
  mockup(
    folder: 'quelle',
    width: 1080,
    height: 2340,
    density: 420,
    top: 36,
    bottom: 20,
  ),

  /// Der Bildschirm im gezeichneten kleinen Tablet, 7 Zoll, 600 x 960 Punkte
  /// (E-822).
  tablet7(
    folder: 'quelle-tablet-7',
    width: 1200,
    height: 1920,
    density: 320,
    top: 24,
    bottom: 24,
  ),

  /// Der Bildschirm im gezeichneten großen Tablet, 10 Zoll, 800 x 1280 Punkte.
  tablet10(
    folder: 'quelle-tablet-10',
    width: 1600,
    height: 2560,
    density: 320,
    top: 24,
    bottom: 24,
  );

  const StoreTarget({
    required this.folder,
    required this.width,
    required this.height,
    required this.density,
    required this.top,
    required this.bottom,
  });

  /// Der Ordner unter [storeImageDirectory].
  final String folder;

  /// Breite in Pixeln.
  final int width;

  /// Höhe in Pixeln.
  final int height;

  /// Punktdichte, `density / 160` Pixel je Punkt.
  final int density;

  /// Freier Rand oben in Punkten, wie auf dem Zielgerät.
  final int top;

  /// Freier Rand unten in Punkten.
  final int bottom;
}

/// Ein Bild, das entstehen soll.
final class StoreImage {
  /// Erzeugt den Eintrag.
  const StoreImage({
    required this.target,
    required this.language,
    required this.scene,
    required this.width,
    required this.height,
  });

  /// Auf welchem Gerät es aufgenommen wird.
  final StoreTarget target;

  /// `de` oder `en`.
  final String language;

  /// Der Name der Szene.
  final String scene;

  /// Breite in Pixeln.
  final int width;

  /// Höhe in Pixeln.
  final int height;

  /// Der Pfad im Repo.
  String get path => '$storeImageDirectory/$_file';

  String get _file => '${target.folder}/$language/$scene.png';

  /// Der Pfad unter [root].
  String pathIn(String root) => '$root/$_file';
}

/// Alle Bilder, die beide Stores brauchen.
List<StoreImage> storeImages() => <StoreImage>[
  for (final StoreTarget target in <StoreTarget>[
    StoreTarget.googlePlay,
    StoreTarget.appStore,
  ])
    for (final String language in storeLanguages) ...<StoreImage>[
      for (final String scene in storeSceneNames)
        StoreImage(
          target: target,
          language: language,
          scene: scene,
          width: target.width,
          height: target.height,
        ),
      if (target == StoreTarget.googlePlay)
        StoreImage(
          target: target,
          language: language,
          scene: storeFeatureGraphicName,
          width: 1024,
          height: 500,
        ),
    ],
];

/// Die Szenen, die in den Reihen im Handy zu sehen sind (P100).
const List<String> storeRowScenes = <String>[
  '01-karte',
  '02-geschichte',
  '04-raetsel',
  '03-reisebuch',
];

/// Die Aufnahmen für die Handys der Reihen.
List<StoreImage> storeRowCaptures() => <StoreImage>[
  for (final String language in storeLanguages)
    for (final String scene in storeRowScenes)
      StoreImage(
        target: StoreTarget.mockup,
        language: language,
        scene: scene,
        width: StoreTarget.mockup.width,
        height: StoreTarget.mockup.height,
      ),
];

/// Die Szenen, die in den Reihen im Tablet zu sehen sind (E-822).
const List<String> storeTabletScenes = <String>[
  '01-karte',
  '06-tagesgeschichte',
  '02-geschichte',
  '03-reisebuch',
];

/// Die Aufnahmen für die Tablets der Reihen.
List<StoreImage> storeTabletCaptures() => <StoreImage>[
  for (final StoreTarget target in <StoreTarget>[
    StoreTarget.tablet7,
    StoreTarget.tablet10,
  ])
    for (final String language in storeLanguages)
      for (final String scene in storeTabletScenes)
        StoreImage(
          target: target,
          language: language,
          scene: scene,
          width: target.width,
          height: target.height,
        ),
];

/// Ob [path] in [root] liegt oder [root] selbst ist.
///
/// Die Reihen gehören nicht von selbst ins Repo: es ist öffentlich, und an der
/// dunklen hängt ein Foto mit ungeklärter Lizenz.
bool isInsideDirectory(String path, String root) {
  String normal(String value) {
    final String clean = Uri.directory(
      Directory(value).absolute.path,
      windows: Platform.isWindows,
    ).normalizePath().path;
    return Platform.isWindows ? clean.toLowerCase() : clean;
  }

  return normal(path).startsWith(normal(root));
}

/// Eine Aufnahme von `adb exec-out screencap`: vier Bytes je Pixel, RGBA.
final class RawScreen {
  const RawScreen._(this.width, this.height, this._bytes, this._offset);

  /// Liest den Kopf (Breite, Höhe, Format, Farbraum, je vier Bytes).
  factory RawScreen.parse(Uint8List bytes) {
    if (bytes.length < 16) {
      throw const FormatException('Aufnahme zu kurz');
    }
    final ByteData head = ByteData.sublistView(bytes, 0, 16);
    final int width = head.getUint32(0, Endian.little);
    final int height = head.getUint32(4, Endian.little);
    final int format = head.getUint32(8, Endian.little);
    if (format != 1 || bytes.length != 16 + width * height * 4) {
      throw FormatException(
        'Unerwartete Aufnahme: $width x $height, Format $format, '
        '${bytes.length} Bytes',
      );
    }
    return RawScreen._(width, height, bytes, 16);
  }

  /// Breite in Pixeln.
  final int width;

  /// Höhe in Pixeln.
  final int height;

  final Uint8List _bytes;
  final int _offset;

  /// Die linke obere Ecke als RGB, ohne Transparenz.
  Uint8List cropRgb(int cropWidth, int cropHeight) {
    if (cropWidth > width || cropHeight > height) {
      throw ArgumentError(
        'Ausschnitt $cropWidth x $cropHeight passt nicht in $width x $height',
      );
    }
    final Uint8List rgb = Uint8List(cropWidth * cropHeight * 3);
    int to = 0;
    for (int y = 0; y < cropHeight; y++) {
      int from = _offset + y * width * 4;
      for (int x = 0; x < cropWidth; x++) {
        rgb[to++] = _bytes[from];
        rgb[to++] = _bytes[from + 1];
        rgb[to++] = _bytes[from + 2];
        from += 4;
      }
    }
    return rgb;
  }
}

/// Schreibt [rgb] als PNG mit 24 Bit je Pixel, also ohne Alphakanal.
///
/// Beide Stores lehnen Transparenz ab, und `screencap -p` schreibt immer eine.
Uint8List encodeRgbPng(int width, int height, Uint8List rgb) {
  final int stride = width * 3;
  if (rgb.length != stride * height) {
    throw ArgumentError('${rgb.length} Bytes passen nicht zu $width x $height');
  }
  final Uint8List filtered = Uint8List((stride + 1) * height);
  final List<Uint8List> candidates = List<Uint8List>.generate(
    5,
    (_) => Uint8List(stride),
  );
  for (int y = 0; y < height; y++) {
    final int row = y * stride;
    final List<int> costs = List<int>.filled(5, 0);
    for (int i = 0; i < stride; i++) {
      final int value = rgb[row + i];
      final int left = i >= 3 ? rgb[row + i - 3] : 0;
      final int up = y > 0 ? rgb[row + i - stride] : 0;
      final int corner = i >= 3 && y > 0 ? rgb[row + i - stride - 3] : 0;
      for (int filter = 0; filter < 5; filter++) {
        final int predicted = switch (filter) {
          0 => 0,
          1 => left,
          2 => up,
          3 => (left + up) >> 1,
          _ => _paeth(left, up, corner),
        };
        final int byte = (value - predicted) & 0xFF;
        candidates[filter][i] = byte;
        costs[filter] += byte < 128 ? byte : 256 - byte;
      }
    }
    int best = 0;
    for (int filter = 1; filter < 5; filter++) {
      if (costs[filter] < costs[best]) {
        best = filter;
      }
    }
    final int to = y * (stride + 1);
    filtered[to] = best;
    filtered.setRange(to + 1, to + 1 + stride, candidates[best]);
  }
  final ByteData header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, _pngColorTypeRgb);
  final BytesBuilder out = BytesBuilder()..add(_pngSignature);
  _addChunk(out, 'IHDR', header.buffer.asUint8List());
  _addChunk(out, 'IDAT', ZLibCodec(level: 9).encode(filtered));
  _addChunk(out, 'IEND', const <int>[]);
  return out.toBytes();
}

/// Was der Kopf einer PNG-Datei verrät.
final class PngInfo {
  const PngInfo._(this.width, this.height, this.isRgbWithoutAlpha);

  /// Liest Maße und Farbtyp. Wirft, wenn [bytes] keine PNG-Datei sind.
  factory PngInfo.parse(Uint8List bytes) {
    for (int i = 0; i < _pngSignature.length; i++) {
      if (bytes.length < 33 || bytes[i] != _pngSignature[i]) {
        throw const FormatException('Keine PNG-Datei');
      }
    }
    final ByteData data = ByteData.sublistView(bytes);
    return PngInfo._(
      data.getUint32(16),
      data.getUint32(20),
      data.getUint8(24) == 8 && data.getUint8(25) == _pngColorTypeRgb,
    );
  }

  /// Breite in Pixeln.
  final int width;

  /// Höhe in Pixeln.
  final int height;

  /// 24 Bit je Pixel, kein Alphakanal.
  final bool isRgbWithoutAlpha;
}

const int _pngColorTypeRgb = 2;

const List<int> _pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];

int _paeth(int left, int up, int corner) {
  final int estimate = left + up - corner;
  final int toLeft = (estimate - left).abs();
  final int toUp = (estimate - up).abs();
  final int toCorner = (estimate - corner).abs();
  if (toLeft <= toUp && toLeft <= toCorner) {
    return left;
  }
  return toUp <= toCorner ? up : corner;
}

void _addChunk(BytesBuilder out, String type, List<int> data) {
  final List<int> body = <int>[...ascii.encode(type), ...data];
  out
    ..add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List())
    ..add(body)
    ..add((ByteData(4)..setUint32(0, _crc32(body))).buffer.asUint8List());
}

final List<int> _crcTable = List<int>.generate(256, (int n) {
  int value = n;
  for (int bit = 0; bit < 8; bit++) {
    value = value.isOdd ? 0xEDB88320 ^ (value >> 1) : value >> 1;
  }
  return value;
});

int _crc32(List<int> bytes) {
  int crc = 0xFFFFFFFF;
  for (final int byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return crc ^ 0xFFFFFFFF;
}

// -----------------------------------------------------------------------------
// Der Lauf am Emulator
// -----------------------------------------------------------------------------

const String _package = 'com.factguide.app';
const String _entrypoint = 'test/store_screenshots/store_main.dart';
const String _rowEntrypoint = 'tool/store_mockup_main.dart';
const String _rowComposer = 'tool/store_bilder/bauen.py';
const String _mapCleaner = 'tool/store_bilder/karten.py';
const String _apk = 'build/app/outputs/flutter-apk/app-debug.apk';
const String _readyLine = 'STORE_SCENE_READY';

Future<void> main(List<String> arguments) async {
  String option(String name, String fallback) => arguments
      .firstWhere(
        (String argument) => argument.startsWith('--$name='),
        orElse: () => '--$name=$fallback',
      )
      .substring(name.length + 3);

  final String device = option('device', 'emulator-5554');
  if (!device.startsWith('emulator-')) {
    stderr.writeln('Nur für Emulatoren, nicht für $device.');
    exitCode = 64;
    return;
  }
  final bool rows = arguments.contains('--rows');
  final String out = option('out', '');
  if (rows && (out.isEmpty || isInsideDirectory(out, '.'))) {
    stderr.writeln('--rows braucht --out=<Ordner außerhalb des Repos>.');
    exitCode = 64;
    return;
  }
  final String map = option('map', '');
  final String only = option('only', '');
  final List<StoreImage> captures = rows
      ? <StoreImage>[
          ...storeRowCaptures(),
          if (map.isNotEmpty) ...storeTabletCaptures(),
        ]
      : storeImages();
  final List<StoreImage> images = captures
      .where((StoreImage image) => image.path.contains(only))
      .toList();
  if (images.isEmpty) {
    stderr.writeln('Kein Bild passt zu --only=$only.');
    exitCode = 64;
    return;
  }
  if (rows && map.isNotEmpty) {
    await _captureInTest(out: out, map: map, only: only);
  } else if (!rows || !arguments.contains('--skip-capture')) {
    await _captureAll(
      images,
      device: device,
      entrypoint: rows ? _rowEntrypoint : _entrypoint,
      build: !arguments.contains('--skip-build'),
      pathOf: (StoreImage image) => rows ? image.pathIn(out) : image.path,
    );
  }
  if (rows) {
    writeStoreSymbols(out);
    await _composeRows(out, option('photo', ''));
  }
}

Future<void> _captureAll(
  List<StoreImage> images, {
  required String device,
  required String entrypoint,
  required bool build,
  required String Function(StoreImage) pathOf,
}) async {
  final String sdk = _androidSdk();
  final _Emulator emulator = _Emulator('$sdk/platform-tools/adb', device);
  if (build) {
    await _build(sdk, entrypoint);
  }
  await emulator.run(<String>['install', '-r', '-t', _apk]);
  try {
    await emulator.prepare();
    for (final StoreTarget target in StoreTarget.values) {
      final List<StoreImage> batch = images
          .where((StoreImage image) => image.target == target)
          .toList();
      if (batch.isEmpty) {
        continue;
      }
      await emulator.resize(target);
      for (final StoreImage image in batch) {
        final RawScreen screen = await emulator.capture(image);
        final File file = File(pathOf(image))..createSync(recursive: true);
        file.writeAsBytesSync(
          encodeRgbPng(
            image.width,
            image.height,
            screen.cropRgb(image.width, image.height),
          ),
        );
        stdout.writeln('${file.path}  ${file.lengthSync() ~/ 1024} KB');
      }
    }
  } finally {
    await emulator.restore();
  }
}

/// Nimmt die Bildschirme im Testlauf auf, siehe `tool/store_capture.dart`.
Future<void> _captureInTest({
  required String out,
  required String map,
  required String only,
}) async {
  await _start('python', <String>[_mapCleaner, map]);
  await _start(_flutter(), <String>[
    'test',
    'tool/store_capture.dart',
    '--dart-define=STORE_OUT=$out',
    '--dart-define=STORE_MAP=$map',
    '--dart-define=STORE_ONLY=$only',
  ]);
}

/// Startet [program] und wirft, wenn es scheitert.
Future<void> _start(
  String program,
  List<String> arguments, {
  Map<String, String>? environment,
}) async {
  final Process process = await Process.start(
    program,
    arguments,
    environment: environment,
    mode: ProcessStartMode.inheritStdio,
    runInShell: program.endsWith('.bat'),
  );
  final int code = await process.exitCode;
  if (code != 0) {
    throw ProcessException(program, arguments, '', code);
  }
}

/// Das `flutter`, zu dem das laufende `dart` gehört.
String _flutter() {
  // `dart` liegt im Flutter-SDK unter `bin/cache/dart-sdk/bin`.
  final String flutter = File(
    Platform.resolvedExecutable,
  ).parent.parent.parent.parent.uri.resolve('flutter').toFilePath();
  return Platform.isWindows ? '$flutter.bat' : flutter;
}

/// Setzt die Reihen aus den Aufnahmen in [out] zusammen.
///
/// Das Zeichnen übernimmt Microsoft Edge ohne Fenster, das Schneiden Python mit
/// Pillow. Beides braucht nur, wer die Bilder neu baut.
Future<void> _composeRows(String out, String photo) async {
  await _start('python', <String>[
    _rowComposer,
    '--out=$out',
    if (photo.isNotEmpty) '--photo=$photo',
  ]);
}

/// Der Ordner des Android-SDK, unter Windows als Kurzpfad ohne Leerzeichen.
///
/// Mit Leerzeichen scheitern Teile des Android-Builds, siehe
/// `docs/store/release-builds.md`.
String _androidSdk() {
  final Map<String, String> env = Platform.environment;
  final String path =
      env['ANDROID_HOME'] ??
      (Platform.isWindows
          ? '${env['LOCALAPPDATA']}\\Android\\Sdk'
          : '${env['HOME']}/Android/Sdk');
  if (!Platform.isWindows || !path.contains(' ')) {
    return path;
  }
  final String script =
      '(New-Object -ComObject Scripting.FileSystemObject)'
      ".GetFolder('$path').ShortPath";
  final ProcessResult result = Process.runSync('powershell', <String>[
    '-NoProfile',
    '-Command',
    script,
  ]);
  final String short = (result.stdout as String).trim();
  return short.isEmpty ? path : short;
}

Future<void> _build(String sdk, String entrypoint) async {
  await _start(
    _flutter(),
    <String>[
      'build',
      'apk',
      '--debug',
      '--target-platform=android-x64',
      '--target=$entrypoint',
    ],
    environment: <String, String>{'ANDROID_HOME': sdk},
  );
}

final class _Emulator {
  _Emulator(this.adb, this.device);

  final String adb;
  final String device;

  int _shot = 0;

  static const String _confirmations = 'immersive_mode_confirmations';

  String? _confirmationsBefore;

  Future<Uint8List> run(List<String> arguments) async {
    final ProcessResult result = await Process.run(adb, <String>[
      '-s',
      device,
      ...arguments,
    ], stdoutEncoding: null);
    if (result.exitCode != 0) {
      throw ProcessException(
        adb,
        arguments,
        '${result.stderr}',
        result.exitCode,
      );
    }
    return Uint8List.fromList(result.stdout as List<int>);
  }

  Future<String> shell(String command) async =>
      utf8.decode(await run(<String>['shell', command]), allowMalformed: true);

  Future<void> prepare() async {
    // Ohne das liegt beim ersten Vollbild ein Hinweis von Android im Bild.
    _confirmationsBefore = (await shell(
      'settings get secure $_confirmations',
    )).trim();
    await shell('settings put secure $_confirmations confirmed');
  }

  Future<void> resize(StoreTarget target) async {
    await shell('am force-stop $_package');
    await shell('wm size ${target.width}x${target.height}');
    await shell('wm density ${target.density}');
  }

  Future<void> restore() async {
    await shell('am force-stop $_package');
    await shell('wm size reset');
    await shell('wm density reset');
    final String? before = _confirmationsBefore;
    if (before == null) {
      return;
    }
    await shell(
      before.isEmpty || before == 'null'
          ? 'settings delete secure $_confirmations'
          : 'settings put secure $_confirmations $before',
    );
  }

  Future<RawScreen> capture(StoreImage image) async {
    final String id = '${DateTime.now().millisecondsSinceEpoch}-${_shot++}';
    final String route = Uri(
      path: '/map',
      queryParameters: <String, String>{
        'scene': image.scene,
        'lang': image.language,
        'top': '${image.target.top}',
        'bottom': '${image.target.bottom}',
        'id': id,
      },
    ).toString();
    await shell('am force-stop $_package');
    await shell("am start -n $_package/.MainActivity --es route '$route'");
    await _until(
      const Duration(seconds: 90),
      'Szene ${image.path} meldet sich nicht',
      () async =>
          (await shell('logcat -d -s flutter:V')).contains('$_readyLine $id'),
    );
    return _settled(image);
  }

  /// Wartet, bis zwei Aufnahmen hintereinander gleich sind.
  ///
  /// Auf der Karte bewegt sich immer etwas (Figur, Ballons). Dort gilt nach
  /// der Frist die letzte Aufnahme; bis dahin sind die Kacheln geladen.
  Future<RawScreen> _settled(StoreImage image) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 25));
    Uint8List last = await run(<String>['exec-out', 'screencap']);
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(seconds: 1));
      final Uint8List next = await run(<String>['exec-out', 'screencap']);
      if (base64.encode(next) == base64.encode(last)) {
        break;
      }
      last = next;
    }
    final RawScreen screen = RawScreen.parse(last);
    if (screen.width != image.target.width ||
        screen.height != image.target.height) {
      throw StateError(
        'Der Emulator liefert ${screen.width} x ${screen.height} statt '
        '${image.target.width} x ${image.target.height}',
      );
    }
    return screen;
  }

  Future<void> _until(
    Duration limit,
    String failure,
    Future<bool> Function() done,
  ) async {
    final DateTime deadline = DateTime.now().add(limit);
    while (!await done()) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException(failure, limit);
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }
}
