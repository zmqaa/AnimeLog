import 'package:flutter/material.dart';

/// One surface for related metrics. Let long numbers wrap at large text sizes.
class MetricStrip extends StatelessWidget {
  final List<(String, String, String, IconData)> values;
  const MetricStrip(this.values, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
        child: LayoutBuilder(
          builder: (context, size) {
            final minimum = MediaQuery.textScalerOf(context).scale(152);
            final columns = (size.maxWidth / minimum).floor().clamp(
              1,
              values.length,
            );
            return Wrap(
              runSpacing: 20,
              children: [
                for (final item in values)
                  SizedBox(
                    width: size.maxWidth / columns,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                item.$4,
                                size: 17,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  item.$1,
                                  style: theme.textTheme.labelMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            item.$2,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              letterSpacing: -.5,
                            ),
                          ),
                          if (item.$3.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(item.$3, style: theme.textTheme.bodySmall),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
