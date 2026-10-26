import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'candle_calculator.dart';
import 'cost_calculator.dart';
import 'fragrance_ratios.dart';
import 'fragrance_share_sliders.dart';
import 'recipe.dart';
import 'recipe_repository.dart';
import 'saved_costs.dart';
import 'recipe_file_io.dart';
import 'cost_pdf_document.dart';
import 'cost_pdf_actions.dart';

class CostPage extends StatefulWidget {
  const CostPage({
    super.key,
    required this.repository,
    required this.initialRecipe,
    required this.initialContainers,
    this.savedCostRepository,
  });

  final RecipeRepository repository;
  final CandleRecipe initialRecipe;
  final String initialContainers;
  final SavedCostRepository? savedCostRepository;

  @override
  State<CostPage> createState() => _CostPageState();
}

class _CostPageState extends State<CostPage> {
  final _fields = <String, TextEditingController>{};
  final _names = List.generate(3, (_) => TextEditingController());
  final _shares = List.generate(3, (_) => TextEditingController());
  final _bottleFields = List.generate(
    3,
    (_) => <String, TextEditingController>{},
  );
  final _units = List.filled(3, BottleUnit.weightOz);
  List<CandleRecipe> _recipes = [];
  CandleRecipe? _loaded;
  bool _costsDirty = false;
  bool _quantitiesDirty = false;
  bool _saving = false;
  String? _message;
  int _loadPercent = 8;
  int _fragranceCount = 1;
  bool _waxMeltMode = false;
  late final SavedCostRepository _savedRepository;
  List<SavedCostCalculation> _savedCalculations = [];
  SavedCostCalculation? _editingSaved;

  @override
  void initState() {
    super.initState();
    _savedRepository = widget.savedCostRepository ?? SavedCostRepository();
    for (final key in [
      'waxType',
      'waxGrams',
      'wickQuantity',
      'containers',
      'waxPrice',
      'waxPounds',
      'secondaryWaxPrice',
      'secondaryWaxPounds',
      'secondaryWaxPercent',
      'secondaryWaxType',
      'wickCost',
      'vesselCost',
      'additionalCost',
    ]) {
      _fields[key] = TextEditingController();
    }
    for (final bottle in _bottleFields) {
      for (final key in ['price', 'size', 'density', 'netGrams']) {
        bottle[key] = TextEditingController();
      }
    }
    _applyRecipe(widget.initialRecipe, linked: false);
    _fields['containers']!.text = widget.initialContainers;
    _refreshRecipes();
    _refreshSavedCalculations();
  }

  Future<void> _refreshSavedCalculations() async {
    try {
      final saved = await _savedRepository.load();
      if (mounted) setState(() => _savedCalculations = saved);
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = 'Could not load saved cost calculations: $error',
        );
      }
    }
  }

  CandleRecipe _snapshotRecipe() {
    final template = _loaded ?? widget.initialRecipe;
    return template.copyWith(
      id: _savedRepository.newId(),
      name: template.name.trim().isNotEmpty
          ? template.name
          : _text('waxType').trim(),
      waxType: _text('waxType').trim(),
      waxGrams: _text('waxGrams').trim(),
      loadPercent: _loadPercent,
      fragrances: [
        for (var i = 0; i < _fragranceCount; i++)
          FragrancePart(
            name: _names[i].text.trim(),
            percent: _shares[i].text.trim(),
          ),
      ],
      wickQuantity: _isWaxMelt ? '' : _text('wickQuantity').trim(),
      secondaryWaxPercent: _isWaxMelt
          ? _text('secondaryWaxPercent')
          : template.secondaryWaxPercent,
      secondaryWaxType: _isWaxMelt
          ? _text('secondaryWaxType')
          : template.secondaryWaxType,
      costs: CostAssumptions.fromJson(_costs.toJson()),
    );
  }

  bool get _isWaxMelt => _waxMeltMode;

  Future<void> _saveCalculation() async {
    var enteredName = _editingSaved?.name ?? _loaded?.displayName ?? '';
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          _editingSaved == null
              ? 'Save cost calculation'
              : 'Edit saved calculation',
        ),
        content: TextFormField(
          initialValue: enteredName,
          onChanged: (value) => enteredName = value,
          autofocus: true,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Calculation name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, enteredName.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      final recipe = _snapshotRecipe();
      final now = DateTime.now().toUtc();
      final previous = _editingSaved;
      final record = SavedCostCalculation(
        id: previous?.id ?? _savedRepository.newId(),
        name: name,
        recipeSnapshot: recipe,
        containerCount: int.parse(_text('containers')),
        createdAt: previous?.createdAt ?? now,
        updatedAt: now,
        linkedRecipeId: _loaded?.id ?? previous?.linkedRecipeId,
        linkedRecipeName: _loaded?.displayName ?? previous?.linkedRecipeName,
      );
      await _savedRepository.save(record);
      if (mounted) {
        setState(() {
          _editingSaved = record;
          _message = 'Saved “$name” as an independent snapshot.';
        });
      }
      await _refreshSavedCalculations();
    } catch (error) {
      if (mounted) {
        setState(() => _message = 'Could not save calculation: $error');
      }
    }
  }

  void _restoreCalculation(
    SavedCostCalculation record, {
    bool editing = false,
  }) {
    setState(() {
      _applyRecipe(record.recipeSnapshot, linked: false);
      _fields['containers']!.text = '${record.containerCount}';
      _editingSaved = editing ? record : null;
      _message = 'Restored snapshot “${record.name}”.';
    });
  }

  Future<void> _deleteCalculation(SavedCostCalculation record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete saved calculation?'),
        content: Text('“${record.name}” will be removed from this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _savedRepository.delete(record.id);
    if (_editingSaved?.id == record.id) setState(() => _editingSaved = null);
    await _refreshSavedCalculations();
  }

  Future<void> _duplicateCalculation(SavedCostCalculation record) async {
    final copy = SavedCostCalculation(
      id: _savedRepository.newId(),
      name: '${record.name} (copy)',
      recipeSnapshot: record.recipeSnapshot,
      containerCount: record.containerCount,
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
      linkedRecipeId: record.linkedRecipeId,
      linkedRecipeName: record.linkedRecipeName,
    );
    await _savedRepository.save(copy);
    await _refreshSavedCalculations();
  }

  Future<void> _refreshFromLinkedRecipe(SavedCostCalculation record) async {
    if (record.linkedRecipeId == null) return;
    final recipes = await widget.repository.load();
    final matches = recipes.where((item) => item.id == record.linkedRecipeId);
    if (matches.isEmpty) {
      setState(() => _message = 'The linked recipe no longer exists.');
      return;
    }
    final latest = matches.single;
    final refreshed = latest.copyWith(
      costs: latest.costs ?? record.recipeSnapshot.costs,
    );
    final updated = SavedCostCalculation(
      id: record.id,
      name: record.name,
      recipeSnapshot: refreshed,
      containerCount: record.containerCount,
      createdAt: record.createdAt,
      updatedAt: DateTime.now().toUtc(),
      linkedRecipeId: latest.id,
      linkedRecipeName: latest.displayName,
    );
    await _savedRepository.save(updated);
    _restoreCalculation(updated, editing: true);
    await _refreshSavedCalculations();
  }

  Future<void> _exportSavedJson() async => RecipeFileIo.downloadJson(
    await _savedRepository.exportJson(),
    fileName: 'oef-cost-calculations.json',
  );
  Future<void> _exportCsv() async => RecipeFileIo.downloadText(
    costCalculationsCsv(_savedCalculations),
    'oef-cost-calculations.csv',
    'text/csv;charset=utf-8',
  );
  Future<void> _importSavedJson() async {
    try {
      final text = await RecipeFileIo.pickJson();
      if (text == null) return;
      final count = await _savedRepository.importJson(text);
      await _refreshSavedCalculations();
      if (mounted) {
        setState(
          () => _message =
              'Imported $count calculation snapshot${count == 1 ? '' : 's'} as copies.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _message = 'Could not import calculations: $error');
      }
    }
  }

  Future<void> _printCost(SavedCostCalculation record) async {
    try {
      final bytes = await CostPdfDocument.build(record);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CostPdfActionsPage(
            bytes: bytes,
            fileName:
                'oef-cost-${record.name.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '-').toLowerCase()}.pdf',
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _message = 'Could not create PDF: $error');
    }
  }

  Future<void> _refreshRecipes() async {
    try {
      final recipes = await widget.repository.load();
      if (mounted) setState(() => _recipes = recipes);
    } catch (error) {
      if (mounted) setState(() => _message = 'Could not load recipes: $error');
    }
  }

  void _applyRecipe(CandleRecipe recipe, {required bool linked}) {
    _loaded = linked ? recipe : null;
    _waxMeltMode = recipe.productType == 'waxMelt';
    _fields['waxType']!.text = recipe.waxType;
    _fields['waxGrams']!.text = recipe.waxGrams;
    _fields['wickQuantity']!.text = recipe.wickQuantity;
    _loadPercent = recipe.loadPercent;
    _fragranceCount = recipe.fragrances.length;
    for (var i = 0; i < 3; i++) {
      _names[i].text = i < _fragranceCount ? recipe.fragrances[i].name : '';
      _shares[i].text = i < _fragranceCount ? recipe.fragrances[i].percent : '';
    }
    final costs =
        recipe.costs ??
        CostAssumptions(
          fragrances: List.filled(_fragranceCount, const FragranceBottle()),
        );
    _fields['waxPrice']!.text = costs.waxPrice;
    _fields['waxPounds']!.text = costs.waxPounds;
    _fields['secondaryWaxPrice']!.text = costs.secondaryWaxPrice;
    _fields['secondaryWaxPounds']!.text = costs.secondaryWaxPounds;
    _fields['secondaryWaxPercent']!.text = recipe.secondaryWaxPercent;
    _fields['secondaryWaxType']!.text = recipe.secondaryWaxType;
    _fields['wickCost']!.text = recipe.productType == 'waxMelt'
        ? '0'
        : costs.wickUnitCost;
    _fields['vesselCost']!.text = costs.vesselCost;
    _fields['additionalCost']!.text = costs.additionalCost;
    for (var i = 0; i < 3; i++) {
      final bottle = i < costs.fragrances.length
          ? costs.fragrances[i]
          : const FragranceBottle();
      _bottleFields[i]['price']!.text = bottle.price;
      _bottleFields[i]['size']!.text = bottle.size;
      _bottleFields[i]['density']!.text = bottle.density;
      _bottleFields[i]['netGrams']!.text = bottle.netGrams;
      _units[i] = bottle.unit;
    }
    _costsDirty = false;
    _quantitiesDirty = false;
    _message = null;
  }

  void _selectRecipe(String? id) {
    if (id == null || id.isEmpty) {
      setState(() {
        _loaded = null;
        _costsDirty = false;
        _quantitiesDirty = false;
      });
      return;
    }
    for (final recipe in _recipes) {
      if (recipe.id == id) {
        setState(() => _applyRecipe(recipe, linked: true));
        return;
      }
    }
  }

  String _text(String key) => _fields[key]!.text;

  CostAssumptions get _costs => CostAssumptions(
    waxPrice: _text('waxPrice'),
    waxPounds: _text('waxPounds'),
    secondaryWaxPrice: _text('secondaryWaxPrice'),
    secondaryWaxPounds: _text('secondaryWaxPounds'),
    fragrances: [
      for (var i = 0; i < _fragranceCount; i++)
        FragranceBottle(
          price: _bottleFields[i]['price']!.text,
          size: _bottleFields[i]['size']!.text,
          unit: _units[i],
          density: _bottleFields[i]['density']!.text,
          netGrams: _bottleFields[i]['netGrams']!.text,
        ),
    ],
    wickUnitCost: _isWaxMelt ? '0' : _text('wickCost'),
    vesselCost: _text('vesselCost'),
    additionalCost: _text('additionalCost'),
  );

  bool get _canSaveCosts {
    final recipe = _loaded;
    if (recipe == null ||
        recipe.fragrances.length != _fragranceCount ||
        recipe.waxType != _text('waxType')) {
      return false;
    }
    for (var i = 0; i < _fragranceCount; i++) {
      if (recipe.fragrances[i].name != _names[i].text) return false;
    }
    return true;
  }

  Future<void> _saveCosts() async {
    final loaded = _loaded;
    if (!_canSaveCosts || loaded == null || _saving) return;
    setState(() => _saving = true);
    try {
      final costs = CostAssumptions.fromJson(_costs.toJson());
      final recipes = await widget.repository.load();
      final current = recipes.where((item) => item.id == loaded.id);
      if (current.isEmpty) throw const FormatException('Recipe was deleted.');
      final latest = current.single;
      if (latest.waxType != loaded.waxType ||
          latest.fragrances.length != loaded.fragrances.length ||
          List.generate(latest.fragrances.length, (i) => i).any(
            (i) => latest.fragrances[i].name != loaded.fragrances[i].name,
          )) {
        throw const FormatException(
          'Recipe changed. Reload it before saving costs.',
        );
      }
      final updated = latest.copyWith(costs: costs);
      await widget.repository.save(updated);
      if (!mounted) return;
      setState(() {
        _loaded = updated;
        _costsDirty = false;
        _message = 'Cost assumptions saved with ${updated.displayName}.';
      });
    } catch (error) {
      if (mounted) setState(() => _message = 'Could not save costs: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _setCount(int count) => setState(() {
    _fragranceCount = count;
    final equal = FragranceRatios.equal(count);
    for (var i = 0; i < count; i++) {
      _shares[i].text = equal[i];
    }
    _quantitiesDirty = _loaded != null;
    _costsDirty = _loaded != null;
  });

  void _setShares(List<String> values) => setState(() {
    for (var i = 0; i < values.length; i++) {
      _shares[i].text = values[i];
    }
    _quantitiesDirty = _loaded != null;
  });

  Widget _input(String key, String label, {bool cost = false, String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          key: Key('cost-$key'),
          controller: _fields[key],
          keyboardType: key == 'waxType'
              ? TextInputType.text
              : const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {
            if (cost) {
              _costsDirty = _loaded != null;
            } else {
              _quantitiesDirty = _loaded != null;
            }
          }),
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
      );

  Widget _bottleInput(int i, String key, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key('cost-fragrance-$i-$key'),
      controller: _bottleFields[i][key],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() => _costsDirty = _loaded != null),
      decoration: InputDecoration(labelText: label),
    ),
  );

  Widget _section(String title, List<Widget> children) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 18),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: AppColors.copper,
          ),
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    ),
  );

  Widget _resultRow(String label, double? value, {String suffix = ''}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(
              value == null
                  ? '—'
                  : suffix == ' \$'
                  ? '\$${CostCalculator.currencyUp(value)}'
                  : '${value.toStringAsFixed(2)}$suffix',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    for (final controller in [
      ..._fields.values,
      ..._names,
      ..._shares,
      for (final fields in _bottleFields) ...fields.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wax = CandleCalculator.parseWaxGrams(_text('waxGrams'));
    final count = CandleCalculator.parseContainerCount(_text('containers'));
    final wicks = _isWaxMelt
        ? 1
        : CandleCalculator.parseContainerCount(_text('wickQuantity'));
    final secondaryPercent = _isWaxMelt
        ? double.tryParse(_text('secondaryWaxPercent').trim())
        : 0.0;
    final shares = CandleCalculator.parseBlendPercentages([
      for (var i = 0; i < _fragranceCount; i++) _shares[i].text,
    ]);
    CostResult? result;
    String? error;
    if (wax != null &&
        count != null &&
        wicks != null &&
        shares != null &&
        secondaryPercent != null &&
        secondaryPercent >= 0 &&
        secondaryPercent <= 100) {
      try {
        result = CostCalculator.calculate(
          waxGrams: _isWaxMelt ? wax * (100 - secondaryPercent) / 100 : wax,
          secondaryWaxGrams: _isWaxMelt ? wax * secondaryPercent / 100 : 0,
          fragranceWaxGrams: wax,
          loadPercent: _loadPercent,
          shares: shares,
          wickQuantity: wicks,
          containerCount: count,
          costs: _costs,
        );
      } on ArgumentError {
        error = 'Amounts are too large to calculate.';
      }
    } else {
      error = _isWaxMelt
          ? 'Enter positive combined wax grams, valid wax percentages, a positive whole-number batch, and fragrance shares totaling 100%.'
          : 'Enter positive wax grams, a positive whole-number batch and wick quantity, and blend shares totaling 100%.';
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Material cost calculator')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Material cost only',
                    style: TextStyle(
                      color: AppColors.copper,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Excludes labor, taxes, selling fees, and profit. Displayed costs round up to the next cent; totals use unrounded values.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 20),
                  _section('Recipe source', [
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'cost-recipe-${_loaded?.id ?? 'standalone'}',
                      ),
                      initialValue: _loaded?.id ?? '',
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Saved recipe or standalone',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Standalone calculation'),
                        ),
                        for (final recipe in _recipes)
                          DropdownMenuItem(
                            value: recipe.id,
                            child: Text(recipe.displayName),
                          ),
                      ],
                      onChanged: _selectRecipe,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _loaded == null
                          ? 'Standalone calculation'
                          : 'Loaded: ${_loaded!.displayName}',
                      key: const Key('cost-loaded-recipe'),
                    ),
                    if (_loaded != null && (_costsDirty || _quantitiesDirty))
                      Text(
                        [
                          if (_costsDirty) 'Unsaved cost changes',
                          if (_quantitiesDirty) 'One-off quantity changes',
                        ].join(' · '),
                        key: const Key('cost-unsaved'),
                        style: const TextStyle(color: AppColors.copper),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Save costs explicitly below. Quantity changes here do not change the saved recipe.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                    if (_loaded != null) ...[
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('save-recipe-costs'),
                        onPressed: _canSaveCosts && !_saving
                            ? _saveCosts
                            : null,
                        child: const Text('Save costs to recipe'),
                      ),
                      if (!_canSaveCosts)
                        const Text(
                          'Restore the saved wax type and fragrance names/count before saving costs to this recipe.',
                          style: TextStyle(color: AppColors.error),
                        ),
                    ],
                    if (_message != null)
                      Text(
                        _message!,
                        style: const TextStyle(color: AppColors.copper),
                      ),
                  ]),
                  _section('Candle and batch', [
                    _input(
                      'waxType',
                      _isWaxMelt
                          ? 'Primary wax name / type'
                          : 'Wax type / name',
                    ),
                    _input(
                      'waxGrams',
                      _isWaxMelt
                          ? 'Combined wax-only weight per container (g)'
                          : 'Wax grams per container',
                    ),
                    if (_isWaxMelt) ...[
                      _input('secondaryWaxType', 'Secondary wax name / type'),
                      _input(
                        'secondaryWaxPercent',
                        'Secondary wax percentage of total wax (%)',
                      ),
                    ],
                    DropdownButtonFormField<int>(
                      key: ValueKey('cost-load-$_loadPercent'),
                      initialValue: _loadPercent,
                      decoration: const InputDecoration(
                        labelText: 'Fragrance load',
                      ),
                      items:
                          (_isWaxMelt
                                  ? List<int>.generate(50, (index) => index + 1)
                                  : [6, 7, 8, 9, 10])
                              .map(
                                (item) => DropdownMenuItem(
                                  value: item,
                                  child: Text('$item%'),
                                ),
                              )
                              .toList(),
                      onChanged: (value) => setState(() {
                        _loadPercent = value ?? 8;
                        _quantitiesDirty = _loaded != null;
                      }),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<int>(
                      key: ValueKey('cost-count-$_fragranceCount'),
                      initialValue: _fragranceCount,
                      decoration: const InputDecoration(
                        labelText: 'Number of fragrances',
                      ),
                      items: [1, 2, 3]
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text('$item'),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) _setCount(value);
                      },
                    ),
                    const SizedBox(height: 14),
                    for (var i = 0; i < _fragranceCount; i++) ...[
                      TextField(
                        key: Key('cost-name-$i'),
                        controller: _names[i],
                        onChanged: (_) =>
                            setState(() => _quantitiesDirty = _loaded != null),
                        decoration: InputDecoration(
                          labelText: 'Fragrance ${i + 1} name',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FragranceShareSliders(
                      entries: [
                        for (var i = 0; i < _fragranceCount; i++)
                          _shares[i].text,
                      ],
                      keyPrefix: 'cost-share',
                      onChanged: _setShares,
                    ),
                    const SizedBox(height: 12),
                    if (!_isWaxMelt)
                      _input('wickQuantity', 'Wicks per container'),
                    _input('containers', 'Containers in batch'),
                  ]),
                  _section('Purchase prices', [
                    _input(
                      'waxPrice',
                      _isWaxMelt
                          ? 'Primary wax purchase price (\$)'
                          : 'Wax purchase price (\$)',
                      cost: true,
                    ),
                    _input(
                      'waxPounds',
                      _isWaxMelt
                          ? 'Primary wax package weight (lb)'
                          : 'Wax package weight (lb)',
                      cost: true,
                    ),
                    if (_isWaxMelt) ...[
                      _input(
                        'secondaryWaxPrice',
                        'Secondary wax purchase price (\$)',
                        cost: true,
                      ),
                      _input(
                        'secondaryWaxPounds',
                        'Secondary wax package weight (lb)',
                        cost: true,
                      ),
                    ],
                    for (var i = 0; i < _fragranceCount; i++) ...[
                      const Divider(color: AppColors.border),
                      Text(
                        _names[i].text.trim().isEmpty
                            ? 'Fragrance ${i + 1}'
                            : _names[i].text.trim(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      _bottleInput(i, 'price', 'Bottle price (\$)'),
                      _bottleInput(i, 'size', 'Bottle size'),
                      DropdownButtonFormField<BottleUnit>(
                        key: ValueKey('cost-unit-$i-${_units[i].name}'),
                        initialValue: _units[i],
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Bottle unit',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: BottleUnit.weightOz,
                            child: Text('oz by weight'),
                          ),
                          DropdownMenuItem(
                            value: BottleUnit.fluidOz,
                            child: Text('fl oz (US volume)'),
                          ),
                        ],
                        onChanged: (unit) => setState(() {
                          _units[i] = unit ?? BottleUnit.weightOz;
                          _costsDirty = _loaded != null;
                        }),
                      ),
                      if (_units[i] == BottleUnit.fluidOz) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Enter fragrance density or the bottle’s net weight. Fluid ounces are volume, not weight.',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: 12),
                        _bottleInput(i, 'density', 'Density (g/mL)'),
                        _bottleInput(
                          i,
                          'netGrams',
                          'Bottle net fragrance weight (g)',
                        ),
                      ],
                    ],
                    if (!_isWaxMelt)
                      _input('wickCost', 'Cost per wick (\$)', cost: true),
                    _input(
                      'vesselCost',
                      _isWaxMelt
                          ? 'Clamshell / container cost (\$ each)'
                          : 'Vessel cost per container (\$)',
                      cost: true,
                    ),
                    _input(
                      'additionalCost',
                      _isWaxMelt
                          ? 'Label / optional packaging cost (\$ each)'
                          : 'Additional cost per container (\$)',
                      cost: true,
                    ),
                    const Text(
                      'Enter 0 for materials already on hand or no additional costs.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ]),
                  _section('Material costs per container', [
                    if (error != null)
                      Text(
                        error,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    if (result != null && result.missing.isNotEmpty)
                      Text(
                        'Missing or invalid: ${result.missing.join(', ')}.',
                        key: const Key('cost-missing'),
                        style: const TextStyle(color: AppColors.error),
                      ),
                    _resultRow(
                      _isWaxMelt ? 'Primary wax' : 'Wax',
                      result?.waxCost,
                      suffix: ' \$',
                    ),
                    if (_isWaxMelt)
                      _resultRow(
                        '${_text('secondaryWaxType')} (${_text('secondaryWaxPercent')}%)',
                        result?.secondaryWaxCost,
                        suffix: ' \$',
                      ),
                    for (var i = 0; i < _fragranceCount; i++)
                      _resultRow(
                        '${_names[i].text.trim().isEmpty ? 'Fragrance ${i + 1}' : _names[i].text.trim()} (${result?.fragranceGramsEach[i].toStringAsFixed(2) ?? '—'} g)',
                        result?.fragranceCosts[i],
                        suffix: ' \$',
                      ),
                    _resultRow(
                      'All fragrances',
                      result?.fragranceCost,
                      suffix: ' \$',
                    ),
                    if (!_isWaxMelt)
                      _resultRow('Wicks', result?.wickCost, suffix: ' \$'),
                    _resultRow('Vessel', result?.vesselCost, suffix: ' \$'),
                    _resultRow(
                      'Additional',
                      result?.additionalCost,
                      suffix: ' \$',
                    ),
                    const Divider(color: AppColors.border),
                    _resultRow(
                      'Material cost per container',
                      result?.materialCostPerContainer,
                      suffix: ' \$',
                    ),
                  ]),
                  _section('Full batch', [
                    _resultRow(
                      'Wax needed',
                      result?.waxGramsBatch,
                      suffix: ' g',
                    ),
                    _resultRow(
                      'Fragrance needed',
                      result?.fragranceGramsBatch,
                      suffix: ' g',
                    ),
                    for (var i = 0; i < _fragranceCount; i++)
                      _resultRow(
                        '${_names[i].text.trim().isEmpty ? 'Fragrance ${i + 1}' : _names[i].text.trim()} needed',
                        result == null
                            ? null
                            : result.fragranceGramsEach[i] *
                                  result.containerCount,
                        suffix: ' g',
                      ),
                    const Divider(color: AppColors.border),
                    _resultRow(
                      _isWaxMelt ? 'Batch primary wax cost' : 'Batch wax cost',
                      result == null || result.waxCost == null
                          ? null
                          : result.waxCost! * result.containerCount,
                      suffix: ' \$',
                    ),
                    if (_isWaxMelt)
                      _resultRow(
                        'Batch secondary wax cost',
                        result == null || result.secondaryWaxCost == null
                            ? null
                            : result.secondaryWaxCost! * result.containerCount,
                        suffix: ' \$',
                      ),
                    for (var i = 0; i < _fragranceCount; i++)
                      _resultRow(
                        'Fragrance ${i + 1} batch cost',
                        result == null || result.fragranceCosts[i] == null
                            ? null
                            : result.fragranceCosts[i]! * result.containerCount,
                        suffix: ' \$',
                      ),
                    _resultRow(
                      'Batch fragrance cost',
                      result == null || result.fragranceCost == null
                          ? null
                          : result.fragranceCost! * result.containerCount,
                      suffix: ' \$',
                    ),
                    if (!_isWaxMelt)
                      _resultRow(
                        'Batch wick cost',
                        result == null || result.wickCost == null
                            ? null
                            : result.wickCost! * result.containerCount,
                        suffix: ' \$',
                      ),
                    _resultRow(
                      'Batch vessel cost',
                      result == null || result.vesselCost == null
                          ? null
                          : result.vesselCost! * result.containerCount,
                      suffix: ' \$',
                    ),
                    _resultRow(
                      'Batch additional cost',
                      result == null || result.additionalCost == null
                          ? null
                          : result.additionalCost! * result.containerCount,
                      suffix: ' \$',
                    ),
                    const Divider(color: AppColors.border),
                    _resultRow(
                      'Batch material cost',
                      result?.materialCostBatch,
                      suffix: ' \$',
                    ),
                  ]),
                  _section('Saved cost calculations', [
                    const Text(
                      'Each saved calculation keeps its own candle quantities and purchase-price snapshot. Later recipe changes do not alter it.',
                      style: TextStyle(color: AppColors.muted, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        key: const Key('save-cost-calculation'),
                        onPressed: result == null ? null : _saveCalculation,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(
                          _editingSaved == null
                              ? 'Save this calculation'
                              : 'Save changes to snapshot',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _exportCsv,
                          icon: const Icon(Icons.table_chart_outlined),
                          label: const Text('Export CSV'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _exportSavedJson,
                          icon: const Icon(Icons.download_outlined),
                          label: const Text('Export JSON backup'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _importSavedJson,
                          icon: const Icon(Icons.upload_file_outlined),
                          label: const Text('Import JSON'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_savedCalculations.isEmpty)
                      const Text(
                        'No saved cost calculations yet.',
                        style: TextStyle(color: AppColors.muted),
                      )
                    else
                      for (final saved in _savedCalculations)
                        Card(
                          color: AppColors.background,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  saved.name,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.copper,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${saved.linkedRecipeName == null ? 'Standalone snapshot' : 'Recipe snapshot: ${saved.linkedRecipeName}'} · ${saved.containerCount} containers · updated ${saved.updatedAt.toLocal().toString().split('.').first}',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                  ),
                                ),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 2,
                                  children: [
                                    TextButton(
                                      onPressed: () =>
                                          _restoreCalculation(saved),
                                      child: const Text('Load snapshot'),
                                    ),
                                    TextButton(
                                      onPressed: () => _restoreCalculation(
                                        saved,
                                        editing: true,
                                      ),
                                      child: const Text('Edit'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          _duplicateCalculation(saved),
                                      child: const Text('Duplicate'),
                                    ),
                                    TextButton(
                                      onPressed: () => _printCost(saved),
                                      child: const Text('PDF / Print'),
                                    ),
                                    if (saved.linkedRecipeId != null)
                                      TextButton(
                                        onPressed: () =>
                                            _refreshFromLinkedRecipe(saved),
                                        child: const Text(
                                          'Refresh from recipe',
                                        ),
                                      ),
                                    TextButton(
                                      onPressed: () =>
                                          _deleteCalculation(saved),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    const Text(
                      'CSV and PDF totals show material costs only; labor, taxes, selling fees, and profit are excluded. Displayed currency rounds upward to the next cent.',
                      style: TextStyle(color: AppColors.muted, height: 1.4),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
