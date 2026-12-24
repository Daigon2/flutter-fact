import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/presentation/map_camera_host.dart';

/// Eine Hand bewegt die Karte nach [view], so wie es am Gerät ankommt: Finger
/// auf, ziehen, das SDK meldet die Kamera, Finger weg.
///
/// Mit [fingers] `2` ist es eine Drehung oder ein Zoom, einer allein kann nur
/// schieben. Der Stillstand danach gehört dem Test (`handleCameraIdle`).
void handMoves(MapCameraHost host, MapCameraView view, {int fingers = 1}) {
  for (int i = 0; i < fingers; i++) {
    host.handleFingerDown();
  }
  host
    ..handleFingerDrag()
    ..handleCameraMove(view);
  for (int i = 0; i < fingers; i++) {
    host.handleFingerUp();
  }
}
