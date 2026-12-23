import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/map/domain/bearing_smoothing.dart';
import 'package:fact_app/services/orientation/device_heading.dart';
import 'package:fact_app/services/orientation/orientation_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die geglättete Blickrichtung des Handys für den Pfeil zum Standpunkt (F3),
/// `null` ohne Kompass oder wenn er seit [compassStaleAfter] schweigt.
///
/// Der Sensor läuft nur, solange jemand zuschaut und die App vorn ist.
final viewingHeadingProvider = StreamProvider.autoDispose<double?>((Ref ref) {
  if (!ref.watch(appForegroundProvider)) {
    return Stream<double?>.value(null);
  }
  SmoothedBearing? smoothed;
  return ref
      .watch(orientationServiceProvider)
      .headingUpdates()
      .map<double?>(
        (DeviceHeading heading) => (smoothed = switch (smoothed) {
          final SmoothedBearing before => before.towards(heading.degrees),
          null => SmoothedBearing(heading.degrees),
        }).degrees,
      )
      .timeout(
        compassStaleAfter,
        onTimeout: (EventSink<double?> sink) {
          smoothed = null;
          sink.add(null);
        },
      );
}, retry: (_, _) => null);
