import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/utils/helpers.dart';
import '../../models/village_content_models.dart';
import '../../services/village_content_service.dart';
import '../../services/village_extended_service.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/offline_stream_builder.dart';
import 'about_widgets.dart';

/// التبويب 4: المعالم والأرشيف
class AboutArchiveTab extends StatefulWidget {
  const AboutArchiveTab({
    super.key,
    required this.color,
    required this.contentService,
    required this.extService,
    required this.isAdmin,
  });

  final Color color;
  final VillageContentService? contentService;
  final VillageExtendedService extService;
  final bool isAdmin;

  @override
  State<AboutArchiveTab> createState() => _AboutArchiveTabState();
}

class _AboutArchiveTabState extends State<AboutArchiveTab>
    with AutomaticKeepAliveClientMixin<AboutArchiveTab> {
  int _archiveFilter = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final item in const [
                (0, 'معالم القرية'),
                (1, 'الأرشيف والصور'),
                (2, 'الوثائق والتسجيلات'),
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(item.$2, style: const TextStyle(fontSize: 12)),
                    selected: _archiveFilter == item.$1,
                    selectedColor: widget.color.withValues(alpha: 0.16),
                    onSelected: (_) =>
                        setState(() => _archiveFilter = item.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_archiveFilter == 0)
          LandmarksList(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          )
        else if (_archiveFilter == 1)
          ArchivePhotosGrid(
            contentService: widget.contentService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          )
        else
          ArchiveItemsList(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          ),
      ],
    );
  }
}

/// قائمة المعالم
class LandmarksList extends StatelessWidget {
  const LandmarksList({
    super.key,
    required this.extService,
    required this.color,
    required this.isAdmin,
  });

  final VillageExtendedService extService;
  final Color color;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return OfflineStreamBuilder<List<VillageLandmark>>(
      stream: extService.watchLandmarks(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final list = snap.data ?? const <VillageLandmark>[];
        if (list.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.place_outlined,
            message: 'لا توجد معالم مسجلة حالياً.',
          );
        }
        return Column(
          children: list.map((l) {
            final imgs = [...l.currentImages, ...l.historicalImages];
            final cover = imgs.isNotEmpty ? imgs.first : '';
            return MediaTimelineCard(
              title: l.name,
              badge: l.category,
              body: l.description.isNotEmpty ? l.description : l.story,
              imageUrl: cover,
              color: color,
              onImageTap: imgs.isNotEmpty
                  ? () => AppImageViewer.show(context,
                      urls: imgs, title: l.name)
                  : null,
              adminActions: isAdmin
                  ? AdminCardActions(
                      isAdmin: true,
                      id: l.id,
                      collection: 'village_landmarks',
                      onEdit: () => _editLandmark(context, l),
                      onDelete: () => _deleteLandmark(context, l),
                    )
                  : null,
            );
          }).toList(),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editLandmark(
      BuildContext context, VillageLandmark l) async {
    final nameCtrl = TextEditingController(text: l.name);
    final catCtrl = TextEditingController(text: l.category);
    final descCtrl = TextEditingController(text: l.description);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل معلم'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'اسم المعلم *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(
                    labelText: 'الفئة', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'الوصف/القصة', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () async {
                await extService.saveLandmark(VillageLandmark(
                  id: l.id,
                  name: nameCtrl.text.trim(),
                  category: catCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  story: l.story,
                  currentImages: l.currentImages,
                  historicalImages: l.historicalImages,
                  location: l.location,
                  sortOrder: l.sortOrder,
                  createdAt: l.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث المعلم ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    nameCtrl.dispose();
    catCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _deleteLandmark(
      BuildContext context, VillageLandmark l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف معلم'),
        content: Text('هل أنت متأكد من حذف «${l.name}» نهائياً؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) {
      await extService.deleteLandmark(l.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف المعلم ✅');
      }
    }
  }
}

/// شبكة صور الأرشيف
class ArchivePhotosGrid extends StatelessWidget {
  const ArchivePhotosGrid({
    super.key,
    required this.contentService,
    required this.color,
    required this.isAdmin,
  });

  final VillageContentService? contentService;
  final Color color;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return OfflineStreamBuilder<List<VillageArchivePhoto>>(
      stream: contentService?.watchArchivePhotos() ?? Stream.value(const []),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final photos = snap.data ?? const <VillageArchivePhoto>[];
        if (photos.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.photo_library_outlined,
            message: 'لا توجد صور مضافة في أرشيف القرية بعد.',
          );
        }
        final urls = photos
            .map((p) => p.imageUrl)
            .where((u) => u.isNotEmpty)
            .toList();
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: photos.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.85,
          ),
          itemBuilder: (_, idx) {
            final p = photos[idx];
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: p.imageUrl.isNotEmpty
                  ? () {
                      final i = urls.indexOf(p.imageUrl);
                      AppImageViewer.show(
                        context,
                        urls: urls,
                        initialIndex: i >= 0 ? i : 0,
                        title: p.title,
                      );
                    }
                  : null,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: color.withValues(alpha: 0.22)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          p.imageUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: p.imageUrl,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                )
                              : Icon(Icons.photo_outlined,
                                  size: 40,
                                  color: color.withValues(alpha: 0.4)),
                          if (isAdmin)
                            Positioned(
                              top: 4,
                              right: 4,
                              child: ColoredBox(
                                color: Colors.black.withValues(alpha: 0.5),
                                child: IconButton(
                                  icon: const Icon(Icons.delete_rounded,
                                      color: Colors.red, size: 20),
                                  onPressed: () =>
                                      _deleteArchivePhoto(context, p),
                                  tooltip: 'حذف',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12),
                          ),
                          if (p.year.isNotEmpty)
                            Text(p.year,
                                style: const TextStyle(
                                    fontSize: 10.5, color: Colors.grey)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _deleteArchivePhoto(
      BuildContext context, VillageArchivePhoto p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف صورة أرشيف'),
        content: Text('هل أنت متأكد من حذف «${p.title}» نهائياً؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) {
      await contentService?.deleteDoc('village_archive_photos', p.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف صورة الأرشيف ✅');
      }
    }
  }
}

/// عناصر الأرشيف (وثائق، تسجيلات، إلخ)
class ArchiveItemsList extends StatelessWidget {
  const ArchiveItemsList({
    super.key,
    required this.extService,
    required this.color,
    required this.isAdmin,
  });

  final VillageExtendedService extService;
  final Color color;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return OfflineStreamBuilder<List<VillageArchiveItem>>(
      stream: extService.watchApprovedArchiveItems(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final items = snap.data ?? const <VillageArchiveItem>[];
        if (items.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.folder_open_rounded,
            message: 'لا توجد وثائق أو تسجيلات معتمدة بعد.',
          );
        }
        return Column(
          children: items.map((a) {
            return MediaTimelineCard(
              title: a.title,
              badge: a.category,
              body: a.description,
              imageUrl: a.imageUrl,
              color: color,
              onImageTap: a.imageUrl.isNotEmpty
                  ? () => AppImageViewer.showSingle(context, a.imageUrl,
                      title: a.title)
                  : null,
              adminActions: isAdmin
                  ? AdminCardActions(
                      isAdmin: true,
                      id: a.id,
                      collection: 'village_archive_items',
                      onEdit: () => _editArchiveItem(context, a),
                      onDelete: () => _deleteArchiveItem(context, a),
                    )
                  : null,
            );
          }).toList(),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editArchiveItem(
      BuildContext context, VillageArchiveItem a) async {
    final titleCtrl = TextEditingController(text: a.title);
    final catCtrl = TextEditingController(text: a.category);
    final descCtrl = TextEditingController(text: a.description);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل عنصر أرشيف'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                    labelText: 'العنوان *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(
                    labelText: 'الفئة', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'الوصف', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () async {
                await extService.saveArchiveItem(VillageArchiveItem(
                  id: a.id,
                  title: titleCtrl.text.trim(),
                  category: catCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  imageUrl: a.imageUrl,
                  sortOrder: a.sortOrder,
                  createdAt: a.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث عنصر الأرشيف ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    titleCtrl.dispose();
    catCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _deleteArchiveItem(
      BuildContext context, VillageArchiveItem a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف عنصر أرشيف'),
        content: Text('هل أنت متأكد من حذف «${a.title}» نهائياً؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) {
      await extService.deleteArchiveItem(a.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف عنصر الأرشيف ✅');
      }
    }
  }
}
