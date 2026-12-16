import 'package:flutter/material.dart';
import 'package:url_launcher/link.dart';

import 'app_colors.dart';

class PremierGuide extends StatelessWidget {
  const PremierGuide({super.key});

  static const title = 'Premier 700 Wick Guide';

  // Group the supplier's 700C test results by melt pool diameter.
  // These are observed extremes within each group, not jar sizes.
  static const _groups = [
    ('1.33–1.58', '700, 705, 710, 715, 720'),
    ('1.64–1.85', '725, 730, 735, 740'),
    ('2.06–2.22', '745, 750, 755, 760'),
    ('2.26–2.38', '765, 767, 770, 775, 777'),
    ('2.45–2.60', '780, 785, 790, 793, 795, 798, 799'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Premier 700')),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                const Text(
                  'These ranges are starting points only. Burn-test each wick '
                  'with your actual wax, fragrance and vessel.',
                  style: TextStyle(color: AppColors.copper, fontSize: 17),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Black Tie Barn reports the width of the melted wax in '
                  'unscented, uncolored MP140 paraffin. Use the ranges to '
                  'compare wick sizes. They do not indicate jar diameter.',
                ),
                const SizedBox(height: 16),
                for (final (pool, sizes) in _groups)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    color: AppColors.surface,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Melt pool · $pool in',
                            style: const TextStyle(color: AppColors.muted),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sizes $sizes',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                Link(
                  uri: Uri.parse(
                    'https://blacktiebarn.com/pages/wick-guide-resource',
                  ),
                  target: LinkTarget.blank,
                  builder: (context, followLink) => TextButton.icon(
                    onPressed: followLink,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text(
                      'Source · Black Tie Barn Premier 700 guide',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
