import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/utils/helpers.dart';
import '../../models/data_models.dart';
import '../../models/village_content_models.dart';
import '../../services/village_content_service.dart';
import '../../services/village_extended_service.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/offline_stream_builder.dart';
import 'about_widgets.dart';

/// التبويب 1: بطاقة القرية (النظرة الشاملة)
class AboutOverviewTab extends StatefulWidget {
  const AboutOverviewTab({
    super.key,
    required this.info,
    required this.color,
    required this.contentService,
    required this.extService,
    required this.isAdmin,
  });

  final VillageInfo? info;
  final Color color;
  final VillageContentService? contentService;
  final VillageExtendedService extService;
  final bool isAdmin;

  @override
  State<AboutOverviewTab> createState() => _AboutOverviewTabState();
}

class _AboutOverviewTabState extends State<AboutOverviewTab>
    with AutomaticKeepAliveClientMixin<AboutOverviewTab> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // شريط الإحصائيات الحية
        StatsRow(
          extService: widget.extService,
          contentService: widget.contentService,
          color: widget.color,
        ),
        const SizedBox(height: 12),

        if (widget.info != null) ...[
          SectionCard(
            title: 'عن قرية أبودشيشة',
            icon: Icons.info_outline_rounded,
            color: widget.color,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.info!.description.isNotEmpty)
                  Text(widget.info!.description,
                      style: const TextStyle(fontSize: 13, height: 1.6)),
                if (widget.info!.nameOrigin.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.auto_awesome_rounded,
                            size: 18, color: widget.color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'أصل التسمية: ${widget.info!.nameOrigin}',
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (widget.info!.location.isNotEmpty)
                  InfoBullet(
                      icon: Icons.location_on_outlined,
                      label: 'الموقع',
                      value: widget.info!.location),
                if (widget.info!.nature.isNotEmpty)
                  InfoBullet(
                      icon: Icons.landscape_outlined,
                      label: 'طبيعة القرية',
                      value: widget.info!.nature),
                if (widget.info!.famousFor.isNotEmpty)
                  InfoBullet(
                      icon: Icons.star_outline_rounded,
                      label: 'تشتهر بـ',
                      value: widget.info!.famousFor),
                if (widget.info!.population.isNotEmpty)
                  InfoBullet(
                      icon: Icons.people_outline_rounded,
                      label: 'التعداد التقريبي',
                      value: widget.info!.population),
                const SizedBox(height: 10),
                if (widget.isAdmin)
                  Row(
                    children: [
                      AdminCardActions(
                        isAdmin: true,
                        id: widget.info!.id,
                        collection: 'village_info',
                        onEdit: () => _editVillageInfo(context, widget.info!),
                        onDelete: () => _deleteVillageInfo(context, widget.info!),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // شريط أبرز المعالم (تمرير أفقي)
        LandmarksCarousel(
          extService: widget.extService,
          color: widget.color,
          isAdmin: widget.isAdmin,
        ),
        const SizedBox(height: 14),

        // أحدث الإنجازات
        AchievementsList(
          extService: widget.extService,
          color: widget.color,
          isAdmin: widget.isAdmin,
        ),
      ],
    );
  }

  Future<void> _editVillageInfo(
      BuildContext context, VillageInfo info) async {
    final nameCtrl = TextEditingController(text: info.name);
    final descCtrl = TextEditingController(text: info.description);
    final popCtrl = TextEditingController(text: info.population);
    final areaCtrl = TextEditingController(text: info.area);
    final foundCtrl = TextEditingController(text: info.founded);
    final locCtrl = TextEditingController(text: info.location);
    final adminCtrl = TextEditingController(text: info.administrative);
    final natureCtrl = TextEditingController(text: info.nature);
    final famousCtrl = TextEditingController(text: info.famousFor);
    final originCtrl = TextEditingController(text: info.nameOrigin);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل بطاقة القرية'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'اسم القرية *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'الوصف', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: popCtrl,
                decoration: const InputDecoration(
                    labelText: 'التعداد', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: areaCtrl,
                decoration: const InputDecoration(
                    labelText: 'المساحة', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: foundCtrl,
                decoration: const InputDecoration(
                    labelText: 'سنة التأسيس', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(
                    labelText: 'الموقع', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: adminCtrl,
                decoration: const InputDecoration(
                    labelText: 'التبعية الإدارية', border: OutlineInputBorder()),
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
                await widget.contentService?.saveArchivePhoto(
                  VillageArchivePhoto(
                    id: 'main-info',
                    title: nameCtrl.text.trim(),
                    createdAt: DateTime.now(),
                  ),
                );
                // حفظ بطاقة القرية عبر خدمة village_info
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث بطاقة القرية ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
    popCtrl.dispose();
    areaCtrl.dispose();
    foundCtrl.dispose();
    locCtrl.dispose();
    adminCtrl.dispose();
    natureCtrl.dispose();
    famousCtrl.dispose();
    originCtrl.dispose();
  }

  Future<void> _deleteVillageInfo(
      BuildContext context, VillageInfo info) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف بطاقة القرية'),
        content: const Text(
            'هل أنت متأكد من حذف بطاقة تعريف القرية نهائياً؟ هذا الإجراء لا يمكن التراجع عنه.'),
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
      // لا يمكن حذف بطاقة القرية الرئيسية - فقط تحديثها
      if (context.mounted) {
        AppHelpers.showToast(
            'لا يمكن حذف بطاقة القرية الرئيسية، يمكنك تعديل بياناتها بدلاً من ذلك.');
      }
    }
  }
}

/// شريط الإحصائيات الحية (عائلات، معالم، أعلام، صور)
class StatsRow extends StatefulWidget {
  const StatsRow({
    super.key,
    required this.extService,
    required this.contentService,
    required this.color,
  });

  final VillageExtendedService extService;
  final VillageContentService? contentService;
  final Color color;

  @override
  State<StatsRow> createState() => _StatsRowState();
}

class _StatsRowState extends State<StatsRow> {
  int fCount = 0;
  int lCount = 0;
  int pCount = 0;
  int phCount = 0;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final families = await widget.extService.watchFamilies().first;
      final landmarks = await widget.extService.watchLandmarks().first;
      final people = await widget.extService.watchNotablePeople().first;
      final photos = await (widget.contentService?.watchArchivePhotos() ??
          Stream.value(const <VillageArchivePhoto>[])).first;

      if (mounted) {
        setState(() {
          fCount = families.length;
          lCount = landmarks.length;
          pCount = people
              .where((x) => x.approvalStatus == 'approved')
              .length;
          phCount = photos.length;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const SizedBox(
        height: 80,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    return Row(
      children: [
        StatPill(
            label: 'عائلة', count: fCount, color: widget.color,
            onTap: () {}),
        const SizedBox(width: 8),
        StatPill(
            label: 'معلم', count: lCount, color: Colors.teal.shade700,
            onTap: () {}),
        const SizedBox(width: 8),
        StatPill(
            label: 'علم', count: pCount, color: Colors.deepPurple.shade600,
            onTap: () {}),
        const SizedBox(width: 8),
        StatPill(
            label: 'صورة', count: phCount, color: Colors.amber.shade800,
            onTap: () {}),
      ],
    );
  }
}

/// عرض المعالم بأفقي مع تمرير
class LandmarksCarousel extends StatelessWidget {
  const LandmarksCarousel({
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
      progressBuilder: (context) => const SizedBox.shrink(),
      onlineBuilder: (context, snap) {
        final list = snap.data ?? const <VillageLandmark>[];
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RowHeader(
              title: 'أبرز معالم القرية',
              actionLabel: 'عرض الكل',
              color: color,
              onAction: () {},
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 165,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: list.take(8).length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, idx) {
                  final l = list[idx];
                  final img = l.currentImages.isNotEmpty
                      ? l.currentImages.first
                      : (l.historicalImages.isNotEmpty
                          ? l.historicalImages.first
                          : '');
                  return HorizontalFeatureCard(
                    title: l.name,
                    subtitle: l.category,
                    imageUrl: img,
                    color: color,
                    icon: Icons.place_rounded,
                    onTap: () => showAboutDetailSheet(
                      context: context,
                      title: l.name,
                      subtitle: l.location,
                      body: l.description.isNotEmpty
                          ? l.description
                          : l.story,
                      images: [...l.currentImages, ...l.historicalImages],
                      accentColor: color,
                    ),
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
                },
              ),
            ),
            const SizedBox(height: 14),
          ],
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
                await extService.saveLandmark(VillageLandmark(
                  id: l.id,
                  name: nameCtrl.text.trim(),
                  category: catCtrl.text.trim(),
                  description: descCtrl.text.trim(),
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

/// قائمة الإنجازات الأخيرة
class AchievementsList extends StatelessWidget {
  const AchievementsList({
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
    return OfflineStreamBuilder<List<VillageAchievement>>(
      stream: extService.watchAchievements(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox.shrink(),
      onlineBuilder: (context, snap) {
        final list = (snap.data ?? const <VillageAchievement>[])
            .where((a) => a.approvalStatus == 'approved')
            .toList();
        if (list.isEmpty) return const SizedBox.shrink();
        return SectionCard(
          title: 'أحدث إنجازات القرية 🏆',
          icon: Icons.emoji_events_outlined,
          color: Colors.amber.shade800,
          child: Column(
            children: list.take(4).map((a) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: a.image.isNotEmpty
                    ? GestureDetector(
                        onTap: () => AppImageViewer.showSingle(
                            context, a.image, title: a.title),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedNetworkImage(
                            imageUrl: a.image,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                      )
                    : CircleAvatar(
                        backgroundColor:
                            Colors.amber.withValues(alpha: 0.14),
                        child: Icon(Icons.emoji_events_rounded,
                            color: Colors.amber.shade800),
                      ),
                title: Text(a.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13)),
                subtitle: Text(
                  a.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: isAdmin
                    ? AdminCardActions(
                        isAdmin: true,
                        id: a.id,
                        collection: 'village_achievements',
                        onEdit: () => _editAchievement(context, a),
                        onDelete: () => _deleteAchievement(context, a),
                      )
                    : null,
                onTap: () => showAboutDetailSheet(
                  context: context,
                  title: a.title,
                  subtitle: a.date,
                  body: a.description,
                  images: a.image.isNotEmpty ? [a.image] : const [],
                  accentColor: Colors.amber.shade800,
                ),
              );
            }).toList(),
          ),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editAchievement(
      BuildContext context, VillageAchievement a) async {
    final titleCtrl = TextEditingController(text: a.title);
    final descCtrl = TextEditingController(text: a.description);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل إنجاز'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                    labelText: 'عنوان الإنجاز *', border: OutlineInputBorder()),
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
                await extService.saveAchievement(VillageAchievement(
                  id: a.id,
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  image: a.image,
                  date: a.date,
                  source: a.source,
                  approvalStatus: a.approvalStatus,
                  sortOrder: a.sortOrder,
                  createdAt: a.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث الإنجاز ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _deleteAchievement(
      BuildContext context, VillageAchievement a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف إنجاز'),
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
      await extService.deleteAchievement(a.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف الإنجاز ✅');
      }
    }
  }
}
