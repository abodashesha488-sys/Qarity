import 'package:flutter/material.dart';

import '../../core/utils/helpers.dart';
import '../../models/village_content_models.dart';
import '../../services/village_extended_service.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/offline_stream_builder.dart';
import 'about_widgets.dart';

/// التبويب 3: الأعلام والعائلات
class AboutPeopleTab extends StatefulWidget {
  const AboutPeopleTab({
    super.key,
    required this.color,
    required this.extService,
    required this.isAdmin,
  });

  final Color color;
  final VillageExtendedService extService;
  final bool isAdmin;

  @override
  State<AboutPeopleTab> createState() => _AboutPeopleTabState();
}

class _AboutPeopleTabState extends State<AboutPeopleTab>
    with AutomaticKeepAliveClientMixin<AboutPeopleTab> {
  int _peopleFilter = 0;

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
                (0, 'عائلات القرية'),
                (1, 'الشخصيات البارزة'),
                (2, 'سجل الوفاء'),
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(item.$2, style: const TextStyle(fontSize: 12)),
                    selected: _peopleFilter == item.$1,
                    selectedColor: widget.color.withValues(alpha: 0.16),
                    onSelected: (_) =>
                        setState(() => _peopleFilter = item.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_peopleFilter == 0)
          FamiliesList(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          )
        else if (_peopleFilter == 1)
          NotablePeopleList(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          )
        else
          MemorialPeopleList(
            extService: widget.extService,
            color: widget.color,
            isAdmin: widget.isAdmin,
          ),
      ],
    );
  }
}

/// عائلات القرية
class FamiliesList extends StatelessWidget {
  const FamiliesList({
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
    return OfflineStreamBuilder<List<VillageFamily>>(
      stream: extService.watchFamilies(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final list = snap.data ?? const <VillageFamily>[];
        if (list.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.family_restroom_rounded,
            message: 'لا توجد عائلات مسجلة بعد.',
          );
        }
        return Column(
          children: list.map((f) {
            final cover = f.imageUrls.isNotEmpty ? f.imageUrls.first : '';
            return PersonOrFamilyCard(
              name: f.name,
              subtitle: f.category,
              description: f.originHistory.isNotEmpty
                  ? f.originHistory
                  : f.description,
              imageUrl: cover,
              color: color,
              icon: Icons.family_restroom_rounded,
              onImageTap: cover.isNotEmpty
                  ? () => AppImageViewer.show(context,
                      urls: f.imageUrls, title: f.name)
                  : null,
              onTap: () => showAboutDetailSheet(
                context: context,
                title: f.name,
                subtitle: f.category,
                body: f.originHistory.isNotEmpty
                    ? f.originHistory
                    : f.description,
                images: f.imageUrls,
                accentColor: color,
              ),
              adminActions: isAdmin
                  ? AdminCardActions(
                      isAdmin: true,
                      id: f.id,
                      collection: 'village_families',
                      onEdit: () => _editFamily(context, f),
                      onDelete: () => _deleteFamily(context, f),
                    )
                  : null,
            );
          }).toList(),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editFamily(
      BuildContext context, VillageFamily f) async {
    final nameCtrl = TextEditingController(text: f.name);
    final catCtrl = TextEditingController(text: f.category);
    final descCtrl = TextEditingController(text: f.description);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل عائلة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'اسم العائلة *', border: OutlineInputBorder()),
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
                    labelText: 'وصف الأصل والتاريخ', border: OutlineInputBorder()),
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
                await extService.saveFamily(VillageFamily(
                  id: f.id,
                  name: nameCtrl.text.trim(),
                  category: catCtrl.text.trim(),
                  originHistory: descCtrl.text.trim(),
                  description: f.description,
                  imageUrls: f.imageUrls,
                  sortOrder: f.sortOrder,
                  createdAt: f.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث العائلة ✅');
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

  Future<void> _deleteFamily(
      BuildContext context, VillageFamily f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف عائلة'),
        content: Text('هل أنت متأكد من حذف «${f.name}» نهائياً؟'),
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
      await extService.deleteFamily(f.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف العائلة ✅');
      }
    }
  }
}

/// الشخصيات البارزة
class NotablePeopleList extends StatelessWidget {
  const NotablePeopleList({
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
    return OfflineStreamBuilder<List<VillageNotablePerson>>(
      stream: extService.watchNotablePeople(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final list = (snap.data ?? const <VillageNotablePerson>[])
            .where((p) => p.approvalStatus == 'approved')
            .toList();
        if (list.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.stars_rounded,
            message: 'لا توجد شخصيات بارزة مسجلة بعد.',
          );
        }
        return Column(
          children: list.map((p) {
            return PersonOrFamilyCard(
              name: p.fullName,
              subtitle: p.field,
              description: p.biography,
              imageUrl: p.photoUrl,
              color: color,
              icon: Icons.person_rounded,
              onImageTap: p.photoUrl.isNotEmpty
                  ? () => AppImageViewer.show(
                        context,
                        urls: [p.photoUrl, ...p.images],
                        title: p.fullName,
                      )
                  : null,
              onTap: () => showAboutDetailSheet(
                context: context,
                title: p.fullName,
                subtitle: p.field,
                body: p.biography,
                images: [
                  if (p.photoUrl.isNotEmpty) p.photoUrl,
                  ...p.images,
                ],
                accentColor: color,
              ),
              adminActions: isAdmin
                  ? AdminCardActions(
                      isAdmin: true,
                      id: p.id,
                      collection: 'village_notable_people',
                      onEdit: () => _editNotablePerson(context, p),
                      onDelete: () => _deleteNotablePerson(context, p),
                    )
                  : null,
            );
          }).toList(),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editNotablePerson(
      BuildContext context, VillageNotablePerson p) async {
    final nameCtrl = TextEditingController(text: p.fullName);
    final fieldCtrl = TextEditingController(text: p.field);
    final bioCtrl = TextEditingController(text: p.biography);
    final photoCtrl = TextEditingController(text: p.photoUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل شخصية بارزة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'الاسم الكامل *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: fieldCtrl,
                decoration: const InputDecoration(
                    labelText: 'المجال', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'السيرة الذاتية', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: photoCtrl,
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
                await extService.saveNotablePerson(VillageNotablePerson(
                  id: p.id,
                  fullName: nameCtrl.text.trim(),
                  field: fieldCtrl.text.trim(),
                  biography: bioCtrl.text.trim(),
                  photoUrl: photoCtrl.text.trim(),
                  images: p.images,
                  relationshipToVillage: p.relationshipToVillage,
                  approvalStatus: p.approvalStatus,
                  createdAt: p.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث الشخصية البارزة ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    nameCtrl.dispose();
    fieldCtrl.dispose();
    bioCtrl.dispose();
    photoCtrl.dispose();
  }

  Future<void> _deleteNotablePerson(
      BuildContext context, VillageNotablePerson p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف شخصية بارزة'),
        content: Text('هل أنت متأكد من حذف «${p.fullName}» نهائياً؟'),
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
      await extService.deleteNotablePerson(p.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف الشخصية البارزة ✅');
      }
    }
  }
}

/// سجل الوفاء
class MemorialPeopleList extends StatelessWidget {
  const MemorialPeopleList({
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
    return OfflineStreamBuilder<List<VillageMemorialPerson>>(
      stream: extService.watchMemorialPeople(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      onlineBuilder: (context, snap) {
        final list = snap.data ?? const <VillageMemorialPerson>[];
        if (list.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.favorite_border_rounded,
            message: 'لا توجد سجلات في سجل الوفاء بعد.',
          );
        }
        return Column(
          children: list.map((m) {
            final yr = m.dateOfDeath != null
                ? ' • ${m.dateOfDeath!.year}'
                : '';
            return PersonOrFamilyCard(
              name: m.fullName,
              subtitle: '${m.field}$yr',
              description: m.biography,
              imageUrl: m.photoUrl,
              color: Colors.blueGrey.shade700,
              icon: Icons.person_outline_rounded,
              onImageTap: m.photoUrl.isNotEmpty
                  ? () => AppImageViewer.show(
                        context,
                        urls: [m.photoUrl, ...m.images],
                        title: m.fullName,
                      )
                  : null,
              onTap: () => showAboutDetailSheet(
                context: context,
                title: m.fullName,
                subtitle: m.field,
                body: m.biography,
                images: [
                  if (m.photoUrl.isNotEmpty) m.photoUrl,
                  ...m.images,
                ],
                accentColor: Colors.blueGrey.shade700,
              ),
              adminActions: isAdmin
                  ? AdminCardActions(
                      isAdmin: true,
                      id: m.id,
                      collection: 'village_memorial_people',
                      onEdit: () => _editMemorialPerson(context, m),
                      onDelete: () => _deleteMemorialPerson(context, m),
                    )
                  : null,
            );
          }).toList(),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Future<void> _editMemorialPerson(
      BuildContext context, VillageMemorialPerson m) async {
    final nameCtrl = TextEditingController(text: m.fullName);
    final fieldCtrl = TextEditingController(text: m.field);
    final bioCtrl = TextEditingController(text: m.biography);
    final photoCtrl = TextEditingController(text: m.photoUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل سجل وفاء'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'الاسم الكامل *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: fieldCtrl,
                decoration: const InputDecoration(
                    labelText: 'المجال', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'السيرة الذاتية', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: photoCtrl,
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
                await extService.saveMemorialPerson(VillageMemorialPerson(
                  id: m.id,
                  fullName: nameCtrl.text.trim(),
                  field: fieldCtrl.text.trim(),
                  biography: bioCtrl.text.trim(),
                  photoUrl: photoCtrl.text.trim(),
                  images: m.images,
                  dateOfDeath: m.dateOfDeath,
                  createdAt: m.createdAt,
                ));
                if (context.mounted) {
                  Navigator.pop(ctx);
                  AppHelpers.showToast('تم تحديث سجل الوفاء ✅');
                }
              },
              child: const Text('حفظ')),
        ],
      ),
    );
    nameCtrl.dispose();
    fieldCtrl.dispose();
    bioCtrl.dispose();
    photoCtrl.dispose();
  }

  Future<void> _deleteMemorialPerson(
      BuildContext context, VillageMemorialPerson m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف سجل وفاء'),
        content: Text('هل أنت متأكد من حذف «${m.fullName}» نهائياً؟'),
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
      await extService.deleteMemorialPerson(m.id);
      if (context.mounted) {
        AppHelpers.showToast('تم حذف سجل الوفاء ✅');
      }
    }
  }
}
