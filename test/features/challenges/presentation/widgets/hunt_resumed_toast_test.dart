import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_resumed_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/text_contrast.dart';

/// Die Meldung „Schnitzeljagd fortgesetzt" nach einem Neustart (P21b),
/// `app.jsx:1720-1742` und `:409-422`.
void main() {
  Future<ProviderContainer> pumpToast(
    WidgetTester tester, {
    AppLanguage? language,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(
            body: Stack(children: <Widget>[HuntResumedToast()]),
          ),
        ),
      ),
    );
    return container;
  }

  void announce(ProviderContainer container, int ordinal, int count) =>
      container
          .read(huntResumedProvider.notifier)
          .show(HuntResumed(stationOrdinal: ordinal, stationCount: count));

  testWidgets('ohne Wiederherstellung steht nichts da', (tester) async {
    await pumpToast(tester, language: AppLanguage.de);

    expect(find.text('SCHNITZELJAGD FORTGESETZT'), findsNothing);
  });

  testWidgets('zeigt „fortgesetzt" und die Station, auf Deutsch', (
    tester,
  ) async {
    final ProviderContainer container = await pumpToast(
      tester,
      language: AppLanguage.de,
    );

    announce(container, 3, 7);
    await tester.pump();

    expect(find.text('SCHNITZELJAGD FORTGESETZT'), findsOneWidget);
    expect(find.text('Station 3 von 7'), findsOneWidget);
  });

  testWidgets('und auf Englisch', (tester) async {
    final ProviderContainer container = await pumpToast(
      tester,
      language: AppLanguage.en,
    );

    announce(container, 2, 5);
    await tester.pump();

    expect(find.text('SCAVENGER HUNT RESUMED'), findsOneWidget);
    expect(find.textContaining('2'), findsOneWidget);
    expect(find.textContaining('5'), findsOneWidget);
  });

  testWidgets('verschwindet nach 4,5 Sekunden und ist dann gesehen', (
    tester,
  ) async {
    final ProviderContainer container = await pumpToast(
      tester,
      language: AppLanguage.de,
    );
    announce(container, 1, 4);
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 4400));
    expect(find.text('SCHNITZELJAGD FORTGESETZT'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('SCHNITZELJAGD FORTGESETZT'), findsNothing);
    expect(container.read(huntResumedProvider), isNull);
  });

  testWidgets('nimmt keine Berührung an und wird vorgelesen', (tester) async {
    final ProviderContainer container = await pumpToast(
      tester,
      language: AppLanguage.de,
    );
    announce(container, 1, 4);
    await tester.pump();

    expect(
      find.ancestor(
        of: find.text('SCHNITZELJAGD FORTGESETZT'),
        matching: find.byWidgetPredicate(
          (Widget widget) => widget is IgnorePointer && widget.ignoring,
        ),
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is Semantics && (widget.properties.liveRegion ?? false),
      ),
      findsOneWidget,
    );
  });

  testWidgets('weiße Schrift auf der Fläche erreicht 4,5 : 1 (P57)', (
    tester,
  ) async {
    final ProviderContainer container = await pumpToast(
      tester,
      language: AppLanguage.de,
    );
    announce(container, 1, 4);
    await tester.pump();

    final DecoratedBox box = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('SCHNITZELJAGD FORTGESETZT'),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final Color fill = (box.decoration as BoxDecoration).color!;
    expect(
      contrastRatioOf(HuntResumedToast.textColor, fill),
      greaterThanOrEqualTo(4.5),
    );
  });
}
