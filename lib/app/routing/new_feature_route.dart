import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Für `redirect` einer Route nach v1 (P124): die Karte, solange [feature] aus
/// ist, sonst `null` und damit die Seite selbst.
String? mapUnlessOn(BuildContext context, NewFeature feature) =>
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(newFeaturesProvider).contains(feature)
    ? null
    : const MapRoute().location;
