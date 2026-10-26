import 'package:flutter_test/flutter_test.dart';
import 'package:outer_edge_forge_candle_calculator/wax_melt_calculator.dart';

void main() {
  test('direct weight mode matches the 100 g 75/25 acceptance example', () {
    final result = WaxMeltCalculator.calculate(
      fillMode: 'weight',
      waxOnlyGrams: '100',
      fillVolume: '',
      fillVolumeUnit: 'mL',
      waxBlendDensity: '',
      calibrationVolume: '',
      calibrationVolumeUnit: 'mL',
      calibrationWaxGrams: '',
      loadPercent: 10,
      secondaryWaxPercent: 20,
      fragranceShares: const ['75', '25'],
      containerCount: 5,
    );
    expect(result.primaryWaxEach, 80);
    expect(result.secondaryWaxEach, 20);
    expect(result.combinedWaxEach, 100);
    expect(result.fragrancePartsEach, [7.5, 2.5]);
    expect(result.finishedEach, 110);
    expect(result.primaryWaxBatch, 400);
    expect(result.secondaryWaxBatch, 100);
    expect(result.combinedWaxBatch, 500);
    expect(result.fragrancePartsBatch, [37.5, 12.5]);
    expect(result.finishedBatch, 550);
    expect(result.estimatedFillWeight, isFalse);
  });

  test('volume mode uses an explicit density and accounts for fragrance', () {
    final result = WaxMeltCalculator.calculate(
      fillMode: 'volume',
      waxOnlyGrams: '',
      fillVolume: '100',
      fillVolumeUnit: 'mL',
      waxBlendDensity: '0.9',
      calibrationVolume: '',
      calibrationVolumeUnit: 'mL',
      calibrationWaxGrams: '',
      loadPercent: 10,
      secondaryWaxPercent: 20,
      fragranceShares: const ['100'],
      containerCount: 1,
    );
    expect(result.finishedEach, closeTo(90, 1e-10));
    expect(result.combinedWaxEach, closeTo(90 / 1.1, 1e-10));
    expect(result.fragranceEach, closeTo(result.combinedWaxEach * .1, 1e-10));
    expect(result.estimatedFillWeight, isTrue);
  });

  test('calibration converts US fluid ounces and rejects missing density', () {
    expect(
      WaxMeltCalculator.density(
        explicitDensity: '',
        calibrationVolume: '1',
        calibrationVolumeUnit: 'fl oz',
        calibrationWaxGrams: '29.5735295625',
      ),
      closeTo(1, 1e-10),
    );
    expect(
      () => WaxMeltCalculator.calculate(
        fillMode: 'volume',
        waxOnlyGrams: '',
        fillVolume: '100',
        fillVolumeUnit: 'mL',
        waxBlendDensity: '',
        calibrationVolume: '',
        calibrationVolumeUnit: 'mL',
        calibrationWaxGrams: '',
        loadPercent: 10,
        secondaryWaxPercent: 20,
        fragranceShares: const ['100'],
        containerCount: 1,
      ),
      throwsArgumentError,
    );
  });
}
