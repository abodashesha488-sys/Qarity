import 'package:async/async.dart';
import 'package:flutter/material.dart';

import '../../core/utils/helpers.dart';
import '../../models/village_content_models.dart';
import '../../services/village_content_service.dart';
import '../../services/village_extended_service.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/offline_stream_builder.dart';
import 'about_widgets.dart';

/// التبويب 2: التاريخ والتطور
class AboutHistoryTab extends StatefulWidget {
  const AboutHistoryTab({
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
  State<AboutHistoryTab> createState() => _AboutHistoryTabState();
}

class _AboutHistoryTabState extends State<AboutHistoryTab>
    with AutomaticKeepAliveClientMixin<AboutHistoryTab> {
  int _historyFilter = 0;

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
                (0, 'الحقب والعمد'),
                (1, 'تطور القرية'),
                (2, 'قبل وبعد'),
                (3, 'التعليم والزراعة'),
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(item.$2,
                        style: const TextStyle(fontSize: 12)),
                    selected: _historyFilter == item.$1,
                    selectedColor: widget.color.withValues(alpha: 0.16),
                    onSelected: (_) =>
                        setState(() => _historyFilter = item.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_historyFilter == 0)
          ErasList(
            contentService: widget.contentService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          )
        else if (_historyFilter == 1)
          DevelopmentTimeline(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          )
        else if (_historyFilter == 2)
          BeforeAfterList(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          )
        else
          EducationAgriculture(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          ),
      ],
    );
  }
}

/// الحقب التاريخية (مع تقسيم للعرض)
class ErasList extends StatefulWidget {
  const ErasList({
    super.key,
    required this.contentService,
    required this.color,
    required this.isAdmin,
  });

  final VillageContentService? contentService;
  final Color color;
  final bool isAdmin;

  @override
  State<ErasList> createState() => _ErasListState();
}

class _ErasListState extends State<ErasList> {
  int _pageSize = 5;

  @override
  Widget build(BuildContext context) {
    return OfflineStreamBuilder<List<HistoryEra>>(
      stream: widget.contentService?.watchEras() ?? Stream.value(const []),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final eras = snap.data ?? const <HistoryEra>[];
        if (eras.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.history_edu_rounded,
            message: 'لا توجد حقب تاريخية مسجلة بعد.',
          );
        }
        final visible = eras.take(_pageSize).toList();
        return Column(
          children: [
            ...visible.map((e) {
              return MediaTimelineCard(
                title: e.title,
                badge: e.years,
                body: e.narrative,
                imageUrl: e.imageUrl,
                color: widget.color,
                onImageTap: e.imageUrl.isNotEmpty
                    ? () => AppImageViewer.showSingle(context, e.imageUrl,
                        title: e.title)
                    : null,
                adminActions: widget.isAdmin
                    ? AdminCardActions(
                        isAdmin: true,
                        id: e.id,
                        collection: 'village_history',
                        onEdit: () => _editEraDialog(context, e),
                        onDelete: () => _deleteEra(context, e),
                      )
                    : null,
              );
            }),
            if (eras.length > _pageSize)
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  onPressed: () =>
                      setState(() => _pageSize = _pageSize + 5),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('عرض المزيد'),
                ),
              ),
          ],
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editEraDialog(BuildContext context, HistoryEra era) async {
    final titleCtrl = TextEditingController(text: era.title);
    final yearsCtrl = TextEditingController(text: era.years);
    final narrativeCtrl = TextEditingController(text: era.narrative);
    final imageCtrl = TextEditingController(text: era.imageUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل حقبة تاريخية'),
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
                controller: yearsCtrl,
                decoration: const InputDecoration(
                    labelText: 'السنوات', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: narrativeCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'السرد التاريخي', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: imageCtrl,
                decoration: const InputDecoration(
                    labelText: 'رابط الصورة', border: OutlineInputBorder()),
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
                await widget.contentService?.saveEra(HistoryEra(
                  id: era.id,
                  title: titleCtrl.text.trim(),
                  years: yearsCtrl.text.trim(),
                  narrative: narrativeCtrl.text.trim(),
                  imageUrl: imageCtrl.text.trim(),
                  sortOrder: era.sortOrder,
                  createdAt: era.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث الحقبة ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    titleCtrl.dispose();
    yearsCtrl.dispose();
    narrativeCtrl.dispose();
    imageCtrl.dispose();
  }

  Future<void> _deleteEra(BuildContext context, HistoryEra era) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحقبة التاريخية'),
        content: Text('هل أنت متأكد من حذف «${era.title}» نهائياً؟'),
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
      await widget.contentService?.deleteDoc('village_history', era.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف الحقبة ✅');
      }
    }
  }
}

/// خط تطور القرية
class DevelopmentTimeline extends StatelessWidget {
  const DevelopmentTimeline({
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
    return OfflineStreamBuilder<List<VillageDevelopmentTimeline>>(
      stream: extService.watchDevelopmentTimeline(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final items = snap.data ?? const <VillageDevelopmentTimeline>[];
        if (items.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.timeline_rounded,
            message: 'لا توجد محطات تطور مسجلة بعد.',
          );
        }
        return Column(
          children: items.map((d) {
            final img = d.afterImage.isNotEmpty ? d.afterImage : d.beforeImage;
            return MediaTimelineCard(
              title: d.title,
              badge: d.date,
              body: d.description,
              imageUrl: img,
              color: color,
              onImageTap: img.isNotEmpty
                  ? () => AppImageViewer.showSingle(context, img,
                      title: d.title)
                  : null,
              adminActions: isAdmin
                  ? AdminCardActions(
                      isAdmin: true,
                      id: d.id,
                      collection: 'village_development_timeline',
                      onEdit: () => _editTimelineDialog(context, d),
                      onDelete: () => _deleteTimeline(context, d),
                    )
                  : null,
            );
          }).toList(),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editTimelineDialog(
      BuildContext context, VillageDevelopmentTimeline d) async {
    final titleCtrl = TextEditingController(text: d.title);
    final dateCtrl = TextEditingController(text: d.date);
    final descCtrl = TextEditingController(text: d.description);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل محطة تطور'),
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
                controller: dateCtrl,
                decoration: const InputDecoration(
                    labelText: 'التاريخ', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 3,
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
                await extService.saveDevelopmentTimeline(
                  VillageDevelopmentTimeline(
                    id: d.id,
                    title: titleCtrl.text.trim(),
                    date: dateCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    beforeImage: d.beforeImage,
                    afterImage: d.afterImage,
                    sortOrder: d.sortOrder,
                    createdAt: d.createdAt,
                  ),
                );
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث المحطة ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    titleCtrl.dispose();
    dateCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _deleteTimeline(
      BuildContext context, VillageDevelopmentTimeline d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف محطة تطور'),
        content: Text('هل أنت متأكد من حذف «${d.title}» نهائياً؟'),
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
      await extService.deleteDevelopmentTimeline(d.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف المحطة ✅');
      }
    }
  }
}

/// مقارنة قبل وبعد
class BeforeAfterList extends StatelessWidget {
  const BeforeAfterList({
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
    return OfflineStreamBuilder<List<VillageBeforeAfter>>(
      stream: extService.watchBeforeAfter(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final items = snap.data ?? const <VillageBeforeAfter>[];
        if (items.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.compare_rounded,
            message: 'لا توجد مقارنات «قبل وبعد» مضافة بعد.',
          );
        }
        return Column(
          children: items.map((b) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(b.location,
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 14)),
                      ),
                      if (isAdmin) ...[
                        AdminCardActions(
                          isAdmin: true,
                          id: b.id,
                          collection: 'village_before_after',
                          onEdit: () => _editBeforeAfter(context, b),
                          onDelete: () => _deleteBeforeAfter(context, b),
                        ),
                      ],
                    ],
                  ),
                  if (b.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(b.description,
                        style: const TextStyle(fontSize: 12.5)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ComparePhotoBox(
                          label: 'قديماً (${b.historicalDate})',
                          url: b.historicalImage,
                          onTap: b.historicalImage.isNotEmpty
                              ? () => AppImageViewer.show(
                                    context,
                                    urls: [
                                      b.historicalImage,
                                      if (b.currentImage.isNotEmpty)
                                        b.currentImage,
                                    ],
                                    title: '${b.location} — قديماً',
                                  )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ComparePhotoBox(
                          label: 'حديثاً (${b.currentDate})',
                          url: b.currentImage,
                          onTap: b.currentImage.isNotEmpty
                              ? () => AppImageViewer.show(
                                    context,
                                    urls: [
                                      if (b.historicalImage.isNotEmpty)
                                        b.historicalImage,
                                      b.currentImage,
                                    ],
                                    initialIndex:
                                        b.historicalImage.isNotEmpty
                                            ? 1
                                            : 0,
                                    title: '${b.location} — حديثاً',
                                  )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editBeforeAfter(
      BuildContext context, VillageBeforeAfter b) async {
    final locCtrl = TextEditingController(text: b.location);
    final histDateCtrl = TextEditingController(text: b.historicalDate);
    final currDateCtrl = TextEditingController(text: b.currentDate);
    final descCtrl = TextEditingController(text: b.description);
    final histImgCtrl = TextEditingController(text: b.historicalImage);
    final currImgCtrl = TextEditingController(text: b.currentImage);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل مقارنة قبل وبعد'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(
                    labelText: 'الموقع *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: histDateCtrl,
                decoration: const InputDecoration(
                    labelText: 'تاريخ الصورة القديمة', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: currDateCtrl,
                decoration: const InputDecoration(
                    labelText: 'تاريخ الصورة الحديثة', border: OutlineInputBorder()),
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
                controller: histImgCtrl,
                decoration: const InputDecoration(
                    labelText: 'رابط الصورة القديمة', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: currImgCtrl,
                decoration: const InputDecoration(
                    labelText: 'رابط الصورة الحديثة', border: OutlineInputBorder()),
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
                await extService.saveBeforeAfter(VillageBeforeAfter(
                  id: b.id,
                  location: locCtrl.text.trim(),
                  historicalDate: histDateCtrl.text.trim(),
                  currentDate: currDateCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  historicalImage: histImgCtrl.text.trim(),
                  currentImage: currImgCtrl.text.trim(),
                  sortOrder: b.sortOrder,
                  createdAt: b.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث المقارنة ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    locCtrl.dispose();
    histDateCtrl.dispose();
    currDateCtrl.dispose();
    descCtrl.dispose();
    histImgCtrl.dispose();
    currImgCtrl.dispose();
  }

  Future<void> _deleteBeforeAfter(
      BuildContext context, VillageBeforeAfter b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف مقارنة قبل وبعد'),
        content: Text('هل أنت متأكد من حذف «${b.location}» نهائياً؟'),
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
      await extService.deleteBeforeAfter(b.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف المقارنة ✅');
      }
    }
  }
}

/// تاريخ التعليم والزراعة
class EducationAgriculture extends StatelessWidget {
  const EducationAgriculture({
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
    return OfflineStreamBuilder<List<dynamic>>(
      stream: _combinedStream(extService),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final data = snap.data ?? const <List<dynamic>>[];
        final edus = (data[0] as List?) ?? const <VillageEducationHistory>[];
        final agris = (data[1] as List?) ?? const <VillageAgricultureHistory>[];
        if (edus.isEmpty && agris.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.school_outlined,
            message: 'لا توجد سجلات لتاريخ التعليم والزراعة بعد.',
          );
        }
        return Column(
          children: [
            ...edus.map((e) {
              final edu = e as VillageEducationHistory;
              final img =
                  edu.historicalPhotos.isNotEmpty ? edu.historicalPhotos.first : '';
              return MediaTimelineCard(
                title: edu.oldSchools.isNotEmpty
                    ? edu.oldSchools.join(' • ')
                    : 'تاريخ التعليم بالقرية',
                badge: 'التعليم',
                body: edu.historyOfEducation,
                imageUrl: img,
                color: Colors.blue.shade700,
                onImageTap: img.isNotEmpty
                    ? () => AppImageViewer.show(context,
                        urls: edu.historicalPhotos, title: 'التعليم')
                    : null,
                adminActions: isAdmin
                    ? AdminCardActions(
                        isAdmin: true,
                        id: edu.id,
                        collection: 'village_education_history',
                        onEdit: () => _editEducation(context, edu),
                        onDelete: () => _deleteEducation(context, edu),
                      )
                    : null,
              );
            }),
            ...agris.map((a) {
              final agri = a as VillageAgricultureHistory;
              final img = agri.images.isNotEmpty ? agri.images.first : '';
              return MediaTimelineCard(
                title: agri.crop,
                badge: 'الزراعة • ${agri.agriculturalArea}',
                body: agri.traditionalFarming.isNotEmpty
                    ? agri.traditionalFarming
                    : agri.farmerStory,
                imageUrl: img,
                color: Colors.green.shade700,
                onImageTap: img.isNotEmpty
                    ? () => AppImageViewer.show(context,
                        urls: agri.images, title: agri.crop)
                    : null,
                adminActions: isAdmin
                    ? AdminCardActions(
                        isAdmin: true,
                        id: agri.id,
                        collection: 'village_agriculture_history',
                        onEdit: () => _editAgriculture(context, agri),
                        onDelete: () => _deleteAgriculture(context, agri),
                      )
                    : null,
              );
            }),
          ],
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editEducation(
      BuildContext context, VillageEducationHistory edu) async {
    final schoolsCtrl = TextEditingController(text: edu.oldSchools.join(', '));
    final histCtrl = TextEditingController(text: edu.historyOfEducation);
    final photosCtrl = TextEditingController(text: edu.historicalPhotos.join(', '));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل سجل تعليمي'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: schoolsCtrl,
                decoration: const InputDecoration(
                    labelText: 'المدارس (افصل بين كلاً بفاصلة)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: histCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'تاريخ التعليم بالقرية',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: photosCtrl,
                decoration: const InputDecoration(
                    labelText: 'صور تاريخية (افصل بين كلاً بفاصلة)',
                    border: OutlineInputBorder()),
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
                await extService.saveEducationHistory(VillageEducationHistory(
                  id: edu.id,
                  oldSchools: schoolsCtrl.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList(),
                  historyOfEducation: histCtrl.text.trim(),
                  historicalPhotos: photosCtrl.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList(),
                  sortOrder: edu.sortOrder,
                  createdAt: edu.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث السجل التعليمي ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    schoolsCtrl.dispose();
    histCtrl.dispose();
    photosCtrl.dispose();
  }

  Future<void> _deleteEducation(
      BuildContext context, VillageEducationHistory edu) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف سجل تعليمي'),
        content: Text('هل أنت متأكد من حذف «${edu.oldSchools.firstOrNull ?? ''}» نهائياً؟'),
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
      await extService.deleteEducationHistory(edu.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف السجل التعليمي ✅');
      }
    }
  }

  Future<void> _editAgriculture(
      BuildContext context, VillageAgricultureHistory agri) async {
    final cropCtrl = TextEditingController(text: agri.crop);
    final areaCtrl = TextEditingController(text: agri.agriculturalArea);
    final tradCtrl = TextEditingController(text: agri.traditionalFarming);
    final storyCtrl = TextEditingController(text: agri.farmerStory);
    final imgCtrl = TextEditingController(text: agri.images.join(', '));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل سجل زراعي'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: cropCtrl,
                decoration: const InputDecoration(
                    labelText: 'المحصول *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: areaCtrl,
                decoration: const InputDecoration(
                    labelText: 'المساحة الزراعية', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: tradCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'الزراعة التقليدية', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: storyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'قصة المزارع', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: imgCtrl,
                decoration: const InputDecoration(
                    labelText: 'صور (افصل بين كلاً بفاصلة)', border: OutlineInputBorder()),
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
                await extService.saveAgricultureHistory(VillageAgricultureHistory(
                  id: agri.id,
                  crop: cropCtrl.text.trim(),
                  agriculturalArea: areaCtrl.text.trim(),
                  traditionalFarming: tradCtrl.text.trim(),
                  farmerStory: storyCtrl.text.trim(),
                  images: imgCtrl.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList(),
                  sortOrder: agri.sortOrder,
                  createdAt: agri.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث السجل الزراعي ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    cropCtrl.dispose();
    areaCtrl.dispose();
    tradCtrl.dispose();
    storyCtrl.dispose();
    imgCtrl.dispose();
  }

  Future<void> _deleteAgriculture(
      BuildContext context, VillageAgricultureHistory agri) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف سجل زراعي'),
        content: Text('هل أنت متأكد من حذف «${agri.crop}» نهائياً؟'),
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
      await extService.deleteAgricultureHistory(agri.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف السجل الزراعي ✅');
      }
    }
  }

  Stream<List<dynamic>> _combinedStream(VillageExtendedService ext) {
    return StreamZip([
      ext.watchEducationHistory(),
      ext.watchAgricultureHistory(),
    ]).map((list) => list as List<dynamic>);
  }
}
