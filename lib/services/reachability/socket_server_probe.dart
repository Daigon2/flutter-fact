import 'dart:io';

import 'package:fact_app/services/reachability/server_reachability.dart';

/// Wie lange eine Verbindung brauchen darf, bis der Server als nicht
/// erreichbar gilt.
const Duration serverProbeTimeout = Duration(seconds: 4);

/// Eine Probe auf [server]: Verbindung auf und gleich wieder zu.
///
/// Es geht keine Anfrage hinaus, also auch keine Kennung und kein Standort. Ein
/// Verbindungsaufbau und keine Namensauflösung, weil Android Namen auch ohne
/// Netz aus dem Zwischenspeicher beantwortet.
ServerProbe socketServerProbe(Uri server) => () async {
  if (server.host.isEmpty) {
    return false;
  }
  try {
    final Socket socket = await Socket.connect(
      server.host,
      server.port,
      timeout: serverProbeTimeout,
    );
    socket.destroy();
    return true;
  } on IOException {
    return false;
  }
};
