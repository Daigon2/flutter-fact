import 'dart:async';

import 'package:fact_app/app/theme/app_window_theme.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kurze Meldungen (E-849) und Dialoge (E-878) auf Tablets.
void main() {
  Future<Rect> notice(
    WidgetTester tester,
    Size size, {
    bool wrapped = true,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: FactTheme.light(),
        builder: (BuildContext context, Widget? child) =>
            wrapped ? AppWindowTheme(child: child!) : child!,
        home: const Scaffold(),
      ),
    );
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold)),
    ).showSnackBar(const SnackBar(content: Text('Gemerkt')));
    await tester.pumpAndSettle();
    return tester.getRect(
      find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Material),
          )
          .first,
    );
  }

  for (final Size size in const <Size>[
    Size(600, 960),
    Size(800, 1280),
    Size(1280, 800),
  ]) {
    testWidgets('schmal und mittig auf $size', (WidgetTester tester) async {
      final Rect rect = await notice(tester, size);
      expect(rect.width, 520);
      expect(rect.center.dx, size.width / 2);
      expect(rect.bottom, lessThan(size.height));
    });
  }

  for (final Size size in const <Size>[
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(507, 1024),
  ]) {
    testWidgets('auf $size wie bisher', (WidgetTester tester) async {
      final Rect rect = await notice(tester, size);
      expect(rect.width, size.width);
      expect(rect, await notice(tester, size, wrapped: false));
    });
  }

  Future<Rect> dialog(
    WidgetTester tester,
    Size size,
    FakeViewPadding camera, {
    bool wrapped = true,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = camera
      ..viewPadding = camera;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: FactTheme.light(),
        builder: (BuildContext context, Widget? child) =>
            wrapped ? AppWindowTheme(child: child!) : child!,
        home: const Scaffold(),
      ),
    );
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(Scaffold)),
        builder: (BuildContext context) =>
            const AlertDialog(title: Text('Wirklich abmelden?')),
      ),
    );
    await tester.pumpAndSettle();
    return tester.getRect(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first,
    );
  }

  testWidgets('E-878: ein Dialog steht in der Mitte, auch mit der Kamera an '
      'einer Seite', (WidgetTester tester) async {
    for (final FakeViewPadding camera in const <FakeViewPadding>[
      FakeViewPadding(left: 66),
      FakeViewPadding(right: 66),
      FakeViewPadding(top: 30),
    ]) {
      final Rect rect = await dialog(tester, const Size(1280, 800), camera);
      expect(rect.center.dx, 640, reason: '$camera');
    }
  });

  testWidgets('E-878: am Handy steht er wie bisher', (
    WidgetTester tester,
  ) async {
    const FakeViewPadding camera = FakeViewPadding(left: 47, top: 20);
    for (final Size size in const <Size>[Size(390, 844), Size(844, 390)]) {
      expect(
        await dialog(tester, size, camera),
        await dialog(tester, size, camera, wrapped: false),
      );
    }
  });

  testWidgets('beim Teilen des Bildschirms bleibt der Zustand', (
    WidgetTester tester,
  ) async {
    await notice(tester, const Size(800, 1280));
    final State before = tester.state(find.byType(Scaffold));
    tester.view.physicalSize = const Size(400, 1280);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(Scaffold)), same(before));
  });
}
