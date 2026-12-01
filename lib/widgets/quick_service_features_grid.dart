import 'package:flutter/material.dart';

class QuickServiceFeatureItem {
  const QuickServiceFeatureItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
}

/// شبكة منسقة لمميزات الخدمة السريعة:
/// تعرض 2 كارت متساويين في الارتفاع في كل صف (أو كارت واحد في الشاشات الضيقة)
/// بدون قص أي نص أو إخفائه بـ (...).
class QuickServiceFeaturesGrid extends StatelessWidget {
  const QuickServiceFeaturesGrid({
    super.key,
    required this.items,
  });

  final List<QuickServiceFeatureItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useTwoCols = constraints.maxWidth >= 260;
        if (!useTwoCols) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < items.length; i++) ...[
                _FeatureBox(item: items[i], isDark: isDark),
                if (i < items.length - 1) const SizedBox(height: 8),
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (int i = 0; i < items.length; i += 2) {
          final first = items[i];
          final second = (i + 1 < items.length) ? items[i + 1] : null;
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _FeatureBox(item: first, isDark: isDark)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: second != null
                        ? _FeatureBox(item: second, isDark: isDark)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          );
          if (i + 2 < items.length) {
            rows.add(const SizedBox(height: 8));
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class _FeatureBox extends StatelessWidget {
  const _FeatureBox({required this.item, required this.isDark});

  final QuickServiceFeatureItem item;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: item.color.withValues(alpha: isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.color.withValues(alpha: 0.32),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: isDark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(item.icon, size: 17, color: item.color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.35,
                    fontWeight: FontWeight.w800,
                    color: item.color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.subtitle,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
