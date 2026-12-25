import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/helpers.dart';
import '../../models/data_models.dart';
import '../../services/village_info_service.dart';
import '../../widgets/full_fit_image.dart';
import '../../widgets/full_screen_image_viewer.dart';
import 'village_content_admin.dart';

Color get kVillageAboutColor => AppColors.primary;

// ═════════════════════════════════════════════════════════════════════
// ودجات مشتركة بين التبويبات (مستخرجة من about.dart الأصلي)
// ═════════════════════════════════════════════════════════════════════

class HeroActionChip extends StatelessWidget {
  const HeroActionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.label,
    required this.count,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w900, color: color),
              ),
              Text(label,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final String title;
  final IconData icon;
  final Color color;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w900, color: color),
                ),
              ),
            ],
          ),
          const Divider(height: 14),
          child,
        ],
      ),
    );
  }
}

class InfoBullet extends StatelessWidget {
  const InfoBullet({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          const SizedBox(width: 6),
          Text('$label: ',
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

class RowHeader extends StatelessWidget {
  const RowHeader({
    super.key,
    required this.title,
    required this.actionLabel,
    required this.color,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final Color color;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title,
              style:
                  const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900)),
        ),
        TextButton(
          onPressed: onAction,
          child: Text(actionLabel,
              style: TextStyle(color: color, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class HorizontalFeatureCard extends StatelessWidget {
  const HorizontalFeatureCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.color,
    required this.icon,
    required this.onTap,
    this.adminActions,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? adminActions;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        width: 175,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 100,
              width: double.infinity,
              child: imageUrl.isNotEmpty
                  ? CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.cover)
                  : ColoredBox(
                      color: color.withValues(alpha: 0.1),
                      child: Icon(icon, size: 36, color: color),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 12.5),
                        ),
                      ),
                      if (adminActions != null) adminActions!,
                    ],
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: color),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MediaTimelineCard extends StatelessWidget {
  const MediaTimelineCard({
    super.key,
    required this.title,
    required this.badge,
    required this.body,
    required this.imageUrl,
    required this.color,
    this.onImageTap,
    this.adminActions,
  });

  final String title;
  final String badge;
  final String body;
  final String imageUrl;
  final Color color;
  final VoidCallback? onImageTap;
  final Widget? adminActions;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (imageUrl.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) => FullFitImage(
                imageUrl: imageUrl,
                width: constraints.maxWidth,
                radius: 0,
                onTap: onImageTap,
                fallback: const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (badge.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(badge,
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: color)),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                    ),
                    if (adminActions != null) adminActions!,
                  ],
                ),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(body,
                      style: const TextStyle(fontSize: 12.5, height: 1.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ComparePhotoBox extends StatelessWidget {
  const ComparePhotoBox({
    super.key,
    required this.label,
    required this.url,
    this.onTap,
  });

  final String label;
  final String url;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: url.isNotEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => FullFitImage(
                      imageUrl: url,
                      width: constraints.maxWidth,
                      onTap: onTap,
                      fallback: const SizedBox.shrink(),
                    ),
                  )
                : Container(
                    height: 110,
                    color: Colors.grey.withValues(alpha: 0.12),
                    child: const Icon(Icons.photo_outlined, color: Colors.grey),
                  ),
          ),
          const SizedBox(height: 4),
          Text(label,
              style:
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class PersonOrFamilyCard extends StatelessWidget {
  const PersonOrFamilyCard({
    super.key,
    required this.name,
    required this.subtitle,
    required this.description,
    required this.imageUrl,
    required this.color,
    required this.icon,
    required this.onTap,
    this.onImageTap,
    this.adminActions,
  });

  final String name;
  final String subtitle;
  final String description;
  final String imageUrl;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onImageTap;
  final Widget? adminActions;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: onImageTap,
              child: CircleAvatar(
                radius: 26,
                backgroundColor: color.withValues(alpha: 0.12),
                backgroundImage: imageUrl.isNotEmpty
                    ? CachedNetworkImageProvider(imageUrl)
                    : null,
                child: imageUrl.isEmpty
                    ? Icon(icon, color: color, size: 26)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 14)),
                      ),
                      if (adminActions != null) adminActions!,
                    ],
                  ),
                  if (subtitle.isNotEmpty)
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

class SearchGroupHeader extends StatelessWidget {
  const SearchGroupHeader({
    super.key,
    required this.title,
    required this.color,
  });
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text(
        title,
        style:
            TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color),
      ),
    );
  }
}

class SimpleResultTile extends StatelessWidget {
  const SimpleResultTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        subtitle: subtitle.isNotEmpty
            ? Text(subtitle, style: const TextStyle(fontSize: 11.5))
            : null,
        onTap: onTap,
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: Colors.grey),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// حالة تحميل موحّدة للصفحة
class AboutLoading extends StatelessWidget {
  const AboutLoading({super.key});
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(strokeWidth: 2),
          SizedBox(height: 12),
          Text('جاري تحميل محتوى القرية…',
              style: TextStyle(fontSize: 13, color: Colors.grey)),
        ],
      ),
    );
  }
}

/// بطاقة خطأ موحّدة
class AboutError extends StatelessWidget {
  const AboutError({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 12),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.red)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    );
  }
}

/// ورقة التفاصيل المنبثقة (مستخدمة من جميع التبويبات)
Future<void> showAboutDetailSheet({
  required BuildContext context,
  required String title,
  String subtitle = '',
  String body = '',
  List<String> images = const [],
  Color? accentColor,
}) async {
  final color = accentColor ?? kVillageAboutColor;
  final cleanImages = images.where((u) => u.trim().isNotEmpty).toList();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 16.5, fontWeight: FontWeight.w900)),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
            if (cleanImages.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 180,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: cleanImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) => GestureDetector(
                    onTap: () => AppImageViewer.show(
                      ctx,
                      urls: cleanImages,
                      initialIndex: idx,
                      title: title,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: CachedNetworkImage(
                        imageUrl: cleanImages[idx],
                        width: 240,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (body.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(body, style: const TextStyle(fontSize: 13, height: 1.6)),
            ],
          ],
        ),
      ),
    ),
  );
}

/// حفظ صورة الغلاف للقرية مع الاحتفاظ بكل الحقول الأخرى
Future<void> updateVillageCover({
  required BuildContext context,
  required VillageInfo? current,
  required VillageInfoService infoService,
}) async {
  final url = await pickAndUploadImage(context);
  if (url == null || url.isEmpty) return;

  final info = current ??
      const VillageInfo(
        id: 'main',
        name: 'قرية أبودشيشة',
      );

  final updated = VillageInfo(
    id: info.id,
    name: info.name,
    description: info.description,
    population: info.population,
    area: info.area,
    founded: info.founded,
    history: info.history,
    institutions: info.institutions,
    archive: [url, ...info.archive],
    nameOrigin: info.nameOrigin,
    location: info.location,
    administrative: info.administrative,
    nature: info.nature,
    famousFor: info.famousFor,
    imageUrl: info.imageUrl,
    mapUrl: info.mapUrl,
  );
  await infoService.saveInfo(updated);
  if (context.mounted) {
    AppHelpers.showToast('تم تحديث صورة القرية بنجاح ✅');
  }
}

/// أزرار تعديل/حذف للأدمن على بطاقة المحتوى
class AdminCardActions extends StatelessWidget {
  const AdminCardActions({
    super.key,
    required this.isAdmin,
    required this.id,
    required this.collection,
    required this.onEdit,
    required this.onDelete,
  });

  final bool isAdmin;
  final String id;
  final String collection;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    if (!isAdmin) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'تعديل',
          icon: const Icon(Icons.edit_rounded, size: 18),
          style: IconButton.styleFrom(foregroundColor: kVillageAboutColor),
          onPressed: onEdit,
        ),
        IconButton(
          tooltip: 'حذف',
          icon: const Icon(Icons.delete_rounded, size: 18),
          style: IconButton.styleFrom(foregroundColor: Colors.red),
          onPressed: onDelete,
        ),
      ],
    );
  }
}

/// حقل رفع صورة موحد وحديث (يدعم الهاتف والكمبيوتر عبر Cloudinary دون روابط نصية).
class VillageImageUploadField extends StatefulWidget {
  const VillageImageUploadField({
    super.key,
    required this.label,
    required this.initialUrl,
    required this.onChanged,
  });

  final String label;
  final String initialUrl;
  final ValueChanged<String> onChanged;

  @override
  State<VillageImageUploadField> createState() =>
      _VillageImageUploadFieldState();
}

class _VillageImageUploadFieldState extends State<VillageImageUploadField> {
  late String _url = widget.initialUrl.trim();
  bool _uploading = false;

  Future<void> _pick() async {
    setState(() => _uploading = true);
    try {
      final url = await pickAndUploadImage(context, current: _url);
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _url = url);
        widget.onChanged(url);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _clear() {
    setState(() => _url = '');
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = _url.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        if (hasImage)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: _url,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    height: 80,
                    color: theme.colorScheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
              Positioned(
                top: 6,
                left: 6,
                child: IconButton.filled(
                  tooltip: 'إزالة الصورة',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 16),
                  onPressed: _uploading ? null : _clear,
                ),
              ),
            ],
          ),
        if (hasImage) const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: _uploading ? null : _pick,
          icon: _uploading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_photo_alternate_rounded, size: 18),
          label: Text(
            _uploading
                ? 'جاري رفع الصورة...'
                : (hasImage
                    ? 'تغيير الصورة من الجهاز'
                    : 'رفع صورة من الجهاز'),
          ),
        ),
      ],
    );
  }
}
