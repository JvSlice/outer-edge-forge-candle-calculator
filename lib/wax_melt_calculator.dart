import 'candle_calculator.dart';

/// Shared wax-melt formulas. Volume mode estimates finished mass from the
/// measured wax-blend density and assumes fragrance adds negligible volume.
class WaxMeltCalculator {
  const WaxMeltCalculator._();

  static const mlPerUsFluidOunce = 29.5735295625;

  static double? volumeMl(String value, String unit) {
    final amount = double.tryParse(value.trim());
    if (amount == null || !amount.isFinite || amount <= 0) return null;
    return unit == 'fl oz' ? amount * mlPerUsFluidOunce : amount;
  }

  static double? density({
    required String explicitDensity,
    required String calibrationVolume,
    required String calibrationVolumeUnit,
    required String calibrationWaxGrams,
  }) {
    final explicit = double.tryParse(explicitDensity.trim());
    if (explicit != null && explicit.isFinite && explicit > 0) return explicit;
    final volume = volumeMl(calibrationVolume, calibrationVolumeUnit);
    final grams = double.tryParse(calibrationWaxGrams.trim());
    if (volume == null || grams == null || !grams.isFinite || grams <= 0) {
      return null;
    }
    return grams / volume;
  }

  static WaxMeltResult calculate({
    required String fillMode,
    required String waxOnlyGrams,
    required String fillVolume,
    required String fillVolumeUnit,
    required String waxBlendDensity,
    required String calibrationVolume,
    required String calibrationVolumeUnit,
    required String calibrationWaxGrams,
    required int loadPercent,
    required double secondaryWaxPercent,
    required List<String> fragranceShares,
    required int containerCount,
  }) {
    if (!['weight', 'volume'].contains(fillMode) ||
        loadPercent < 1 ||
        loadPercent > 50 ||
        !secondaryWaxPercent.isFinite ||
        secondaryWaxPercent < 0 ||
        secondaryWaxPercent > 100 ||
        containerCount <= 0) {
      throw ArgumentError('Invalid wax-melt calculation inputs.');
    }
    final shares = CandleCalculator.parseBlendPercentages(fragranceShares);
    if (shares == null) {
      throw ArgumentError('Fragrance shares must total 100%.');
    }
    final targetVolume = fillMode == 'volume'
        ? volumeMl(fillVolume, fillVolumeUnit)
        : null;
    final blendDensity = fillMode == 'volume'
        ? density(
            explicitDensity: waxBlendDensity,
            calibrationVolume: calibrationVolume,
            calibrationVolumeUnit: calibrationVolumeUnit,
            calibrationWaxGrams: calibrationWaxGrams,
          )
        : null;
    final combinedWax = fillMode == 'weight'
        ? double.tryParse(waxOnlyGrams.trim())
        : targetVolume == null || blendDensity == null
        ? null
        : targetVolume * blendDensity / (1 + loadPercent / 100);
    if (combinedWax == null ||
        !combinedWax.isFinite ||
        combinedWax <= 0 ||
        combinedWax >= 1e21) {
      throw ArgumentError(
        fillMode == 'volume' && (targetVolume == null || blendDensity == null)
            ? 'Enter a positive fill volume and explicit density or wax-only calibration.'
            : 'Enter a positive wax-only weight.',
      );
    }
    final fragrance = combinedWax * loadPercent / 100;
    final parts = CandleCalculator.blendAmounts(fragrance, shares);
    final primary = combinedWax * (100 - secondaryWaxPercent) / 100;
    final secondary = combinedWax * secondaryWaxPercent / 100;
    final finished = combinedWax + fragrance;
    return WaxMeltResult(
      primaryWaxEach: primary,
      secondaryWaxEach: secondary,
      combinedWaxEach: combinedWax,
      fragranceEach: fragrance,
      fragrancePartsEach: parts,
      finishedEach: finished,
      primaryWaxBatch: primary * containerCount,
      secondaryWaxBatch: secondary * containerCount,
      combinedWaxBatch: combinedWax * containerCount,
      fragranceBatch: fragrance * containerCount,
      fragrancePartsBatch: [for (final part in parts) part * containerCount],
      finishedBatch: finished * containerCount,
      containerCount: containerCount,
      estimatedFillWeight: fillMode == 'volume',
      densityGramsPerMl: blendDensity,
      fillVolumeMl: targetVolume,
    );
  }
}

class WaxMeltResult {
  const WaxMeltResult({
    required this.primaryWaxEach,
    required this.secondaryWaxEach,
    required this.combinedWaxEach,
    required this.fragranceEach,
    required this.fragrancePartsEach,
    required this.finishedEach,
    required this.primaryWaxBatch,
    required this.secondaryWaxBatch,
    required this.combinedWaxBatch,
    required this.fragranceBatch,
    required this.fragrancePartsBatch,
    required this.finishedBatch,
    required this.containerCount,
    required this.estimatedFillWeight,
    required this.densityGramsPerMl,
    required this.fillVolumeMl,
  });
  final double primaryWaxEach;
  final double secondaryWaxEach;
  final double combinedWaxEach;
  final double fragranceEach;
  final List<double> fragrancePartsEach;
  final double finishedEach;
  final double primaryWaxBatch;
  final double secondaryWaxBatch;
  final double combinedWaxBatch;
  final double fragranceBatch;
  final List<double> fragrancePartsBatch;
  final double finishedBatch;
  final int containerCount;
  final bool estimatedFillWeight;
  final double? densityGramsPerMl;
  final double? fillVolumeMl;
}
