import 'candle_calculator.dart';
import 'recipe.dart';

/// Quantities for a printout. The saved recipe remains unchanged.
class RecipePrintData {
  RecipePrintData._({required this.recipe, required this.batchCount}) {
    waxPerContainer = CandleCalculator.parseWaxGrams(recipe.waxGrams);
    final wax = waxPerContainer;
    isWaxMelt = recipe.productType == 'waxMelt';
    fragrancePerContainer = wax == null
        ? null
        : CandleCalculator.fragrancePerContainer(wax, recipe.loadPercent);
    batchWax = wax == null ? null : wax * batchCount;
    batchFragrance = fragrancePerContainer == null
        ? null
        : fragrancePerContainer! * batchCount;
    primaryWaxPerContainer = wax == null
        ? null
        : isWaxMelt
        ? wax *
              (100 - (double.tryParse(recipe.secondaryWaxPercent) ?? 20)) /
              100
        : wax;
    secondaryWaxPerContainer = wax == null || !isWaxMelt
        ? (isWaxMelt ? null : 0)
        : wax * (double.tryParse(recipe.secondaryWaxPercent) ?? 20) / 100;
    finishedPerContainer = wax == null || fragrancePerContainer == null
        ? null
        : wax + fragrancePerContainer!;
    primaryWaxBatch = primaryWaxPerContainer == null
        ? null
        : primaryWaxPerContainer! * batchCount;
    secondaryWaxBatch = secondaryWaxPerContainer == null
        ? null
        : secondaryWaxPerContainer! * batchCount;
    finishedBatch = finishedPerContainer == null
        ? null
        : finishedPerContainer! * batchCount;
    final shares = CandleCalculator.parseBlendPercentages(
      recipe.fragrances.map((part) => part.percent).toList(),
    );
    fragrances = List.generate(recipe.fragrances.length, (index) {
      final part = recipe.fragrances[index];
      final share = shares == null ? null : shares[index];
      final eachPerContainer = share == null || fragrancePerContainer == null
          ? null
          : fragrancePerContainer! * share / 100;
      return RecipeFragrancePrintData(
        name: part.name.trim().isEmpty
            ? 'Fragrance ${index + 1}'
            : part.name.trim(),
        sharePercent: share,
        perContainerGrams: eachPerContainer,
        batchGrams: eachPerContainer == null
            ? null
            : eachPerContainer * batchCount,
      );
    });
  }

  factory RecipePrintData.forBatch(CandleRecipe recipe, int batchCount) {
    if (batchCount <= 0) {
      throw ArgumentError.value(batchCount, 'batchCount', 'Must be positive');
    }
    return RecipePrintData._(recipe: recipe, batchCount: batchCount);
  }

  final CandleRecipe recipe;
  final int batchCount;
  late final bool isWaxMelt;
  late final double? waxPerContainer;
  late final double? primaryWaxPerContainer;
  late final double? secondaryWaxPerContainer;
  late final double? finishedPerContainer;
  late final double? primaryWaxBatch;
  late final double? secondaryWaxBatch;
  late final double? finishedBatch;
  late final double? fragrancePerContainer;
  late final double? batchWax;
  late final double? batchFragrance;
  late final List<RecipeFragrancePrintData> fragrances;
}

class RecipeFragrancePrintData {
  const RecipeFragrancePrintData({
    required this.name,
    required this.sharePercent,
    required this.perContainerGrams,
    required this.batchGrams,
  });

  final String name;
  final double? sharePercent;
  final double? perContainerGrams;
  final double? batchGrams;
}
