import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Shared visual primitives for all village-facility detail screens.
/// Keeping these states in one place makes the educational, specialized and
/// youth-center screens behave consistently without changing their data APIs.
class FacilityHeroHeader extends StatelessWidget {
  const FacilityHeroHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.color,
    this.stats = const [],
    this.coverImageUrl = '',
    this.iconImageUrl = '',
    this.onCoverTap,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final Color color;
  final List<FacilityHeroStat> stats;
  final String coverImageUrl;
  final String iconImageUrl;
  final VoidCallback? onCoverTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final hasCover = coverImageUrl.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        constraints: const BoxConstraints.tightFor(height: 190),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: .22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasCover)
              GestureDetector(
                onTap: onCoverTap,
                child: CachedNetworkImage(
                  imageUrl: coverImageUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => _gradientBackground(color),
                  placeholder: (_, __) => _gradientBackground(color),
                ),
              )
            else
              _gradientBackground(color),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: hasCover ? .1 : .02),
                    Colors.black.withValues(alpha: .7),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: iconImageUrl.trim().isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: CachedNetworkImage(
                                  imageUrl: iconImageUrl,
                                  width: 42,
                                  height: 42,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) =>
                                      Icon(icon, color: Colors.white, size: 26),
                                ),
                              )
                            : Icon(icon, color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900)),
                            const SizedBox(height: 3),
                            Text(subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      if (trailing != null) trailing!,
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 12, height: 1.4)),
                  if (stats.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: stats
                          .map((stat) => _HeroStatChip(stat: stat))
                          .toList(growable: false),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradientBackground(Color baseColor) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            baseColor,
            Color.lerp(baseColor, Colors.black, .32) ?? baseColor
          ],
        ),
      ),
      child: Center(
        child: iconImageUrl.trim().isNotEmpty
            ? CachedNetworkImage(
                imageUrl: iconImageUrl,
                width: 90,
                height: 90,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => Icon(icon,
                    size: 72, color: Colors.white.withValues(alpha: .12)),
              )
            : Icon(icon, size: 72, color: Colors.white.withValues(alpha: .12)),
      ),
    );
  }
}

class FacilityHeroStat {
  const FacilityHeroStat(this.icon, this.label);

  final IconData icon;
  final String label;
}

class _HeroStatChip extends StatelessWidget {
  const _HeroStatChip({required this.stat});

  final FacilityHeroStat stat;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(stat.icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(stat.label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class FacilityErrorState extends StatelessWidget {
  const FacilityErrorState({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: color.error),
            const SizedBox(height: 10),
            const Text('تعذر تحميل بيانات المنشأة',
                style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('تحقق من الاتصال ثم أعد المحاولة.',
                style: TextStyle(color: color.onSurfaceVariant, fontSize: 12)),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

class FacilityEmptyState extends StatelessWidget {
  const FacilityEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 34, 20, 40),
      child: Column(
        children: [
          Icon(Icons.inbox_rounded,
              size: 48, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Unified presentation shell for all facility forms and admin sheets.
/// The content remains responsible for its own actions and validation; this
/// widget only standardises hierarchy, spacing, dismissal and accessibility.
class FacilityModalShell extends StatelessWidget {
  const FacilityModalShell({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.color,
    this.icon = Icons.tune_rounded,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final Color? color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.primary;
    return Material(
      color: scheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
                child: Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              )),
                          if (subtitle != null) ...[
                            const SizedBox(height: 3),
                            Text(subtitle!,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12,
                                  height: 1.35,
                                )),
                          ],
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('إغلاق'),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .62,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
