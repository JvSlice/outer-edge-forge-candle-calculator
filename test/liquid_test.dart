import 'package:flutter/material.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outer_edge_forge_candle_calculator/liquid_batch.dart';
import 'package:outer_edge_forge_candle_calculator/liquid_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const input = {
    'name': 'Synthetic',
    'oil': 'Fixture',
    'percent': '0.4',
    'total': '500',
    'count': '4',
    'fill': '125',
    'source': 'Fixture only',
    'limit': '0.45',
    'notes': 'Demo only',
    'baseCost': '0.01',
    'oilCost': '0.2',
    'bottle': '1',
    'closure': '0.5',
    'label': '0.1',
  };
  for (final product in LiquidProduct.values) {
    LiquidBatch batch([
      Map<String, String> overrides = const {},
      bool fill = false,
    ]) => LiquidBatch.parse(product, {...input, ...overrides}, fill);
    test('${product.title} reconciles mass, yield and packaging', () {
      final b = batch();
      expect(b.base, 498);
      expect(b.oil, 2);
      expect(b.oil + b.base, b.total);
      expect(b.fill, 125);
      expect(b.cost, closeTo(11.78, 1e-9));
      expect(b.costs, contains('11.78 batch'));
      final twice = batch({'count': '8'}, true);
      expect(twice.total, 1000);
      expect(twice.oil, 4);
      expect(twice.cost, closeTo(23.56, 1e-9));
    });
    test(
      '${product.title} flags missing documentation independently from limits',
      () {
        expect(batch().over, isFalse);
        expect(batch({'limit': '0'}).over, isTrue);
        expect(batch({'source': ''}).status, contains('UNVERIFIED'));
        final unknown = batch({
          'percent': (product.maximum + 1).toString(),
          'limit': '',
        });
        expect(unknown.status, contains('OVER LIMIT'));
        expect(unknown.status, contains('UNVERIFIED'));
        expect(batch({'percent': '0.5'}).over, isTrue);
        expect(batch({'limit': '60'}).ceiling, product.maximum);
      },
    );
    test('${product.title} rejects ambiguous inputs', () {
      for (final invalid in [
        {'count': '0'},
        {'count': '2.5'},
        {'total': '200 ml'},
        {'total': 'NaN'},
        {'label': ''},
        {'percent': '101'},
        {'limit': '-1'},
      ]) {
        expect(() => batch(invalid), throwsFormatException);
      }
    });
    test('${product.title} exports product-specific recipe', () async {
      final b = batch();
      final report = b.report.join('\n');
      for (final text in [
        product.base,
        product.title,
        product.url,
        product.closure,
        'Demo only',
        'Fixture',
        '498 g',
        '0.4%',
        '11.78',
        '4 × 125 g',
      ]) {
        expect(report, contains(text));
      }
      expect(String.fromCharCodes((await liquidPdf(b)).take(4)), '%PDF');
    });
  }
  test('linen recommendation is separate from the maximum', () {
    final linen = LiquidBatch.parse(LiquidProduct.linen, {
      ...input,
      'percent': '10',
      'limit': '15',
    }, false);
    expect(linen.over, isFalse);
    expect(linen.status, contains('9%'));
    expect(linen.oil, 50);
    expect(LiquidProduct.foam.maximum, 0.5);
  });

  test('perfume has a ceiling, never a preset or assurance', () {
    LiquidBatch perfume(String pct, String limit) => LiquidBatch.parse(
      LiquidProduct.perfume,
      {...input, 'percent': pct, 'limit': limit},
      false,
    );
    expect(() => perfume('', '30'), throwsFormatException);
    expect(perfume('25', '30').ceiling, 25);
    expect(perfume('25.01', '30').over, isTrue);
    expect(perfume('20', '19').over, isTrue);
    final unknown = perfume('20', '');
    expect(unknown.over, isFalse);
    expect(unknown.status, contains('UNVERIFIED'));
    expect(unknown.oil, 100);
    expect(unknown.report.join(' '), contains('Flammable'));
  });
  testWidgets(
    'saved recipes stay isolated by product and retain net fill and costs',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      Future<void> show(LiquidProduct product) async {
        await tester.pumpWidget(
          MaterialApp(
            home: LiquidPage(key: UniqueKey(), product: product),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tap(String label) async {
        final button = find.text(label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      for (final product in LiquidProduct.values) {
        await show(product);
        expect(find.text('Recipes (1)'), findsNothing);
        await tap('Net fill');
        for (final entry in input.entries) {
          if (entry.key == 'total') continue;
          await tester.enterText(
            find.byKey(Key(entry.key)),
            entry.key == 'name' ? product.name : entry.value,
          );
        }
        await tester.pumpAndSettle();
        await tap('Save recipe');
      }
      for (final product in LiquidProduct.values) {
        await show(product);
        await tap('Recipes (1)');
        await tap('${product.name} · Fixture');
        expect(find.text('500 g · 4 × 125 g net'), findsOneWidget);
        expect(find.textContaining('11.78 batch'), findsOneWidget);
        expect(find.byKey(const Key('fill')), findsOneWidget);
        await tester.enterText(find.byKey(const Key('oil')), 'Changed');
        await tester.pumpAndSettle();
        expect(find.textContaining('UNVERIFIED'), findsOneWidget);
      }
    },
  );
}
