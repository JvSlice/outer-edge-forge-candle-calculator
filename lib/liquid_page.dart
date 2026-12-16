import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/link.dart';

import 'app_colors.dart';
import 'liquid_batch.dart';
import 'recipe_file_io.dart';
import 'recipe_pdf_actions.dart';

Future<Uint8List> liquidPdf(LiquidBatch batch) async {
  final font = pw.Font.ttf(
    await rootBundle.load('assets/fonts/DejaVuSans.ttf'),
  );
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      theme: pw.ThemeData.withFont(base: font),
      build: (_) => [
        for (final (index, line) in batch.report.indexed)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 8),
            child: pw.Text(
              line,
              style: pw.TextStyle(fontSize: index == 0 ? 20 : 11),
            ),
          ),
      ],
    ),
  );
  return doc.save();
}

class LiquidPage extends StatefulWidget {
  const LiquidPage({super.key, required this.product});
  final LiquidProduct product;
  @override
  State<LiquidPage> createState() => _LiquidPageState();
}

class _LiquidPageState extends State<LiquidPage> {
  LiquidProduct get product => widget.product;
  String get storageKey =>
      'outer_edge_forge_candle_calculator.liquids.v1.${product.name}';
  final prefs = SharedPreferencesAsync();
  final inputs = <String, TextEditingController>{
    for (final key in [
      'name',
      'oil',
      'total',
      'fill',
      'count',
      'percent',
      'limit',
      'source',
      ...LiquidBatch.priceKeys,
      'notes',
    ])
      key: TextEditingController(),
  };
  Map<String, String> get values =>
      inputs.map((key, c) => MapEntry(key, c.text));
  List<Map<String, String>> saved = [];
  int? active;
  bool byFill = false, ready = false, busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final raw = await prefs.getString(storageKey);
      final data = raw == null ? [] : jsonDecode(raw) as List;
      final records = [
        for (final row in data) Map<String, String>.from(row as Map),
      ];
      if (!mounted) return;
      setState(() {
        saved = records;
        ready = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => error =
            'Local recipes unavailable. Saving disabled to protect existing data.',
      );
    }
  }

  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  void open(int? index) {
    final row = index == null ? <String, String>{} : saved[index];
    setState(() {
      active = index;
      byFill = row['mode'] == 'fill';
      for (final e in inputs.entries) {
        e.value.text = row[e.key] ?? '';
      }
    });
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> save({bool copy = false}) async {
    final row = {...values, 'mode': byFill ? 'fill' : 'total'};
    if (copy) row['name'] = '${row['name']} (copy)';
    final next = [...saved];
    final index = copy || active == null ? next.length : active!;
    if (index == next.length) {
      next.add(row);
    } else {
      next[index] = row;
    }
    setState(() => busy = true);
    try {
      await prefs.setString(storageKey, jsonEncode(next));
      if (!mounted) return;
      saved = next;
      open(index);
      message('Saved on this device · ${row['name']}');
    } catch (_) {
      if (mounted) message('Could not save locally. Export a backup.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> printBatch(LiquidBatch batch) async {
    try {
      final bytes = await liquidPdf(batch);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => RecipePdfActionsPage(
            bytes: bytes,
            fileName: '${product.slug}.pdf',
            recipeCount: 1,
            batchCount: batch.count,
          ),
        ),
      );
    } catch (_) {
      if (mounted) message('Could not prepare PDF. Try Export JSON.');
    }
  }

  Widget field(
    String key,
    String label, {
    bool numeric = true,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: TextField(
      key: Key(key),
      controller: inputs[key],
      maxLines: lines,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => setState(() {
        if (key == 'oil') {
          inputs['limit']!.clear();
          inputs['source']!.clear();
        }
      }),
    ),
  );

  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.copper,
        fontSize: 19,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    LiquidBatch? batch;
    String? validation;
    try {
      batch = LiquidBatch.parse(product, values, byFill);
    } on FormatException catch (e) {
      validation = e.message;
    }
    // Keep the formula and warnings visible while costs are incomplete.
    LiquidBatch? formula = batch;
    if (formula == null) {
      try {
        formula = LiquidBatch.parse(
          product,
          values..removeWhere((k, _) => LiquidBatch.priceKeys.contains(k)),
          byFill,
        );
      } on FormatException catch (e) {
        validation = e.message;
      }
    }
    final named =
        inputs['name']!.text.trim().isNotEmpty &&
        inputs['oil']!.text.trim().isNotEmpty;
    final canSave = ready && !busy && batch != null && named;
    return Scaffold(
      appBar: AppBar(title: Text(product.title)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null)
                    Text(
                      error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  if (saved.isNotEmpty)
                    Wrap(
                      spacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  final index = await showDialog<int>(
                                    context: context,
                                    builder: (ctx) => SimpleDialog(
                                      title: Text(
                                        'Saved ${product.title.toLowerCase()}',
                                      ),
                                      children: [
                                        for (final (i, row) in saved.indexed)
                                          SimpleDialogOption(
                                            onPressed: () =>
                                                Navigator.pop(ctx, i),
                                            child: Text(
                                              '${row['name']} · ${row['oil']}',
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                  if (index != null && mounted) open(index);
                                },
                          icon: const Icon(Icons.folder_open),
                          label: Text('Recipes (${saved.length})'),
                        ),
                        TextButton(
                          onPressed: busy ? null : () => open(null),
                          child: const Text('New recipe'),
                        ),
                      ],
                    ),
                  Link(
                    uri: Uri.parse(product.url),
                    target: LinkTarget.blank,
                    builder: (_, follow) => TextButton.icon(
                      onPressed: follow,
                      icon: const Icon(Icons.open_in_new),
                      label: Text('Black Tie Barn · ${product.base}'),
                    ),
                  ),
                  Text(
                    'Only for this exact base. Maximum ${quantity(product.maximum)}% fragrance. ${product.guidance}',
                  ),
                  field('name', 'Recipe name', numeric: false),
                  field('oil', 'Fragrance name', numeric: false),
                  heading('Finished batch'),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Batch mass')),
                      ButtonSegment(value: true, label: Text('Net fill')),
                    ],
                    selected: {byFill},
                    onSelectionChanged: (v) =>
                        setState(() => byFill = v.single),
                  ),
                  if (byFill)
                    field('fill', 'Net grams per bottle')
                  else
                    field('total', 'Finished batch (g)'),
                  field('count', 'Bottle count'),
                  field('percent', 'Fragrance (% of total mass)'),
                  heading('Fragrance limits'),
                  Text(
                    'Check this fragrance’s current IFRA certificate for ${product.intendedUse}. Use the lower of its limit and the base maximum. Enter the certificate limit and reference. Test compatibility before use.',
                  ),
                  field('limit', 'Intended-use limit (%)'),
                  field('source', 'Certificate reference', numeric: false),
                  if (formula != null) ...[
                    heading(formula.yieldText),
                    Text(
                      formula.ingredients,
                      style: const TextStyle(height: 1.6),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      formula.status,
                      style: TextStyle(
                        color: formula.over
                            ? AppColors.error
                            : AppColors.copper,
                      ),
                    ),
                  ] else
                    Text(
                      validation!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  heading('Costs · USD'),
                  const Text(
                    'Optional. Enter all five amounts or leave all blank. Use 0 for a free item.',
                  ),
                  field('baseCost', 'Base per gram'),
                  field('oilCost', 'Fragrance per gram'),
                  field('bottle', 'Bottle each'),
                  field('closure', '${product.closure} each'),
                  field('label', 'Label each'),
                  heading(batch?.costs ?? validation!),
                  field('notes', 'Notes', numeric: false, lines: 3),
                  const SizedBox(height: 16),
                  if (!named)
                    const Text('Enter recipe and fragrance names to save.'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        onPressed: canSave ? () => save() : null,
                        child: Text(
                          active == null ? 'Save recipe' : 'Save changes',
                        ),
                      ),
                      if (active != null)
                        OutlinedButton(
                          onPressed: canSave ? () => save(copy: true) : null,
                          child: const Text('Duplicate'),
                        ),
                      OutlinedButton(
                        onPressed: batch == null
                            ? null
                            : () => printBatch(batch!),
                        child: const Text('Print / PDF'),
                      ),
                      OutlinedButton(
                        onPressed: batch == null
                            ? null
                            : () => RecipeFileIo.downloadJson(
                                const JsonEncoder.withIndent('  ').convert({
                                  'product': product.title,
                                  'base': product.base,
                                  'byFill': byFill,
                                  'inputs': values,
                                  'report': batch!.report,
                                }),
                                fileName: '${product.slug}.json',
                              ),
                        child: const Text('Export JSON'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
