import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'candle_calculator.dart';
import 'cost_page.dart';
import 'fragrance_ratios.dart';
import 'fragrance_share_sliders.dart';
import 'recipe.dart';
import 'recipe_pages.dart';
import 'recipe_repository.dart';
import 'wax_melt_calculator.dart';

class WaxMeltPage extends StatefulWidget {
  const WaxMeltPage({super.key, required this.repository});
  final RecipeRepository repository;
  @override
  State<WaxMeltPage> createState() => _WaxMeltPageState();
}

class _WaxMeltPageState extends State<WaxMeltPage> {
  final _containerName = TextEditingController();
  final _containerSize = TextEditingController();
  final _fillVolume = TextEditingController();
  final _waxGrams = TextEditingController(text: '100');
  final _waxName = TextEditingController();
  final _secondaryWaxName = TextEditingController(text: '4625');
  final _secondaryPercent = TextEditingController(text: '20');
  final _load = TextEditingController(text: '10');
  final _containers = TextEditingController(text: '1');
  final _density = TextEditingController();
  final _calibrationVolume = TextEditingController();
  final _calibrationWeight = TextEditingController();
  final _names = List.generate(3, (_) => TextEditingController());
  final _shares = List.generate(
    3,
    (i) => TextEditingController(text: i == 0 ? '100' : ''),
  );
  int _fragranceCount = 1;
  String _fillMode = 'weight';
  String _volumeUnit = 'mL';
  String _calibrationUnit = 'mL';
  CandleRecipe? _active;
  String? _message;

  @override
  void dispose() {
    for (final c in [
      _containerName,
      _containerSize,
      _fillVolume,
      _waxGrams,
      _waxName,
      _secondaryWaxName,
      _secondaryPercent,
      _load,
      _containers,
      _density,
      _calibrationVolume,
      _calibrationWeight,
      ..._names,
      ..._shares,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setFragranceCount(int count) => setState(() {
    _fragranceCount = count;
    final equal = FragranceRatios.equal(count);
    for (var i = 0; i < count; i++) {
      _shares[i].text = equal[i];
    }
  });

  void _setShares(List<String> values) => setState(() {
    for (var i = 0; i < values.length; i++) {
      _shares[i].text = values[i];
    }
  });

  List<FragrancePart> get _fragrances => [
    for (var i = 0; i < _fragranceCount; i++)
      FragrancePart(name: _names[i].text, percent: _shares[i].text),
  ];

  int? get _containerCount =>
      CandleCalculator.parseContainerCount(_containers.text);
  int? get _loadPercent {
    final value = int.tryParse(_load.text.trim());
    return value != null && value >= 1 && value <= 50 ? value : null;
  }

  double? get _secondaryShare {
    final value = double.tryParse(_secondaryPercent.text.trim());
    return value != null && value.isFinite && value >= 0 && value <= 100
        ? value
        : null;
  }

  WaxMeltResult? _calculate({bool showError = false}) {
    try {
      final count = _containerCount;
      final load = _loadPercent;
      final secondary = _secondaryShare;
      if (count == null) {
        throw ArgumentError('Enter a positive whole number of containers.');
      }
      if (load == null) {
        throw ArgumentError('Enter a fragrance load from 1% to 50%.');
      }
      if (secondary == null) {
        throw ArgumentError('4625 percentage must be between 0% and 100%.');
      }
      return WaxMeltCalculator.calculate(
        fillMode: _fillMode,
        waxOnlyGrams: _waxGrams.text,
        fillVolume: _fillVolume.text,
        fillVolumeUnit: _volumeUnit,
        waxBlendDensity: _density.text,
        calibrationVolume: _calibrationVolume.text,
        calibrationVolumeUnit: _calibrationUnit,
        calibrationWaxGrams: _calibrationWeight.text,
        loadPercent: load,
        secondaryWaxPercent: secondary,
        fragranceShares: [
          for (var i = 0; i < _fragranceCount; i++) _shares[i].text,
        ],
        containerCount: count,
      );
    } catch (error) {
      if (showError) {
        setState(
          () => _message = error.toString().replaceFirst('ArgumentError: ', ''),
        );
      }
      return null;
    }
  }

  CandleRecipe _recipe({String? id, CandleRecipe? base}) {
    final result = _calculate();
    final formulaGrams = _fillMode == 'weight'
        ? _waxGrams.text.trim()
        : (result?.combinedWaxEach.toStringAsPrecision(15) ?? '');
    final fragrances = _fragrances;
    final source =
        base ??
        CandleRecipe(
          id: id ?? widget.repository.newId(),
          productType: 'waxMelt',
        );
    return source.copyWith(
      id: id ?? source.id,
      productType: 'waxMelt',
      containerName: _containerName.text,
      containerSize: _fillMode == 'volume'
          ? _fillVolume.text
          : _containerSize.text,
      containerUnit: _fillMode == 'volume' ? _volumeUnit : 'mL',
      waxType: _waxName.text,
      waxGrams: formulaGrams,
      loadPercent: _loadPercent ?? 10,
      fragrances: fragrances,
      wickQuantity: '',
      wickSeries: '',
      wickSize: '',
      wickSpacing: '',
      wickArrangement: '',
      secondaryWaxType: _secondaryWaxName.text,
      secondaryWaxPercent: _secondaryPercent.text,
      fillMode: _fillMode,
      fillVolume: _fillVolume.text,
      fillVolumeUnit: _volumeUnit,
      waxBlendDensity: _density.text,
      calibrationVolume: _calibrationVolume.text,
      calibrationWaxGrams: _calibrationWeight.text,
      calibrationVolumeUnit: _calibrationUnit,
    );
  }

  void _applyRecipe(CandleRecipe recipe) {
    _active = recipe;
    _containerName.text = recipe.containerName;
    _containerSize.text = recipe.containerSize;
    _fillMode = recipe.fillMode;
    _volumeUnit = recipe.fillVolumeUnit;
    _calibrationUnit = recipe.calibrationVolumeUnit;
    _fillVolume.text = recipe.fillVolume;
    _waxGrams.text = recipe.waxGrams;
    _waxName.text = recipe.waxType;
    _secondaryWaxName.text = recipe.secondaryWaxType;
    _secondaryPercent.text = recipe.secondaryWaxPercent;
    _load.text = '${recipe.loadPercent}';
    _density.text = recipe.waxBlendDensity;
    _calibrationVolume.text = recipe.calibrationVolume;
    _calibrationWeight.text = recipe.calibrationWaxGrams;
    _fragranceCount = recipe.fragrances.length;
    for (var i = 0; i < 3; i++) {
      _names[i].text = i < _fragranceCount ? recipe.fragrances[i].name : '';
      _shares[i].text = i < _fragranceCount ? recipe.fragrances[i].percent : '';
    }
    _message = null;
  }

  Future<void> _openRecipes() async {
    final loaded = await Navigator.of(context).push<CandleRecipe>(
      MaterialPageRoute(
        builder: (_) => RecipeLibraryPage(
          repository: widget.repository,
          newRecipeTemplate: _recipe(),
          loadProductType: 'waxMelt',
        ),
      ),
    );
    if (loaded == null || !mounted) return;
    setState(() {
      _applyRecipe(loaded);
      _containers.text = '1';
    });
  }

  Future<void> _saveAsRecipe() async {
    final current = _calculate(showError: true);
    if (current == null) return;
    CandleRecipe? base = _active;
    if (base != null) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Save wax melt recipe'),
          content: Text(
            'Create a new recipe or update “${base!.displayName}”?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              key: const Key('melt-save-new-choice'),
              onPressed: () => Navigator.pop(ctx, 'new'),
              child: const Text('Save new recipe'),
            ),
            FilledButton(
              key: const Key('melt-update-choice'),
              onPressed: () => Navigator.pop(ctx, 'update'),
              child: const Text('Update loaded recipe'),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'update') {
        final matches = (await widget.repository.load()).where(
          (item) => item.id == base!.id,
        );
        if (matches.isEmpty) {
          setState(
            () => _message =
                'Loaded recipe was deleted. Save it as a new recipe instead.',
          );
          return;
        }
        base = matches.single;
        if (!mounted) return;
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Overwrite saved wax melt recipe?'),
            content: Text(
              'Update “${base!.displayName}” with the current melt formula?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const Key('melt-confirm-update'),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
        if (confirm != true || !mounted) return;
      } else {
        base = null;
      }
    }
    final seed = _recipe(id: base?.id ?? widget.repository.newId(), base: base);
    final saved = await Navigator.of(context).push<CandleRecipe>(
      MaterialPageRoute(
        builder: (_) => RecipeEditorPage(
          repository: widget.repository,
          recipe: seed,
          requireUsableFormula: true,
        ),
      ),
    );
    if (!mounted || saved == null) return;
    setState(() {
      _applyRecipe(saved);
      _message = 'Saved “${saved.displayName}”. It is available in Wax Melt Recipes.';
    });
  }

  Future<void> _openCosts() async {
    final recipe = _recipe(base: _active);
    final count = _containerCount;
    if (_calculate(showError: true) == null || count == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CostPage(
          repository: widget.repository,
          initialRecipe: recipe,
          initialContainers: '$count',
        ),
      ),
    );
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start a new wax melt calculation?'),
        content: const Text(
          'Clear the current calculator fields and loaded recipe association? Saved recipes and cost snapshots stay unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('clear-melt-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _active = null;
      _containerName.clear();
      _containerSize.clear();
      _fillVolume.clear();
      _waxGrams.text = '100';
      _waxName.clear();
      _secondaryWaxName.text = '4625';
      _secondaryPercent.text = '20';
      _load.text = '10';
      _containers.text = '1';
      _density.clear();
      _calibrationVolume.clear();
      _calibrationWeight.clear();
      _fillMode = 'weight';
      _volumeUnit = 'mL';
      _calibrationUnit = 'mL';
      _fragranceCount = 1;
      _names[0].clear();
      _shares[0].text = '100';
      for (var i = 1; i < 3; i++) {
        _names[i].clear();
        _shares[i].clear();
      }
      _message = 'Wax melt calculator cleared.';
    });
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String key, {
    bool decimal = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(key),
      controller: controller,
      keyboardType: decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      onChanged: (_) => setState(() => _message = null),
      decoration: InputDecoration(labelText: label),
    ),
  );

  Widget _section(String title, List<Widget> children) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.copper,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );

  Widget _row(String label, double? value, {String unit = 'g'}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value == null ? '—' : '${value.toStringAsFixed(2)} $unit',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final result = _calculate();
    final blend = CandleCalculator.parseBlendPercentages([
      for (var i = 0; i < _fragranceCount; i++) _shares[i].text,
    ]);
    return Scaffold(
      appBar: AppBar(title: const Text('Wax Melts / Clamshells')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Wax-melt batch calculator',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.copper,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _active == null
                          ? 'Direct wax weight or calibrated fill-volume estimate.'
                          : 'Loaded recipe: ${_active!.displayName}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('melt-recipes-button'),
                          onPressed: _openRecipes,
                          icon: const Icon(Icons.book_outlined),
                          label: const Text('Wax Melt Recipes'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('melt-cost-button'),
                          onPressed: _openCosts,
                          icon: const Icon(Icons.calculate_outlined),
                          label: const Text('Material costs'),
                        ),
                        FilledButton.icon(
                          key: const Key('melt-save-recipe-button'),
                          onPressed: _saveAsRecipe,
                          icon: const Icon(Icons.bookmark_add_outlined),
                          label: const Text('Save as Recipe'),
                        ),
                        if (_active != null || _waxGrams.text.isNotEmpty)
                          OutlinedButton.icon(
                            key: const Key('melt-clear-button'),
                            onPressed: _clear,
                            icon: const Icon(Icons.restart_alt),
                            label: const Text('New / Clear'),
                          ),
                      ],
                    ),
                    if (_message != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          _message!,
                          style: const TextStyle(color: AppColors.copper),
                        ),
                      ),
                    const SizedBox(height: 16),
                    _section('Container and fill', [
                      _field(
                        _containerName,
                        'Container name / type',
                        'melt-container-name',
                      ),
                      _field(
                        _containerSize,
                        'Container size (optional)',
                        'melt-container-size',
                        decimal: true,
                      ),
                      DropdownButtonFormField<String>(
                        key: ValueKey('melt-fill-mode-$_fillMode'),
                        initialValue: _fillMode,
                        decoration: const InputDecoration(
                          labelText: 'Fill input mode',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'weight',
                            child: Text('Measured wax-only weight'),
                          ),
                          DropdownMenuItem(
                            value: 'volume',
                            child: Text(
                              'Finished fill volume (estimated weight)',
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          _fillMode = v ?? 'weight';
                          _message = null;
                        }),
                      ),
                      const SizedBox(height: 12),
                      if (_fillMode == 'weight')
                        _field(
                          _waxGrams,
                          'Measured combined wax-only fill (g)',
                          'melt-wax-grams',
                          decimal: true,
                        )
                      else ...[
                        _field(
                          _fillVolume,
                          'Desired finished fill volume',
                          'melt-fill-volume',
                          decimal: true,
                        ),
                        DropdownButtonFormField<String>(
                          key: ValueKey('melt-volume-unit-$_volumeUnit'),
                          initialValue: _volumeUnit,
                          decoration: const InputDecoration(
                            labelText: 'Finished fill volume unit',
                          ),
                          items: const [
                            DropdownMenuItem(value: 'mL', child: Text('mL')),
                            DropdownMenuItem(
                              value: 'fl oz',
                              child: Text('US fl oz'),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _volumeUnit = v ?? 'mL'),
                        ),
                        _field(
                          _density,
                          'Wax-blend density (g/mL), if known',
                          'melt-density',
                          decimal: true,
                        ),
                        const Text(
                          'Or calibrate with a known volume of wax-only fill and its measured wax-only weight. The measured grams are divided by the calibrated volume; no 1 mL = 1 g assumption is made.',
                          style: TextStyle(color: AppColors.muted, height: 1.4),
                        ),
                        const SizedBox(height: 10),
                        _field(
                          _calibrationVolume,
                          'Calibration volume',
                          'melt-calibration-volume',
                          decimal: true,
                        ),
                        DropdownButtonFormField<String>(
                          key: ValueKey('melt-cal-unit-$_calibrationUnit'),
                          initialValue: _calibrationUnit,
                          decoration: const InputDecoration(
                            labelText: 'Calibration volume unit',
                          ),
                          items: const [
                            DropdownMenuItem(value: 'mL', child: Text('mL')),
                            DropdownMenuItem(
                              value: 'fl oz',
                              child: Text('US fl oz'),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _calibrationUnit = v ?? 'mL'),
                        ),
                        _field(
                          _calibrationWeight,
                          'Measured wax-only weight (g)',
                          'melt-calibration-grams',
                          decimal: true,
                        ),
                      ],
                      _field(
                        _containers,
                        'Number of containers',
                        'melt-container-count',
                        decimal: true,
                      ),
                    ]),
                    _section('Wax blend and fragrance', [
                      _field(
                        _waxName,
                        'Primary wax name / type',
                        'melt-primary-wax',
                      ),
                      _field(
                        _secondaryWaxName,
                        'Secondary wax name / type',
                        'melt-secondary-wax',
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _field(
                              _secondaryPercent,
                              '4625 share of combined wax (%)',
                              'melt-secondary-percent',
                              decimal: true,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Primary wax share',
                                ),
                                child: Text(
                                  _secondaryShare == null
                                      ? '—'
                                      : '${(100 - _secondaryShare!).toStringAsFixed(2)}%',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      _field(
                        _load,
                        'Fragrance load (% of combined wax)',
                        'melt-fragrance-load',
                        decimal: true,
                      ),
                      DropdownButtonFormField<int>(
                        key: ValueKey('melt-fragrance-count-$_fragranceCount'),
                        initialValue: _fragranceCount,
                        decoration: const InputDecoration(
                          labelText: 'Number of fragrances',
                        ),
                        items: [1, 2, 3]
                            .map(
                              (count) => DropdownMenuItem(
                                value: count,
                                child: Text('$count'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) _setFragranceCount(v);
                        },
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < _fragranceCount; i++)
                        _field(
                          _names[i],
                          'Fragrance ${i + 1} name',
                          'melt-fragrance-name-$i',
                        ),
                      FragranceShareSliders(
                        entries: [
                          for (var i = 0; i < _fragranceCount; i++)
                            _shares[i].text,
                        ],
                        keyPrefix: 'melt-fragrance-share',
                        onChanged: _setShares,
                      ),
                    ]),
                    if (result == null)
                      _section('Calculation status', [
                        Text(
                          _fillMode == 'volume' &&
                                  (_fillVolume.text.trim().isEmpty ||
                                      (_density.text.trim().isEmpty &&
                                          (_calibrationVolume.text
                                                  .trim()
                                                  .isEmpty ||
                                              _calibrationWeight.text
                                                  .trim()
                                                  .isEmpty)))
                              ? 'Enter a positive finished fill volume and explicit wax-blend density or a complete wax-only calibration.'
                              : 'Enter positive values and fragrance shares totaling 100%.',
                          style: const TextStyle(color: AppColors.error),
                        ),
                      ])
                    else ...[
                      _section('Per container', [
                        if (result.estimatedFillWeight)
                          Text(
                            'Estimated from ${result.fillVolumeMl!.toStringAsFixed(2)} mL × ${result.densityGramsPerMl!.toStringAsFixed(4)} g/mL. Assumption: fragrance adds mass and negligible volume; this is an estimate, not a measured fill weight.',
                            style: const TextStyle(
                              color: AppColors.muted,
                              height: 1.4,
                            ),
                          ),
                        _row(
                          _waxName.text.trim().isEmpty
                              ? 'Primary wax'
                              : _waxName.text.trim(),
                          result.primaryWaxEach,
                        ),
                        _row(
                          _secondaryWaxName.text.trim().isEmpty
                              ? '4625 wax'
                              : _secondaryWaxName.text.trim(),
                          result.secondaryWaxEach,
                        ),
                        _row('Combined wax only', result.combinedWaxEach),
                        _row('Total fragrance', result.fragranceEach),
                        for (var i = 0; i < _fragranceCount; i++)
                          _row(
                            '${_names[i].text.trim().isEmpty ? 'Fragrance ${i + 1}' : _names[i].text.trim()} (${blend?[i].toStringAsFixed(0) ?? '—'}%)',
                            result.fragrancePartsEach[i],
                          ),
                        _row('Finished mixture', result.finishedEach),
                      ]),
                      _section(
                        'Full batch · ${result.containerCount} containers',
                        [
                          _row('Primary wax', result.primaryWaxBatch),
                          _row('4625 wax', result.secondaryWaxBatch),
                          _row('Combined wax only', result.combinedWaxBatch),
                          _row('Total fragrance', result.fragranceBatch),
                          for (var i = 0; i < _fragranceCount; i++)
                            _row(
                              'Fragrance ${i + 1}',
                              result.fragrancePartsBatch[i],
                            ),
                          _row('Finished mixture', result.finishedBatch),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
