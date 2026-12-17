import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:outer_edge_forge_candle_calculator/cost_calculator.dart';
import 'package:outer_edge_forge_candle_calculator/recipe.dart';
import 'package:outer_edge_forge_candle_calculator/recipe_repository.dart';

class MemoryStore implements RecipeStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String newValue) async => value = newValue;
}

void main() {
  final twoWick = CandleRecipe(
    id: 'cedar-1',
    name: 'Cedar Evening',
    containerName: 'Amber tumbler',
    containerSize: '8',
    containerUnit: 'oz',
    waxType: 'Soy 464',
    waxGrams: '100',
    loadPercent: 8,
    fragrances: const [
      FragrancePart(name: 'Cedar', percent: '75'),
      FragrancePart(name: 'Amber', percent: '25'),
    ],
    wickQuantity: '2',
    wickSeries: 'CD',
    wickSize: '8',
    wickSpacing: '1.5',
    wickSpacingUnit: 'in',
    fragranceTemperature: '185',
    pourTemperature: '135',
    temperatureUnit: '°F',
    notes: 'Test burn after 48 hours.',
  );

  test('two-wick recipe survives a new repository instance', () async {
    final store = MemoryStore();
    await RecipeRepository(store).save(twoWick);
    final reopened = await RecipeRepository(store).load();
    expect(reopened, hasLength(1));
    final recipe = reopened.single;
    expect(recipe.containerName, 'Amber tumbler');
    expect(recipe.containerSize, '8');
    expect(recipe.containerUnit, 'oz');
    expect(recipe.waxType, 'Soy 464');
    expect(recipe.waxGrams, '100');
    expect(recipe.wickQuantity, '2');
    expect(recipe.wickSeries, 'CD');
    expect(recipe.wickSize, '8');
    expect(recipe.wickSpacing, '1.5');
    expect(recipe.wickSpacingUnit, 'in');
    expect(recipe.fragranceTemperature, '185');
    expect(recipe.pourTemperature, '135');
    expect(recipe.temperatureUnit, '°F');
    expect(recipe.fragrances.map((part) => part.percent), ['75', '25']);
    expect(recipe.fragrances.map((part) => part.name), ['Cedar', 'Amber']);
    expect(recipe.notes, 'Test burn after 48 hours.');
  });

  test('drafts, edit, duplicate, and delete are explicit', () async {
    final store = MemoryStore();
    final repo = RecipeRepository(store);
    final draft = CandleRecipe(id: repo.newId());
    await repo.save(draft);
    expect((await repo.load()).single.waxGrams, '');
    await repo.save(draft.copyWith(name: 'First draft', waxGrams: '100'));
    expect((await repo.load()).single.name, 'First draft');
    final copy = await repo.duplicate((await repo.load()).single);
    expect(copy.id, isNot(draft.id));
    expect(copy.name, 'First draft (copy)');
    expect(await repo.load(), hasLength(2));
    await repo.delete(draft.id);
    expect((await repo.load()).single.id, copy.id);
  });

  test('cost assumptions survive reload and JSON export/import', () async {
    final repository = RecipeRepository(MemoryStore());
    final withCosts = twoWick.copyWith(
      costs: const CostAssumptions(
        waxPrice: '35',
        waxPounds: '10',
        fragrances: [
          FragranceBottle(price: '10', size: '4'),
          FragranceBottle(
            price: '20',
            size: '2',
            unit: BottleUnit.fluidOz,
            netGrams: '60',
          ),
        ],
        wickUnitCost: '0.10',
        vesselCost: '1.00',
        additionalCost: '0',
      ),
    );
    await repository.save(withCosts);
    final reopened = RecipeRepository(repository.store);
    expect((await reopened.load()).single.costs!.waxPrice, '35');
    expect(
      (await reopened.load()).single.costs!.fragrances[1].unit,
      BottleUnit.fluidOz,
    );
    final backup = await reopened.exportJson();
    final copy = RecipeBackup.parse(backup).recipes.single;
    expect(copy.costs!.fragrances[1].netGrams, '60');
    final destination = RecipeRepository(MemoryStore());
    await destination.importAsCopies(await destination.inspectImport(backup));
    expect((await destination.load()).single.costs!.wickUnitCost, '0.10');
    expect(
      RecipeBackup.parse(
        RecipeBackup([twoWick]).toJsonString(),
      ).recipes.single.costs,
      isNull,
    );
  });

  test('wax melt fields and pricing survive backup roundtrip', () async {
    final melt = const CandleRecipe(
      id: 'melt-1',
      name: 'Summer clamshell',
      productType: 'waxMelt',
      containerName: '6-cavity clamshell',
      containerSize: '100',
      containerUnit: 'mL',
      waxType: 'Soy',
      waxGrams: '81.8181818181818',
      loadPercent: 10,
      fragrances: [
        FragrancePart(name: 'Cedar', percent: '75'),
        FragrancePart(name: 'Amber', percent: '25'),
      ],
      secondaryWaxType: '4625',
      secondaryWaxPercent: '20',
      fillMode: 'volume',
      fillVolume: '100',
      fillVolumeUnit: 'mL',
      waxBlendDensity: '0.9',
    );
    final decoded = RecipeBackup.parse(RecipeBackup([melt]).toJsonString());
    expect(decoded.recipes.single.productType, 'waxMelt');
    expect(decoded.recipes.single.secondaryWaxType, '4625');
    expect(decoded.recipes.single.secondaryWaxPercent, '20');
    expect(decoded.recipes.single.fillMode, 'volume');
    expect(decoded.recipes.single.waxBlendDensity, '0.9');

    // Backups written before productType was added remain candle recipes.
    final oldShape = Map<String, Object>.from(twoWick.toJson())
      ..remove('productType');
    final oldBackup = RecipeBackup.parse(
      jsonEncode({
        'format': 'oef-candle-recipes',
        'version': 1,
        'recipes': [oldShape],
      }),
    );
    expect(oldBackup.recipes.single.productType, 'candle');
  });

  test('JSON export can be limited to one product type', () async {
    final repository = RecipeRepository(MemoryStore());
    await repository.save(twoWick);
    await repository.save(
      const CandleRecipe(
        id: 'export-melt',
        name: 'Summer clamshell',
        productType: 'waxMelt',
      ),
    );

    final candles = RecipeBackup.parse(
      await repository.exportJson(productType: 'candle'),
    );
    final melts = RecipeBackup.parse(
      await repository.exportJson(productType: 'waxMelt'),
    );
    expect(candles.recipes.map((recipe) => recipe.id), ['cedar-1']);
    expect(melts.recipes.map((recipe) => recipe.id), ['export-melt']);
    expect(RecipeBackup.parse(await repository.exportJson()).recipes, hasLength(2));
  });

  test('import validates backup and keeps duplicates as copies', () async {
    final store = MemoryStore();
    final repo = RecipeRepository(store);
    await repo.save(twoWick);
    final backup = await repo.exportJson();
    final plan = await repo.inspectImport(backup);
    expect(plan.count, 1);
    expect(plan.duplicateCount, 1);
    await repo.importAsCopies(plan);
    final recipes = await repo.load();
    expect(recipes, hasLength(2));
    expect(recipes.first.name, 'Cedar Evening');
    expect(recipes.last.name, 'Cedar Evening (imported)');
    expect(recipes.last.id, isNot(recipes.first.id));
    expect(recipes.last.fragrances[0].percent, '75');

    expect(() => RecipeBackup.parse('not json'), throwsFormatException);
    expect(
      () => RecipeBackup.parse(
        '{"format":"oef-candle-recipes","version":2,"recipes":[]}',
      ),
      throwsFormatException,
    );
    expect(
      () => RecipeBackup.parse(
        backup.replaceFirst('"loadPercent": 8', '"loadPercent": "8"'),
      ),
      throwsFormatException,
    );
    expect(
      () => RecipeBackup.parse(
        backup.replaceFirst('"waxGrams": "100"', '"waxGrams": "0"'),
      ),
      throwsFormatException,
    );
    expect(
      () => RecipeBackup.parse(
        backup.replaceFirst('"wickQuantity": "2"', '"wickQuantity": "1.5"'),
      ),
      throwsFormatException,
    );
    final doubleId = RecipeBackup([twoWick, twoWick]).toJsonString();
    expect(() => RecipeBackup.parse(doubleId), throwsFormatException);
  });

  test(
    'library limit rejects writes without corrupting saved recipes',
    () async {
      final store = MemoryStore();
      store.value = RecipeBackup(
        List.generate(500, (index) => CandleRecipe(id: 'recipe-$index')),
      ).toJsonString();
      final repo = RecipeRepository(store);
      await expectLater(
        repo.save(const CandleRecipe(id: 'overflow')),
        throwsFormatException,
      );
      final plan = await repo.inspectImport(
        RecipeBackup(const [CandleRecipe(id: 'external')]).toJsonString(),
      );
      await expectLater(repo.importAsCopies(plan), throwsFormatException);
      expect(await repo.load(), hasLength(500));
    },
  );
}
