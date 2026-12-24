/// Der Standortzugriff als eigener Vertrag, getrennt vom Ortungsstrom (P36).
///
/// ## Warum nicht im Strom
///
/// Fragte der Strom beim ersten Abonnieren selbst nach der Freigabe, käme die
/// Systemabfrage, sobald die Karte steht, und die Erklärkarte der Quelle
/// (`screen-map.jsx:4142-4175`, „Standort erst nach eigener Erklärkarte
/// abfragen“) wäre immer zu spät. Der Strom fragt deshalb nie; gefragt wird
/// nur hier, und nur die Karte fragt (`location_access_providers.dart` in
/// `discovery`).
///
/// Ein eigener Vertrag und keine zwei Methoden mehr an `LocationService`: der
/// Strom hat mehrere Verbraucher, die Freigabe genau einen.
library;

/// Was das Gerät über den Standortzugriff sagt.
enum DeviceLocationAccess {
  /// Freigegeben.
  granted,

  /// Freigegeben, aber nur ungefähr: das System nennt die Lage auf ein paar
  /// Kilometer genau. Damit lässt sich nichts sammeln (P121, E-676).
  approximate,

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

  /// Meldet sich, wenn die Ortung des Geräts an- oder ausgeschaltet wird. Wie
  /// es danach steht, sagt [checkAccess].
  Stream<void> serviceChanges();

  /// Löst die Systemabfrage aus, wenn sie noch offen ist, und liefert das
  /// Ergebnis. Ist nur der ungefähre Standort erlaubt, fragt sie nach dem
  /// genauen.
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
  Stream<void> serviceChanges() => const Stream<void>.empty();

  @override
  Future<DeviceLocationAccess> checkAccess() async =>
      DeviceLocationAccess.granted;

  @override
  Future<DeviceLocationAccess> requestAccess() async =>
      DeviceLocationAccess.granted;

  @override
  Future<void> openSettings(DeviceLocationAccess reason) async {}
}
