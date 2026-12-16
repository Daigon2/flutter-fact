/// Der Standortzugriff als eigener Vertrag, getrennt vom Ortungsstrom (P36).
///
/// ## Warum nicht mehr im Strom
///
/// Bis P36 fragte `GeolocatorLocationService.positionUpdates` beim ersten
/// Abonnieren selbst nach der Freigabe. Damit kam die Systemabfrage, sobald
/// die Karte stand, und die Erklärkarte der Quelle (`screen-map.jsx:4142-4175`,
/// „Standort erst nach eigener Erklärkarte abfragen“) wäre immer zu spät
/// gekommen. Jetzt fragt der Strom nie; gefragt wird nur hier, und nur die
/// Karte fragt (`location_access_providers.dart` in `discovery`).
///
/// Ein eigener Vertrag und keine zwei Methoden mehr an `LocationService`: der
/// Strom hat mehrere Verbraucher, die Freigabe genau einen.
library;

/// Was das Gerät über den Standortzugriff sagt.
enum DeviceLocationAccess {
  /// Freigegeben.
  granted,

  /// Noch offen: eine Systemabfrage würde einen Dialog zeigen.
  askable,

  /// Abgelehnt, und das System zeigt keinen Dialog mehr.
  denied,

  /// Die Ortung des Geräts ist ausgeschaltet.
  serviceOff,
}

/// Liest und erfragt den Standortzugriff.
abstract interface class LocationPermissionService {
  /// Der Zugriff, **sofort** bekannt, oder `null`.
  ///
  /// Nur der untätige Standard kennt ihn ohne Plattform. Ohne diese Abkürzung
  /// stünde jede Karte in jedem Widget-Test einen Bildaufbau lang auf
  /// „wird gelesen“, und jeder Test, der eine Ortung einspielt, müsste
  /// darauf warten.
  DeviceLocationAccess? get knownAccess;

  /// Liest den Zugriff, ohne eine Systemabfrage auszulösen.
  Future<DeviceLocationAccess> checkAccess();

  /// Löst die Systemabfrage aus, wenn sie noch offen ist, und liefert das
  /// Ergebnis.
  Future<DeviceLocationAccess> requestAccess();

  /// Öffnet die Einstellungen, die zu [reason] passen: bei [DeviceLocationAccess.serviceOff]
  /// die Ortung des Geräts, sonst die der App.
  Future<void> openSettings(DeviceLocationAccess reason);
}

/// Der untätige Standard: freigegeben, ohne je zu fragen.
///
/// Passt zu `unavailableLocationService`, dessen Strom nie etwas liefert: die
/// Karte zeigt dann „wird gesucht“, und das ist die wahre Lage. Fiele der
/// Standard auf „offen“, stünde in jedem Widget-Test der Karte die
/// Erklärkarte.
const LocationPermissionService grantedLocationPermissionService =
    _GrantedLocationPermissionService();

final class _GrantedLocationPermissionService
    implements LocationPermissionService {
  const _GrantedLocationPermissionService();

  @override
  DeviceLocationAccess? get knownAccess => DeviceLocationAccess.granted;

  @override
  Future<DeviceLocationAccess> checkAccess() async =>
      DeviceLocationAccess.granted;

  @override
  Future<DeviceLocationAccess> requestAccess() async =>
      DeviceLocationAccess.granted;

  @override
  Future<void> openSettings(DeviceLocationAccess reason) async {}
}
