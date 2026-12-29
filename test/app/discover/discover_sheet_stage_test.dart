import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die gewünschte Stufe des Blatts „Entdecken“ (P173, S2).
void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        discoverRepositoryProvider.overrideWithValue(
          const SampleDiscoverRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  SheetStage wanted() => container.read(discoverSheetStageProvider);
  DiscoverSheetStageNotifier sheet() =>
      container.read(discoverSheetStageProvider.notifier);

  test('startet mittel', () {
    expect(wanted(), SheetStage.medium);
  });

  test('nach dem Ausblenden kommt die alte Stufe wieder', () {
    sheet().show(SheetStage.full);

    expect(
      visibleSheetStage(wanted(), const <MapSituation>{MapSituation.hunt}),
      isNull,
    );
    expect(
      visibleSheetStage(wanted(), const <MapSituation>{}),
      SheetStage.full,
    );
  });

  test('das Tutorial überschreibt die gewünschte Stufe nicht', () {
    sheet().show(SheetStage.full);

    expect(
      visibleSheetStage(wanted(), const <MapSituation>{MapSituation.tutorial}),
      SheetStage.small,
    );
    expect(wanted(), SheetStage.full);
  });

  test('Flug und Stadtwahl stellen klein ein', () {
    for (final SheetStage before in SheetStage.values) {
      sheet()
        ..show(before)
        ..makeRoomForMap();

      expect(wanted(), SheetStage.small, reason: before.name);
    }
  });

  test('Laden ändert die Stufe nie', () async {
    sheet().show(SheetStage.full);
    final subscription = container.listen(
      discoverContentProvider((citySlug: null, languageCode: 'de')),
      (_, _) {},
    );
    addTearDown(subscription.close);

    await container.read(
      discoverContentProvider((citySlug: null, languageCode: 'de')).future,
    );

    expect(wanted(), SheetStage.full);
  });

  group('Zurück', () {
    for (final SheetStage before in <SheetStage>[
      SheetStage.small,
      SheetStage.medium,
    ]) {
      test('geht von voll auf ${before.name} zurück', () {
        sheet()
          ..show(before)
          ..show(SheetStage.full);

        expect(sheet().back(), isTrue);
        expect(wanted(), before);
      });
    }

    test('merkt sich die Stufe auch, wenn voll zweimal gewünscht wird', () {
      sheet()
        ..show(SheetStage.small)
        ..show(SheetStage.full)
        ..show(SheetStage.full);

      expect(sheet().back(), isTrue);
      expect(wanted(), SheetStage.small);
    });

    test('tut unterhalb von voll nichts', () {
      for (final SheetStage stage in <SheetStage>[
        SheetStage.small,
        SheetStage.medium,
      ]) {
        sheet().show(stage);

        expect(sheet().back(), isFalse, reason: stage.name);
        expect(wanted(), stage);
      }
    });
  });
}
