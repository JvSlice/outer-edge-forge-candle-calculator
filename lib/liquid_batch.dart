import 'dart:math';

enum LiquidProduct {
  linen(
    'Linen spray',
    'Room/Linen/Body Spray Base',
    'room-body-linen-spray',
    10,
    'Linens only. No skin use. Black Tie Barn recommends up to 9%. Test on fabric.',
    'Sprayer',
  ),
  foam(
    'Foaming hand soap',
    'Foaming Hand Soap Base',
    'foaming-hand-soap',
    0.5,
    'Rinse-off hand wash only. Use a foaming pump. Do not dilute.',
    'Foaming pump',
  ),
  perfume(
    'Perfume',
    'Perfume Base (unscented)',
    'perfume',
    25,
    'Flammable alcohol base. Keep away from heat, sparks and flames. '
        'Rest covered for 48 hours, then check clarity and separation before bottling.',
    'Atomizer',
  );

  String get intendedUse => switch (this) {
    linen => 'linen spray',
    foam => 'rinse-off hand soap',
    perfume => 'perfume',
  };

  const LiquidProduct(
    this.title,
    this.base,
    this.slug,
    this.maximum,
    this.guidance,
    this.closure,
  );
  final String title, base, slug, guidance, closure;
  final double maximum;
  String get url => 'https://blacktiebarn.com/products/$slug-base-unscented';
}

String quantity(num value) {
  final rounded = value.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  return rounded == '0' && value != 0 ? value.toStringAsPrecision(5) : rounded;
}

class LiquidBatch {
  LiquidBatch._(
    this.product,
    this.fields,
    this.byFill,
    this.count,
    this.total,
    this.percent,
    this.limit,
    this.prices,
  );
  final LiquidProduct product;
  final Map<String, String> fields;
  final bool byFill;
  final int count;
  final double total, percent;
  final double? limit;
  final List<double>? prices;
  double get oil => total * (percent / 100);
  double get base => total - oil;
  double get fill => total / count;
  double? get ceiling => limit == null ? null : min(product.maximum, limit!);
  bool get documented =>
      limit != null &&
      fields['source']!.isNotEmpty &&
      fields['oil']!.isNotEmpty;
  bool get over => percent > (ceiling ?? product.maximum);
  double? get cost {
    final p = prices;
    return p == null
        ? null
        : base * p[0] + oil * p[1] + count * (p[2] + p[3] + p[4]);
  }

  static const priceKeys = [
    'baseCost',
    'oilCost',
    'bottle',
    'closure',
    'label',
  ];
  static LiquidBatch parse(
    LiquidProduct product,
    Map<String, String> input,
    bool byFill,
  ) {
    final f = {for (final e in input.entries) e.key: e.value.trim()};
    for (final key in ['name', 'source', 'oil', 'notes']) {
      f.putIfAbsent(key, () => '');
    }
    double number(String key, String label, {double max = 1e12}) {
      final raw = f[key] ?? '';
      final n = double.tryParse(raw);
      if (!RegExp(r'^([0-9]+\.?[0-9]*|\.[0-9]+)$').hasMatch(raw) ||
          n == null ||
          !n.isFinite ||
          n > max) {
        throw FormatException('Enter $label between 0 and ${quantity(max)}.');
      }
      return n;
    }

    final weight = number(
      byFill ? 'fill' : 'total',
      byFill ? 'net fill in grams' : 'batch grams',
    );
    if (weight <= 0) throw const FormatException('Weight must be positive.');
    final count = int.tryParse(f['count'] ?? '', radix: 10);
    if (count == null || count < 1 || count > 1000000000) {
      throw const FormatException(
        'Enter a positive whole bottle count (up to 1 billion).',
      );
    }
    final percent = number('percent', 'fragrance %', max: 100);
    final limit = (f['limit'] ?? '').isEmpty
        ? null
        : number('limit', 'IFRA limit %', max: 100);
    final hasCosts = priceKeys.any((key) => (f[key] ?? '').isNotEmpty);
    if (hasCosts && priceKeys.any((key) => (f[key] ?? '').isEmpty)) {
      throw const FormatException('Complete all five costs or clear them.');
    }
    final prices = priceKeys.every((key) => (f[key] ?? '').isEmpty)
        ? null
        : [for (final key in priceKeys) number(key, 'each cost')];
    return LiquidBatch._(
      product,
      Map.unmodifiable(f),
      byFill,
      count,
      byFill ? weight * count : weight,
      percent,
      limit,
      prices,
    );
  }

  String get status => [
    if (over) 'OVER LIMIT — do not use.',
    if (!documented)
      'UNVERIFIED — check the current IFRA certificate for this fragrance and intended use.',
    if (documented && !over)
      'Within entered limits. Compatibility and safety are unverified.',
    if (limit != null)
      'Lower limit · ${quantity(ceiling!)}% (base and entered IFRA limit).',
    if (product == LiquidProduct.linen && percent > 9)
      'Above the 9% recommendation.',
  ].join('\n');

  String get yieldText =>
      '${quantity(total)} g · $count × ${quantity(fill)} g net';
  String get ingredients => [
    'Base · ${quantity(100 - percent)}% · ${quantity(base)} g',
    'Fragrance · ${quantity(percent)}% · ${quantity(oil)} g',
    'Per bottle · ${quantity(base / count)} g base + ${quantity(oil / count)} g fragrance',
  ].join('\n');
  String get costs => prices == null
      ? 'Costs not entered'
      : '\$${cost!.toStringAsFixed(2)} batch · \$${(cost! / count).toStringAsFixed(2)} per bottle';
  List<String> get report => [
    product.title,
    fields['name']!,
    'Black Tie Barn ${product.base}',
    product.url,
    product.guidance,
    'Base maximum · ${quantity(product.maximum)}%',
    'Fragrance · ${fields['oil']!.isEmpty ? 'Unspecified' : fields['oil']}',
    'Intended-use IFRA limit · ${limit == null ? 'Missing' : '${quantity(limit!)}%'}',
    'Certificate reference · ${fields['source']!.isEmpty ? 'Missing' : fields['source']}',
    status,
    'Check compatibility before use. Calculations do not establish safety.',
    byFill ? 'Yield from net fill' : 'Yield from finished batch',
    yieldText,
    'Finished weight breakdown',
    ingredients,
    costs,
    if (prices != null) ...[
      'USD/g · Base ${prices![0]} · Fragrance ${prices![1]}',
      'USD each · Bottle ${prices![2]} · ${product.closure} ${prices![3]} · Label ${prices![4]}',
    ],
    'Notes · ${fields['notes']}',
  ];
}
