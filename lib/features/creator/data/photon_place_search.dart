/// Die Ortssuche über Photon, den Suchdienst von komoot mit Daten von
/// OpenStreetMap (P107). Bedingungen und Grenzen: `docs/rebuild/p107-ort-suche.md`.
///
/// Mit `dart:io`, weil dafür kein Paket nötig ist. Kein Abruf wird notiert oder
/// gemeldet, und kein Fehler trägt die Adresse der Anfrage weiter.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:fact_app/features/creator/data/photon_place_mapper.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';

/// Der öffentliche Server von komoot.
final Uri photonDefaultEndpoint = Uri.https('photon.komoot.io', '/api/');

/// Womit sich die App beim Anbieter ausweist: nur ihr Name. Ohne Angabe stünde
/// dort „Dart/3.12 (dart:io)“.
const String photonUserAgent = 'FACT-App';

/// So viele Serverfehler hintereinander, dann fragt die App bis zum Neustart
/// nicht mehr.
const int photonServerErrorsBeforeStop = 2;

/// So lange darf eine Suche dauern. Gemessen am 22.12.2026: 0,13 bis 0,24 s.
const Duration photonTimeout = Duration(seconds: 6);

/// Die Sprachen, die der öffentliche Server kennt. Auf jede andere antwortet er
/// mit 400.
const Set<String> _languages = <String>{'de', 'en', 'fr'};

/// Mehr als angezeigt werden, weil doppelte Treffer wegfallen.
const int _limit = 10;

/// Zehn Treffer messen etwa 5 KB. Was viel größer ist, ist keine Antwort.
const int _maxBytes = 256 * 1024;

/// Erfüllt [PlaceSearch] mit Photon.
///
/// Der öffentliche Server ist für gelegentliche Suchen da. Wer gebremst wird
/// (403, 429) oder auf einen kranken Server trifft (mehrmals 5xx), hört hier
/// deshalb ganz auf: weitere Suchen scheitern sofort, ohne Anfrage, bis die App
/// neu startet.
class PhotonPlaceSearch implements PlaceSearch {
  /// Sucht über [client] bei [endpoint].
  PhotonPlaceSearch({
    HttpClient? client,
    Uri? endpoint,
    this.timeout = photonTimeout,
  }) : _client = client ?? HttpClient(),
       _endpoint = endpoint ?? photonDefaultEndpoint {
    _client.userAgent = photonUserAgent;
  }

  final HttpClient _client;
  final Uri _endpoint;

  /// So lange darf eine Suche dauern.
  final Duration timeout;

  int _serverErrors = 0;
  bool _hasStopped = false;

  @override
  PlaceSearchCall find(PlaceQuery query) =>
      _hasStopped ? const _StoppedCall() : _PhotonCall(this, query);

  void _note(int status) {
    if (status == HttpStatus.forbidden ||
        status == HttpStatus.tooManyRequests) {
      _hasStopped = true;
    }
    _serverErrors = status >= 500 ? _serverErrors + 1 : 0;
    if (_serverErrors >= photonServerErrorsBeforeStop) {
      _hasStopped = true;
    }
  }

  /// Gibt die Verbindungen frei und bricht ab, was noch läuft.
  void close() => _client.close(force: true);

  Uri _uriOf(PlaceQuery query, String text) {
    final ({double latitude, double longitude})? near = query.near;
    return _endpoint.replace(
      queryParameters: <String, String>{
        'q': text,
        'lang': _languages.contains(query.languageCode)
            ? query.languageCode
            : 'en',
        'limit': '$_limit',
        if (near != null) ...<String, String>{
          'lat': near.latitude.toStringAsFixed(1),
          'lon': near.longitude.toStringAsFixed(1),
          // Der Umkreis der Bevorzugung, passend zur groben Gegend.
          'zoom': '10',
        },
      },
    );
  }
}

/// Eine Suche, nachdem die App aufgehört hat zu fragen.
class _StoppedCall implements PlaceSearchCall {
  const _StoppedCall();

  @override
  Future<List<FoundPlace>> get places => Future<List<FoundPlace>>.error(
    const PlaceSearchFailure(PlaceSearchFailureKind.unavailable),
  );

  @override
  void cancel() {}
}

class _PhotonCall implements PlaceSearchCall {
  _PhotonCall(this._search, this._query) {
    _timer = Timer(
      _search.timeout,
      () => _fail(PlaceSearchFailureKind.unavailable, abort: true),
    );
    // Wer abbricht, hört meist nicht mehr zu. Ohne das wäre der Abbruch ein
    // unbehandelter Fehler und landete als Absturzbericht bei Sentry.
    _done.future.ignore();
    unawaited(_run());
  }

  final PhotonPlaceSearch _search;
  final PlaceQuery _query;

  /// Die Treffer der ersten Anfrage, während die zweite läuft. Scheitert
  /// die, gelten sie.
  List<FoundPlace>? _first;

  final Completer<List<FoundPlace>> _done = Completer<List<FoundPlace>>();
  late final Timer _timer;
  HttpClientRequest? _request;

  @override
  Future<List<FoundPlace>> get places => _done.future;

  @override
  void cancel() => _fail(PlaceSearchFailureKind.cancelled, abort: true);

  Future<void> _run() async {
    final List<FoundPlace>? places = await _ask(_query.text);
    if (places == null) {
      return;
    }
    // Höchstens eine zweite Anfrage, und nur, wenn die Straße nicht dabei ist.
    final String? street = photonWithoutNumber(_query.text, places);
    if (street == null) {
      _finish(places);
      return;
    }
    _first = places;
    final List<FoundPlace>? again = await _ask(street);
    if (again != null) {
      final bool isBetter =
          again.isNotEmpty && photonWithoutNumber(_query.text, again) == null;
      _finish(isBetter ? again : places);
    }
  }

  void _finish(List<FoundPlace> places) {
    _timer.cancel();
    if (!_done.isCompleted) {
      _done.complete(places);
    }
  }

  /// Eine Anfrage. `null`, wenn sie nichts brachte; dann ist [places] fertig.
  Future<List<FoundPlace>?> _ask(String text) async {
    try {
      final HttpClientRequest request = await _search._client.getUrl(
        _search._uriOf(_query, text),
      );
      if (_done.isCompleted) {
        request.abort();
        return null;
      }
      _request = request;
      // Der Suchtext geht an diesen einen Server und an keinen, zu dem er
      // weiterleitet.
      request.followRedirects = false;
      final HttpClientResponse response = await request.close();
      _search._note(response.statusCode);
      if (response.statusCode != HttpStatus.ok) {
        // 429 und 403 heißen bei Photon: zu viel. Erneut anzufragen hilft
        // nicht, auch nicht bei 5xx.
        _fail(PlaceSearchFailureKind.unavailable, abort: true);
        return null;
      }
      final BytesBuilder bytes = BytesBuilder(copy: false);
      await for (final List<int> chunk in response) {
        bytes.add(chunk);
        if (bytes.length > _maxBytes) {
          _fail(PlaceSearchFailureKind.unavailable, abort: true);
          return null;
        }
      }
      return photonPlacesOf(
        jsonDecode(utf8.decode(bytes.takeBytes())),
        typed: text,
      );
    } on HandshakeException {
      // Falsche Uhr oder ein Anmeldeportal im WLAN: das Netz ist da, der Dienst
      // nicht.
      _fail(PlaceSearchFailureKind.unavailable);
    } on IOException {
      _fail(PlaceSearchFailureKind.offline);
    } on FormatException {
      _fail(PlaceSearchFailureKind.unavailable);
    } on StateError {
      // `close` am Client während der Anfrage.
      _fail(PlaceSearchFailureKind.cancelled);
    }
    return null;
  }

  void _fail(PlaceSearchFailureKind kind, {bool abort = false}) {
    final List<FoundPlace>? first = _first;
    if (first != null && kind != PlaceSearchFailureKind.cancelled) {
      _finish(first);
    } else {
      _timer.cancel();
      if (!_done.isCompleted) {
        _done.completeError(PlaceSearchFailure(kind));
      }
    }
    if (abort) {
      _request?.abort();
    }
  }
}
