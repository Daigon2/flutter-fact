/// Doppelgänger für Ortungsstrom und Standortzugriff (P36).
library;

import 'dart:async';

import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_service.dart';

/// Ein Ortungsdienst, dessen Ausgaben der Test setzt.
class StreamingFakeLocationService implements LocationService {
  final StreamController<DevicePosition> _controller =
      StreamController<DevicePosition>.broadcast();

  /// Ob jemand zuhört.
  bool get hasListener => _controller.hasListener;

  @override
  Stream<DevicePosition> positionUpdates() => _controller.stream;

  /// Liefert [position] an alle Zuhörer.
  void emit(DevicePosition position) => _controller.add(position);

  /// Schließt den Strom.
  Future<void> close() => _controller.close();
}

/// Ein Standortzugriff, dessen Antworten der Test setzt.
class FakeLocationPermissionService implements LocationPermissionService {
  /// Was [checkAccess] liefert.
  DeviceLocationAccess access = DeviceLocationAccess.granted;

  /// Was [requestAccess] liefert, wenn die Frage offen ist.
  DeviceLocationAccess answer = DeviceLocationAccess.granted;

  /// Wie oft das System gefragt wurde.
  int requests = 0;

  /// Wie lange die Person vor der Frage sitzt. Null heißt: das System hat gar
  /// nicht gefragt und antwortet sofort.
  Duration thinksFor = Duration.zero;

  final StreamController<void> _serviceChanges =
      StreamController<void>.broadcast();

  /// Für welchen Grund die Einstellungen geöffnet wurden.
  final List<DeviceLocationAccess> openedFor = <DeviceLocationAccess>[];

  @override
  DeviceLocationAccess? get knownAccess => null;

  @override
  Future<DeviceLocationAccess> checkAccess() async => access;

  @override
  Stream<void> serviceChanges() => _serviceChanges.stream;

  /// Jemand schaltet die Ortung des Geräts, danach gilt [next].
  void switchService(DeviceLocationAccess next) {
    access = next;
    _serviceChanges.add(null);
  }

  @override
  Future<DeviceLocationAccess> requestAccess() async {
    requests++;
    if (thinksFor > Duration.zero) {
      await Future<void>.delayed(thinksFor);
    }
    access = answer;
    return answer;
  }

  @override
  Future<void> openSettings(DeviceLocationAccess reason) async {
    openedFor.add(reason);
  }
}
