import 'package:flutter_test/flutter_test.dart';
import 'package:outer_edge_forge_candle_calculator/cost_calculator.dart';

void main() {
  test('acceptance quantities and unrounded batch total', () {
    final result = CostCalculator.calculate(
      waxGrams: 100,
      loadPercent: 8,
      shares: [100],
      wickQuantity: 2,
      containerCount: 5,
      costs: const CostAssumptions(
        waxPrice: '35',
        waxPounds: '10',
        fragrances: [FragranceBottle(price: '10', size: '4')],
        wickUnitCost: '0.10',
        vesselCost: '1.00',
        additionalCost: '0',
      ),
    );
    expect(CostCalculator.currencyUp(result.waxCost!), '0.78');
    expect(CostCalculator.currencyUp(result.fragranceCost!), '0.71');
    expect(CostCalculator.currencyUp(result.wickCost!), '0.20');
    expect(CostCalculator.currencyUp(result.vesselCost!), '1.00');
    expect(CostCalculator.currencyUp(result.materialCostPerContainer!), '2.68');
    expect(CostCalculator.currencyUp(result.materialCostBatch!), '13.39');
    expect(result.waxGramsBatch, 500);
    expect(result.fragranceGramsBatch, 40);
    expect(result.fragranceGramsEach.single * 5, 40);
    expect(result.missing, isEmpty);
  });

  test(
    'currency display always rounds up without changing stored precision',
    () {
      expect(CostCalculator.currencyUp(0), '0.00');
      expect(CostCalculator.currencyUp(0.28), '0.28');
      expect(CostCalculator.currencyUp(0.28000000000000003), '0.28');
      expect(CostCalculator.currencyUp(0.2800001), '0.29');
      expect(CostCalculator.currencyUp(0.000000000001), '0.01');
      expect(CostCalculator.currencyUp(13.3854857831934), '13.39');
    },
  );

  test('unequal blends use separate bottle prices', () {
    final result = CostCalculator.calculate(
      waxGrams: 100,
      loadPercent: 8,
      shares: [75, 25],
      wickQuantity: 2,
      containerCount: 5,
      costs: const CostAssumptions(
        waxPrice: '0',
        waxPounds: '1',
        fragrances: [
          FragranceBottle(price: '10', size: '4'),
          FragranceBottle(price: '20', size: '2'),
        ],
        wickUnitCost: '0',
        vesselCost: '0',
        additionalCost: '0',
      ),
    );
    expect(result.fragranceGramsEach, [6, 2]);
    expect(
      result.fragranceCosts[0],
      closeTo(6 * 10 / (4 * 28.349523125), 1e-12),
    );
    expect(
      result.fragranceCosts[1],
      closeTo(2 * 20 / (2 * 28.349523125), 1e-12),
    );
    expect(
      result.fragranceCost,
      closeTo(result.fragranceCosts[0]! + result.fragranceCosts[1]!, 1e-12),
    );
    expect(result.waxCost, 0);
    expect(result.materialCostBatch, isNotNull);
  });

  test('fluid ounces need density or net weight and never use oz mass', () {
    CostResult calculate(FragranceBottle bottle) => CostCalculator.calculate(
      waxGrams: 100,
      loadPercent: 8,
      shares: [100],
      wickQuantity: 1,
      containerCount: 1,
      costs: CostAssumptions(
        waxPrice: '0',
        waxPounds: '1',
        fragrances: [bottle],
        wickUnitCost: '0',
        vesselCost: '0',
        additionalCost: '0',
      ),
    );
    final missing = calculate(
      const FragranceBottle(price: '10', size: '4', unit: BottleUnit.fluidOz),
    );
    expect(missing.fragranceCost, isNull);
    expect(missing.materialCostPerContainer, isNull);
    expect(missing.missing, contains('fragrance 1 density or net weight'));
    final density = calculate(
      const FragranceBottle(
        price: '10',
        size: '4',
        unit: BottleUnit.fluidOz,
        density: '0.9',
      ),
    );
    expect(
      density.fragranceCost,
      closeTo(8 * 10 / (4 * 29.5735295625 * 0.9), 1e-12),
    );
    final net = calculate(
      const FragranceBottle(
        price: '10',
        size: '4',
        unit: BottleUnit.fluidOz,
        density: '0.9',
        netGrams: '100',
      ),
    );
    expect(net.fragranceCost, closeTo(0.8, 1e-12));
  });

  test('missing costs keep totals incomplete; zero price is valid', () {
    final result = CostCalculator.calculate(
      waxGrams: 100,
      loadPercent: 8,
      shares: [100],
      wickQuantity: 1,
      containerCount: 1,
      costs: const CostAssumptions(
        waxPrice: '0',
        waxPounds: '1',
        fragrances: [FragranceBottle(price: '', size: '4')],
        wickUnitCost: '0',
        vesselCost: '0',
        additionalCost: '0',
      ),
    );
    expect(result.waxCost, 0);
    expect(result.fragranceCost, isNull);
    expect(result.materialCostPerContainer, isNull);
    expect(result.missing, contains('fragrance 1 bottle price'));
    expect(
      () => CostCalculator.calculate(
        waxGrams: 100,
        loadPercent: 8,
        shares: [75, 30],
        wickQuantity: 1,
        containerCount: 1,
        costs: const CostAssumptions(
          fragrances: [FragranceBottle(), FragranceBottle()],
        ),
      ),
      throwsArgumentError,
    );
  });

  test('wax-melt cost inputs price both waxes without wick material', () {
    final result = CostCalculator.calculate(
      waxGrams: 75,
      secondaryWaxGrams: 25,
      fragranceWaxGrams: 100,
      loadPercent: 10,
      shares: [100],
      wickQuantity: 1,
      containerCount: 5,
      costs: const CostAssumptions(
        waxPrice: '45',
        waxPounds: '10',
        secondaryWaxPrice: '30',
        secondaryWaxPounds: '10',
        fragrances: [FragranceBottle(price: '10', size: '4')],
        wickUnitCost: '0',
        vesselCost: '0.20',
        additionalCost: '0',
      ),
    );
    expect(result.waxCost, closeTo(75 * 45 / (10 * 453.59237), 1e-12));
    expect(result.secondaryWaxCost, closeTo(25 * 30 / (10 * 453.59237), 1e-12));
    expect(result.wickCost, 0);
    expect(result.waxGramsBatch, 500);
    expect(result.secondaryWaxGramsBatch, 125);
    expect(result.fragranceGramsBatch, 50);

    final allSecondary = CostCalculator.calculate(
      waxGrams: 0,
      secondaryWaxGrams: 100,
      fragranceWaxGrams: 100,
      loadPercent: 10,
      shares: [100],
      wickQuantity: 1,
      containerCount: 1,
      costs: const CostAssumptions(
        secondaryWaxPrice: '30',
        secondaryWaxPounds: '10',
        fragrances: [FragranceBottle(price: '10', size: '4')],
        wickUnitCost: '0',
        vesselCost: '0',
        additionalCost: '0',
      ),
    );
    expect(allSecondary.waxCost, 0);
    expect(allSecondary.missing, isEmpty);
  });

  test('renaming a fragrance clears only its bottle assumption', () {
    const costs = CostAssumptions(
      fragrances: [
        FragranceBottle(price: '10', size: '4'),
        FragranceBottle(price: '20', size: '2'),
      ],
    );
    final aligned = costs.alignedToNames(['Cedar', 'Amber'], ['Cedar', 'Rose']);
    expect(aligned.fragrances[0].price, '10');
    expect(aligned.fragrances[1].price, '');
  });
}
