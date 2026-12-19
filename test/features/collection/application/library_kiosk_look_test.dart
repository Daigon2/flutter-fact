import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final WalletCityRecord munich = walletCityRecords.first;

  test('dunkler Einband färbt den Band unverändert (Tinte)', () {
    final WalletCityRecord p = libraryPaletteWithCover(
      munich,
      const LibraryCover(from: '#1F2A44', to: '#0E1424'),
    );
    expect(p.color, '#1F2A44');
    expect(p.colorDk, '#0E1424');
    expect(p.colorLt, '#1F2A44');
    // Name, Nummer und Region bleiben die der Stadt.
    expect(p.name, munich.name);
    expect(p.bandNo, munich.bandNo);
  });

  test('heller Einband wird für weiße Schrift abgedunkelt (Leinen)', () {
    // `wltLuma('#A8987A') > 0.3`: color 35, colorDk 45 Prozent dunkler.
    final WalletCityRecord p = libraryPaletteWithCover(
      munich,
      const LibraryCover(from: '#D8CBB0', to: '#A8987A'),
    );
    expect(p.color, '#615B4F');
    expect(p.colorDk, '#5C5443');
    expect(p.colorLt, '#D8CBB0');
  });

  test('Goldschnitt liegt knapp über der Grenze und wird abgedunkelt', () {
    final WalletCityRecord p = libraryPaletteWithCover(
      munich,
      const LibraryCover(from: '#B8862B', to: '#6E4D12'),
    );
    expect(p.color, '#78571C');
  });

  test('ohne Einband bleibt der Band, wie er ist', () {
    const LibraryVolume v = LibraryVolume(
      cityKey: 'muenchen',
      name: 'München',
      palette: walletCityDefault,
      hasOwnPalette: false,
      collected: 1,
      total: 2,
    );
    expect(libraryVolumeWithCover(v, null), same(v));
  });

  test('das gezeigte Regal trägt den Einband, das gezählte nicht', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        libraryShelfProvider.overrideWith(
          (ref) async => <LibraryVolume>[
            LibraryVolume(
              cityKey: 'muenchen',
              name: 'München',
              palette: munich,
              hasOwnPalette: true,
              collected: 1,
              total: 2,
            ),
          ],
        ),
        libraryCoverProvider.overrideWithValue(
          const LibraryCover(from: '#1F2A44', to: '#0E1424'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(libraryShelfProvider.future);

    expect(
      container.read(libraryShownShelfProvider).value!.single.palette.color,
      '#1F2A44',
    );
    // Die Aufnäher der Figur zählen weiter in Stadtfarbe.
    expect(
      container.read(libraryShelfProvider).value!.single.palette.color,
      munich.color,
    );
  });
}
