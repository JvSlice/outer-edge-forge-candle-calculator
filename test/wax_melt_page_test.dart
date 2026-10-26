import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outer_edge_forge_candle_calculator/recipe_repository.dart';
import 'package:outer_edge_forge_candle_calculator/wax_melt_page.dart';

class _MemoryStore implements RecipeStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String newValue) async => value = newValue;
}

void main() {
  testWidgets('direct wax-melt amounts update for both waxes and batch', (
    tester,
  ) async {
    final repository = RecipeRepository(_MemoryStore());
    await tester.pumpWidget(
      MaterialApp(home: WaxMeltPage(repository: repository)),
    );

    await tester.enterText(
      find.byKey(const Key('melt-secondary-percent')),
      '25',
    );
    await tester.enterText(find.byKey(const Key('melt-container-count')), '5');
    await tester.pumpAndSettle();

    expect(find.text('75.00 g').first, findsOneWidget);
    expect(find.text('25.00 g').first, findsOneWidget);
    expect(find.text('10.00 g').first, findsOneWidget);
    expect(find.text('50.00 g').first, findsOneWidget);
    expect(find.text('500.00 g').first, findsOneWidget);
    expect(find.text('550.00 g').first, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('volume estimate requires a density or complete calibration', (
    tester,
  ) async {
    final repository = RecipeRepository(_MemoryStore());
    await tester.pumpWidget(
      MaterialApp(home: WaxMeltPage(repository: repository)),
    );

    await tester.tap(find.byKey(const Key('melt-fill-mode-weight')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finished fill volume (estimated weight)'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('explicit wax-blend density or a complete'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('melt-fill-volume')), '100');
    await tester.enterText(find.byKey(const Key('melt-density')), '0.9');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Estimated from 100.00 mL × 0.9000 g/mL'),
      findsOneWidget,
    );
    expect(find.text('81.82 g').first, findsOneWidget);
    expect(find.text('90.00 g').first, findsOneWidget);
  });

  testWidgets('a wax-melt calculation saves as a reusable recipe', (
    tester,
  ) async {
    final repository = RecipeRepository(_MemoryStore());
    await tester.pumpWidget(
      MaterialApp(home: WaxMeltPage(repository: repository)),
    );

    await tester.tap(find.byKey(const Key('melt-save-recipe-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('recipe-name')),
      'Winter melts',
    );
    await tester.ensureVisible(find.byKey(const Key('save-recipe')));
    await tester.tap(find.byKey(const Key('save-recipe')));
    await tester.pumpAndSettle();

    final saved = await repository.load();
    expect(saved, hasLength(1));
    expect(saved.single.productType, 'waxMelt');
    expect(saved.single.name, 'Winter melts');
    expect(saved.single.waxGrams, '100');
    expect(saved.single.secondaryWaxPercent, '20');
    expect(saved.single.loadPercent, 10);
    expect(find.text('Loaded recipe: Winter melts'), findsOneWidget);
  });
}
