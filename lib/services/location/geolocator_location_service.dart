/// Die Fassung des Ortungsdienstes, die wirklich mit `geolocator` spricht.
///
/// `package:geolocator` kommt in `lib/` nur unterhalb von
/// `lib/services/location/` vor, und Regel 21 des Prüfskripts sichert
/// diesen Zustand maschinell ab. Das Verbot trifft die ganze Paketfamilie
/// (`^package:geolocator`), also auch `geolocator_platform_interface`, wo
/// `Position` und `LocationAccuracy` liegen; genau das wäre sonst der
/// naheliegendste Umweg. Die Heimat ist das **Verzeichnis** und nicht diese
/// Datei: eine zweite Datei daneben dürfte das Paket ebenfalls importieren,
/// alles außerhalb bricht das Gate.
///
/// Was die Regel nicht leistet, und das ist das Wichtigere: sie prüft den
/// **Import**, nicht den Inhalt. Ein Dienst, der die Nutzerposition an einen
/// Ort weiterreicht, an den sie nicht gehört, passiert sie anstandslos. Wohin
/// der Aufenthaltsort fließen darf, ist eine Frage von E-07 und bleibt Sache
/// der Review.
library;

import 'dart:async';

import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Liest die Position über `geolocator`.
class GeolocatorLocationService
    implements LocationService, LocationPermissionService {
  /// Erzeugt den Dienst. Er startet nichts, bis jemand zuhört.
  ///
  /// ## Warum die Berechtigungsschritte hereingereicht werden
  ///
  /// **`Geolocator` ist statisch, und damit wären die Zweige dieser Datei
  /// ohne Gerät unprüfbar.** Nachgemessen: ohne diese Naht ließ ein Löschen
  /// der ganzen Freigabe alle Tests grün. Auf dem Gerät wäre die Folge kein
  /// Fehler, sondern Stille: der Strom liefert ohne Freigabe nur einen
  /// `PermissionDeniedException`, und die Karte stünde für immer auf der
  /// Rückfallstadt. Es sind fünf Schritte (P36): Ortung an, Freigabe
  /// lesen, fragen und die beiden Einstellungen.
  ///
  /// Dieselbe Naht wie die Uhr `now` im Karten-Host und der `MapCameraDriver`
  /// unter ihm: ein Standard, der in der App gilt, und ein Parameter, den nur
  /// ein Test setzt. `@visibleForTesting` steht am **Parameter** und nicht am
  /// Feld, weil es an einem Feld nur das Lesen bewacht: ein Konstruktoraufruf
  /// aus `lib/` liefe sonst anstandslos durch, gemessen.
  GeolocatorLocationService({
    @visibleForTesting this._checkPermission = Geolocator.checkPermission,
    @visibleForTesting this._requestPermission = Geolocator.requestPermission,
    @visibleForTesting
    this._isServiceEnabled = Geolocator.isLocationServiceEnabled,
    @visibleForTesting this._readAccuracy = Geolocator.getLocationAccuracy,
    @visibleForTesting this._positionStream = Geolocator.getPositionStream,
    @visibleForTesting this._serviceStatus = Geolocator.getServiceStatusStream,
    @visibleForTesting this._openAppSettings = Geolocator.openAppSettings,
    @visibleForTesting
    this._openLocationSettings = Geolocator.openLocationSettings,
  });

  final Future<LocationPermission> Function() _checkPermission;
  final Future<LocationPermission> Function() _requestPermission;
  final Future<bool> Function() _isServiceEnabled;
  final Future<LocationAccuracyStatus> Function() _readAccuracy;
  final Stream<Position> Function({LocationSettings? locationSettings})
  _positionStream;
  final Stream<ServiceStatus> Function() _serviceStatus;
  final Future<bool> Function() _openAppSettings;
  final Future<bool> Function() _openLocationSettings;

  /// Wie der Strom eingestellt wird.
  ///
  /// Drei Dinge der Quelle sind Parität und keine Beliebigkeit, jedes mit
  /// Begründung im Quellkommentar `screen-map.jsx:2738-2741`:
  ///
  /// * **Höchste Genauigkeit.** `enableHighAccuracy: true` (`:2748`) entspricht
  ///   [LocationAccuracy.best], dem Standard des Pakets. Ausgeschrieben und
  ///   nicht weggelassen, weil ein Standard, auf den man sich verlässt, beim
  ///   nächsten Paketwechsel still ein anderer sein kann.
  /// * **Kein Streckenfilter.** [LocationSettings.distanceFilter] bleibt `0`,
  ///   also „melde jede Bewegung". **Ausdrücklich nicht 12**: die Quelle setzt
  ///   an ihrer Ortungsquelle überhaupt keinen Filter, und die 12 Meter sind
  ///   die Totzone der **Kamera** (`:2668`, nachgebaut in
  ///   `MapCameraThresholds.followDeadZoneMeters`). Wer sie hier noch einmal
  ///   einträgt, lässt dieselbe Schwelle zweimal wirken und verliert dabei
  ///   jede Ortung, die der Audio-Beacon und das Geofencing später brauchen.
  /// * **Kein Zeitlimit.** Siehe unten.
  ///
  /// ## Was in der Quelle steht und hier fehlt
  ///
  /// **`timeout: 10000` (`:2748`) hat kein Gegenstück.**
  /// [LocationSettings.timeLimit] wirft laut eigener Doku eine
  /// `TimeoutException` auf den Strom, und ein Fehler beendet den Strom des
  /// Pakets. Die Quelle ruft dagegen nur ihren Fehlerzweig (`:2747`), der die
  /// Suchanzeige ausblendet, und `watchPosition` **sucht weiter**. Ein
  /// `timeLimit` wäre also nicht dieselbe Regel, sondern die härtere: die App
  /// gäbe die Ortung nach zehn Sekunden endgültig auf. Deshalb steht hier
  /// keines. Was dadurch fehlt, ist allein die Rückmeldung „ich suche noch",
  /// und die hat in Schritt 13 ohnehin keinen Empfänger; sie gehört zum
  /// Nutzermarker (`gpsSearching`, Schritt 16).
  ///
  /// **`maximumAge: 0` (`:2748`) hat kein Gegenstück, und der Strom liefert
  /// nicht nur frische Ortungen** (P77, E-234). Gelesen in `geolocator_apple
  /// 2.3.14`, `GeolocationHandler.m:157-173`: alte Ortungen verwirft das Paket
  /// nur für die Einzelabfrage (`:164`, älter als 5 s), der Strom reicht auch
  /// eine zwischengespeicherte `CLLocation` weiter. Unter Android setzt
  /// `geolocator_android 5.0.3` kein `setMaxUpdateAgeMillis`
  /// (`FusedLocationClient.java:102-108`), der Fused-Dienst darf also eine
  /// Ortung bis zum Intervall alt liefern. Wie alt sie ist, steht nur in ihrer
  /// eigenen Zeit, [DevicePosition.measuredAtUtc]; das Sammeln prüft sie und
  /// misst neu, siehe `CollectFactService` und `docs/rebuild/p77-messalter.md`.
  ///
  /// Bewusst kein `AndroidSettings` und kein `AppleSettings`: die Quelle setzt
  /// genau drei Optionen, und keine davon ist plattformabhängig. Die eine
  /// Ausnahme ist [plainGpsSettings].
  ///
  /// `@visibleForTesting`, damit ein Test die drei Werte festnageln kann, ohne
  /// ein Gerät zu brauchen. Der Zugriff aus `lib/` bleibt auf diese Datei
  /// beschränkt, alles andere bricht `dart analyze` ab.
  @visibleForTesting
  static const LocationSettings locationSettings = LocationSettings(
    accuracy: LocationAccuracy.best,
    distanceFilter: 0,
  );

  /// Dieselben Werte, aber am Ortungsdienst von Google vorbei (E-739).
  @visibleForTesting
  static final LocationSettings plainGpsSettings = AndroidSettings(
    accuracy: locationSettings.accuracy,
    distanceFilter: locationSettings.distanceFilter,
    forceLocationManager: true,
  );

  /// Ob jemand die „Standortgenauigkeit“ von Google abgelehnt hat. Gemerkt bis
  /// zum nächsten Start der App: Sonst käme die Frage bei jeder Rückkehr in die
  /// App wieder.
  bool _usesPlainGps = false;

  Future<bool>? _serviceCheck;

  /// Eine Antwort für alle, die gerade fragen: Dann melden sich auch alle
  /// zugleich ab. Bliebe einer am alten Strom, bekämen ihn alle wieder.
  Future<bool> _isServiceStillOn() => _serviceCheck ??= _isServiceEnabled()
      .whenComplete(() => _serviceCheck = null);

  /// Öffnet den Ortungsstrom. **Fragt nie nach der Freigabe** (P36).
  ///
  /// Eine Abfrage hier käme, sobald jemand zuhört, also vor der Erklärkarte
  /// der Quelle. Gefragt wird deshalb über [requestAccess], und das ruft nur die
  /// Karte nach „Standort erlauben“. Ohne Freigabe liefert `geolocator` hier
  /// einen Fehler auf dem Strom (`PermissionDeniedException`), und der bleibt
  /// ein Fehler, statt still zu schweigen: ein Strom, der einfach nichts
  /// sagt, wäre von einem Gerät ohne Empfang nicht unterscheidbar. Der Typ
  /// dieses Fehlers ist **kein Vertrag**.
  ///
  /// Erfragt wird ausschließlich der **Vordergrund** (`ACCESS_FINE_LOCATION`
  /// und `ACCESS_COARSE_LOCATION` im Manifest,
  /// `NSLocationWhenInUseUsageDescription` in der `Info.plist`), bewusst kein
  /// Hintergrundzugriff.
  ///
  /// ## Android ohne die Standortgenauigkeit von Google (E-739)
  ///
  /// Ist sie aus, fragt Google beim Öffnen des Stroms danach. Nach „Nein“
  /// meldet das Paket [LocationServiceDisabledException] und liefert nichts
  /// mehr (`FusedLocationClient.java:202-221`), obwohl die Ortung des Geräts
  /// an ist. Dann geht es mit [plainGpsSettings] weiter.
  @override
  Stream<DevicePosition> positionUpdates() {
    StreamSubscription<Position>? source;
    late final StreamController<DevicePosition> updates;

    void open() {
      final bool usesPlainGps = _usesPlainGps;
      source =
          _positionStream(
            locationSettings: usesPlainGps
                ? plainGpsSettings
                : locationSettings,
          ).listen(
            (Position position) => updates.add(devicePositionOf(position)),
            onError: (Object error, StackTrace stackTrace) async {
              if (usesPlainGps ||
                  error is! LocationServiceDisabledException ||
                  defaultTargetPlatform != TargetPlatform.android ||
                  !await _isServiceStillOn()) {
                if (!updates.isClosed) {
                  updates.addError(error, stackTrace);
                }
                return;
              }
              _usesPlainGps = true;
              // Erst abmelden: Das Paket teilt einen Strom unter allen.
              await source?.cancel();
              if (updates.hasListener) {
                open();
              }
            },
            onDone: updates.close,
          );
    }

    updates = StreamController<DevicePosition>(
      onListen: open,
      onPause: () => source?.pause(),
      onResume: () => source?.resume(),
      onCancel: () => source?.cancel(),
    );
    return updates.stream;
  }

  /// Ohne Plattform unbekannt; der Zugriff wird erst gelesen.
  @override
  DeviceLocationAccess? get knownAccess => null;

  @override
  Stream<void> serviceChanges() => _serviceStatus();

  /// Liest den Zugriff, ohne zu fragen.
  ///
  /// Erst die Ortung des Geräts, dann die Freigabe: mit ausgeschalteter
  /// Ortung hilft keine Freigabe, und der Hinweis muss in die
  /// Ortungseinstellungen führen, nicht in die der App.
  @override
  Future<DeviceLocationAccess> checkAccess() async {
    if (!await _isServiceStillOn()) {
      return DeviceLocationAccess.serviceOff;
    }
    return _accessWith(await _checkPermission());
  }

  /// Die Freigabe samt der Frage, ob sie den genauen Standort meint (E-676).
  ///
  /// Gefragt wird das nur mit Freigabe, ohne sie antwortet Android mit einem
  /// Fehler. `unknown` gilt als genau: dort gibt es die Unterscheidung nicht.
  Future<DeviceLocationAccess> _accessWith(
    LocationPermission permission,
  ) async {
    final DeviceLocationAccess access = deviceLocationAccessOf(permission);
    if (access != DeviceLocationAccess.granted) {
      return access;
    }
    return await _readAccuracy() == LocationAccuracyStatus.reduced
        ? DeviceLocationAccess.approximate
        : access;
  }

  /// Fragt das System, **nur** wenn die Frage noch offen ist.
  ///
  /// `deniedForever` gehört ausdrücklich nicht dazu: danach öffnet iOS
  /// keinen Dialog mehr, und `geolocator` gibt die Ablehnung sofort zurück.
  /// Wer schon zugestimmt hat, wird nicht noch einmal gefragt, außer es war nur
  /// der ungefähre Standort: dann zeigt Android ab Fassung 12 die Frage nach dem
  /// genauen. iOS zeigt sie nicht und antwortet sofort, dort bleiben die
  /// Einstellungen. Die befristete Freigabe von iOS
  /// (`requestTemporaryFullAccuracy`) ist bewusst nicht dabei: sie gilt nur bis
  /// zum Schließen der App, die Einstellungen gelten für immer.
  @override
  Future<DeviceLocationAccess> requestAccess() async {
    final DeviceLocationAccess current = await checkAccess();
    if (current != DeviceLocationAccess.askable &&
        current != DeviceLocationAccess.approximate) {
      return current;
    }
    return _accessWith(await _requestPermission());
  }

  @override
  Future<void> openSettings(DeviceLocationAccess reason) async {
    if (reason == DeviceLocationAccess.serviceOff) {
      await _openLocationSettings();
      return;
    }
    await _openAppSettings();
  }
}

/// Die Freigabe des Pakets als eigener Typ.
///
/// `unableToDetermine` kommt nur im Browser vor; dort fragt der Browser
/// selbst, es gilt also als offen.
@visibleForTesting
DeviceLocationAccess deviceLocationAccessOf(LocationPermission permission) =>
    switch (permission) {
      LocationPermission.always ||
      LocationPermission.whileInUse => DeviceLocationAccess.granted,
      LocationPermission.denied ||
      LocationPermission.unableToDetermine => DeviceLocationAccess.askable,
      LocationPermission.deniedForever => DeviceLocationAccess.denied,
    };

/// Der Weg vom Paket in den eigenen Typ.
///
/// Eigene Funktion und keine private Zeile im Dienst, aus demselben Grund wie
/// bei `mapCameraViewOf` in `map/presentation/map_surface.dart`: der Weg
/// hierdurch läuft ohne Plattformkanal nie, ein vertauschtes Paar
/// `latitude`/`longitude` käme also durch jede Suite und fiele erst am Gerät
/// auf, als Karte, die nach Somalia fliegt.
@visibleForTesting
DevicePosition devicePositionOf(Position position) => DevicePosition(
  latitude: position.latitude,
  longitude: position.longitude,
  accuracyInMeters: position.accuracy,
  measuredAtUtc: position.timestamp.toUtc(),
  speedInMetersPerSecond: _reportedSpeedOf(position),
);

/// Die gemeldete Geschwindigkeit, oder `null`, wenn keine gültige vorliegt
/// (P29).
///
/// Ohne `hasSpeed` steht in [Position.speed] der Platzhalter 0,0 (Android
/// ohne `Location.hasSpeed()`), und der hieße sonst „steht still“. iOS meldet
/// eine ungültige als −1, `geolocator_apple` lässt sie dann ganz weg.
/// Negativ und nicht endlich gelten deshalb ebenfalls als unbekannt.
double? _reportedSpeedOf(Position position) {
  final double speed = position.speed;
  if (!position.hasSpeed || !speed.isFinite || speed < 0) {
    return null;
  }
  return speed;
}
