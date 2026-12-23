/// Doppelgänger für die Damals-Bilder, mit Bildern aus dem Test (F2).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/repositories/then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Antwortet mit [answer] oder wirft [failure] und zählt die Fragen.
final class FakeThenAndNowRepository implements ThenAndNowRepository {
  /// Erzeugt den Doppelgänger.
  FakeThenAndNowRepository([this.answer]);

  /// Die Antwort.
  ThenAndNow? answer;

  /// Was statt einer Antwort kommt.
  Exception? failure;

  /// Nach welchen Fakten gefragt wurde.
  final List<FactId> asked = <FactId>[];

  @override
  Future<ThenAndNow?> of(FactId id) async {
    asked.add(id);
    if (failure case final Exception failure) {
      throw failure;
    }
    return answer;
  }
}

/// Ein erfundenes altes Bild, 4:3 quer.
PlacePicture thenPicture() => PlacePicture(
  small: Uri.parse('https://bilder.invalid/damals_480.png'),
  large: Uri.parse('https://bilder.invalid/damals_1600.png'),
  width: 1600,
  height: 1200,
  title: 'Marktplatz',
  author: 'Erika Beispiel',
  license: 'CC BY-SA 4.0',
  sourceUrl: Uri.parse('https://commons.wikimedia.org/wiki/File:X.jpg'),
  texts: const <String, PlacePictureText>{
    'de': PlacePictureText(
      year: 'um 1890',
      altText: 'Ein Platz mit Kutschen',
      caption: 'Der Markt vor dem Umbau.',
    ),
    'en': PlacePictureText(
      year: 'around 1890',
      altText: 'A square with carriages',
      caption: 'The market before it was rebuilt.',
    ),
  },
);

/// Ein erfundenes Bild von heute, hochkant.
PlacePicture nowPicture() => PlacePicture(
  small: Uri.parse('https://bilder.invalid/heute_480.png'),
  large: Uri.parse('https://bilder.invalid/heute_1600.png'),
  width: 900,
  height: 1600,
  author: 'Max Muster',
  license: 'CC0',
  texts: const <String, PlacePictureText>{
    'de': PlacePictureText(year: '2026', altText: 'Derselbe Platz mit Tram'),
    'en': PlacePictureText(year: '2026', altText: 'The same square, a tram'),
  },
);

/// Ein Standpunkt mit Blick nach Nordosten.
const Standpoint standpointNortheast = Standpoint(
  at: FactCoordinates(latitude: 48, longitude: 11),
  bearing: 45,
);

/// Liefert die Bilder des Tests statt des Netzes.
///
/// Was in [failing] steht (ein Stück der Adresse), scheitert.
final class PictureServer {
  PictureServer._(this._bytes);

  final Map<String, List<int>> _bytes;

  /// Teile von Adressen, die gerade nicht laden.
  final Set<String> failing = <String>{};

  /// Welche Adressen gefragt wurden.
  final List<Uri> asked = <Uri>[];

  /// Zeichnet die Bilder und hängt sich für diesen Test ein.
  static Future<PictureServer> start(WidgetTester tester) async {
    final PictureServer server = PictureServer._(
      (await tester.runAsync<Map<String, List<int>>>(
        () async => <String, List<int>>{
          'damals': await _draw(400, 300, old: true),
          'heute': await _draw(225, 400, old: false),
        },
      ))!,
    );
    debugNetworkImageHttpClientProvider = () => _Client(server);
    addTearDown(
      () => PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages(),
    );
    return server;
  }

  List<int>? _answer(Uri url) {
    asked.add(url);
    if (failing.any(url.path.contains)) {
      return null;
    }
    return _bytes.entries
        .firstWhere((MapEntry<String, List<int>> e) => url.path.contains(e.key))
        .value;
  }

  static Future<List<int>> _draw(
    double width,
    double height, {
    required bool old,
  }) async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    Paint fill(int light, int dark) =>
        Paint()..color = Color(old ? light : dark);
    canvas
      ..drawRect(
        Rect.fromLTWH(0, 0, width, height),
        fill(0xFFD8C7A2, 0xFF9CC8E8),
      )
      ..drawRect(
        Rect.fromLTWH(0, height * 0.75, width, height * 0.25),
        fill(0xFF8C7650, 0xFF6F7378),
      );
    for (int i = 0; i < 4; i++) {
      final double left = width * (0.06 + i * 0.23);
      final double top = height * (0.3 + (i.isEven ? 0.08 : 0));
      final Rect house = Rect.fromLTRB(
        left,
        top,
        left + width * 0.19,
        height * 0.75,
      );
      canvas
        ..drawRect(house, fill(0xFFB39B6C, 0xFFE8B27A))
        ..drawPath(
          Path()
            ..moveTo(house.left, house.top)
            ..lineTo(house.center.dx, house.top - height * 0.12)
            ..lineTo(house.right, house.top)
            ..close(),
          fill(0xFF6B5733, 0xFFB6452C),
        );
    }
    final ui.Image image = await recorder.endRecording().toImage(
      width.round(),
      height.round(),
    );
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return data!.buffer.asUint8List();
  }
}

/// Ein Widget-Test, in dem Bilder aus einem [PictureServer] kommen dürfen.
///
/// Der Haken von Flutter muss vor dem Ende des Tests wieder frei sein, ein
/// `addTearDown` käme zu spät.
void testWithPictures(
  String description,
  Future<void> Function(WidgetTester tester) body,
) => testWidgets(description, (WidgetTester tester) async {
  try {
    await body(tester);
  } finally {
    debugNetworkImageHttpClientProvider = null;
  }
});

/// Lässt Bilder fertig laden: das Entpacken läuft außerhalb der Testuhr.
Future<void> settlePictures(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

class _Client extends Fake implements HttpClient {
  _Client(this._server);

  final PictureServer _server;

  @override
  set autoUncompress(bool value) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _Request(_server._answer(url));
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this._bytes);

  final List<int>? _bytes;

  @override
  HttpHeaders get headers => _Headers();

  @override
  Future<HttpClientResponse> close() async => _Response(_bytes);
}

class _Headers extends Fake implements HttpHeaders {}

class _Response extends Fake implements HttpClientResponse {
  _Response(this._bytes);

  final List<int>? _bytes;

  @override
  int get statusCode => _bytes == null ? HttpStatus.notFound : HttpStatus.ok;

  @override
  int get contentLength => _bytes?.length ?? 0;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_bytes!).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
}
