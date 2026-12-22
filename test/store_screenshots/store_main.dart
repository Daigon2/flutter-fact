/// Die Bilder-App (P87): dieselbe App, mit dem Spielstand der Store-Bilder.
///
/// Nur `tool/store_screenshots.dart` startet sie. Welche Szene sie zeigt, steht
/// in der Startroute des Intents, zum Beispiel
/// `/map?scene=02-geschichte&lang=de&top=24&bottom=24`.
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'store_scenes.dart';

/// Diese Zeile im Protokoll sagt dem Werkzeug, dass die Szene offen ist.
const String storeSceneReadyLine = 'STORE_SCENE_READY';

void main() {
  final WidgetsBinding binding = WidgetsFlutterBinding.ensureInitialized();
  final Map<String, String> request = Uri.parse(
    binding.platformDispatcher.defaultRouteName,
  ).queryParameters;
  final StoreScene scene = StoreScene.values.firstWhere(
    (StoreScene scene) => scene.fileName == request['scene'],
  );
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  final AppLanguage language = request['lang'] == 'en'
      ? AppLanguage.en
      : AppLanguage.de;
  runApp(
    StoreSceneApp(
      scene: scene,
      language: language,
      safeArea: EdgeInsets.only(
        top: double.parse(request['top']!),
        bottom: double.parse(request['bottom']!),
      ),
    ),
  );
  unawaited(_open(binding, scene, language, request['id']!));
}

Future<void> _open(
  WidgetsBinding binding,
  StoreScene scene,
  AppLanguage language,
  String id,
) async {
  // Auf dem Gerät laufen Übergänge und Bilder in echter Zeit. Danach wartet
  // das Werkzeug zusätzlich, bis zwei Aufnahmen gleich sind.
  await Future<void>.delayed(const Duration(seconds: 3));
  await openStoreScene(binding.rootElement!, scene);
  await Future<void>.delayed(const Duration(seconds: 3));
  await settleStoreScene(binding.rootElement!, scene, language);
  if (scene == StoreScene.map) {
    await _holdBalloonFacingFront(binding);
  }
  debugPrint('$storeSceneReadyLine $id');
}

/// Hält die Karte an, wenn der nahe Ballon nach vorn zeigt.
///
/// Er dreht sich wie eine Münze, und von der Seite ist nur ein Strich zu sehen.
/// Angehalten wird die Zeit der Animationen, der Ballon selbst bleibt, wie die
/// App ihn zeichnet. Findet sich keiner, geht es nach der Frist weiter.
Future<void> _holdBalloonFacingFront(WidgetsBinding binding) async {
  // Kameraflug und Kacheln sind bis dahin fertig.
  await Future<void>.delayed(const Duration(seconds: 8));
  final DateTime deadline = DateTime.now().add(const Duration(seconds: 30));
  while (DateTime.now().isBefore(deadline)) {
    await binding.endOfFrame;
    final Element? balloon = elementWhere(
      binding.rootElement!,
      (Widget widget) =>
          widget is CustomPaint && widget.painter is FactBalloonPainter,
    );
    if (balloon == null) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      continue;
    }
    final CustomPaint paint = balloon.widget as CustomPaint;
    final double angle =
        (paint.painter! as FactBalloonPainter).spinDegrees % 360;
    if (angle < 12 || angle > 348) {
      timeDilation = 1000000;
      return;
    }
  }
}
