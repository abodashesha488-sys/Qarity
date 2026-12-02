import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/helpers.dart';
import '../../core/utils/launch_link.dart';
import '../../models/village_content_models.dart';
import '../../services/share_service.dart';
import '../../services/village_content_service.dart';
import '../../widgets/qurity_app_bar.dart';
import 'village_content_admin.dart';
import 'village_facilities_screen.dart';

/// شاشة متخصصة وعصرية لباقي منشآت القرية الخمس:
/// (الوحدة الصحية، مكتب البريد، الجمعية الزراعية، مساجد القرية، مكتب الأوقاف)
/// تعرض هوية كل منشأة وما يناسبها من أقسام وخدمات وتواصل وسجلات فرعية.
class SpecializedFacilityScreen extends StatefulWidget {
  const SpecializedFacilityScreen({
    super.key,
    required this.facility,
    this.contentService,
    this.firestoreOverride,
    this.isAdminOverride,
  });

  final FacilityInfo facility;
  final VillageContentService? contentService;
  final FirebaseFirestore? firestoreOverride;
  final bool? isAdminOverride;

  @override
  State<SpecializedFacilityScreen> createState() =>
      _SpecializedFacilityScreenState();
}

class _SpecializedFacilityScreenState extends State<SpecializedFacilityScreen>
    with SingleTickerProviderStateMixin {
  late final VillageContentService? _contentService = _initContentService();
  late final FirebaseFirestore? _db = _initFirestore();
  late final TabController _tabController =
      TabController(length: 2, vsync: this);
  bool _isAdmin = false;

  VillageContentService? _initContentService() {
    if (widget.contentService != null) return widget.contentService;
    if (widget.firestoreOverride != null) {
      return VillageContentService(widget.firestoreOverride);
    }
    try {
      if (Firebase.apps.isNotEmpty) return VillageContentService();
    } catch (_) {}
    return null;
  }

  FirebaseFirestore? _initFirestore() {
    if (widget.firestoreOverride != null) return widget.firestoreOverride;
    try {
      if (Firebase.apps.isNotEmpty) return FirebaseFirestore.instance;
    } catch (_) {}
    return null;
  }

  @override
  void initState() {
    super.initState();
    _checkAdmin();
  }

  Future<void> _checkAdmin() async {
    if (widget.isAdminOverride != null) {
      setState(() => _isAdmin = widget.isAdminOverride!);
      return;
    }
    try {
      final ok = await canManageVillageContent();
      if (mounted) setState(() => _isAdmin = ok);
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String get _firstTabLabel => switch (widget.facility.id) {
        'health_unit' => 'العيادات والرعاية 🩺',
        'post_office' => 'الخدمات البريدية 📮',
        'agricultural_coop' => 'خدمات الفلاح 🌾',
        'mosques' => 'دليل المساجد 🕌',
        'awqaf_office' => 'الإشراف والوعظ 🏛️',
        _ => 'عن المنشأة',
      };

  String get _secondTabLabel => switch (widget.facility.id) {
        'health_unit' => 'الأقسام والأطباء',
        'post_office' => 'شبابيك المكتب',
        'agricultural_coop' => 'الأقسام الزراعية',
        'mosques' => 'الأنشطة والتحفيظ',
        'awqaf_office' => 'المكاتب التابعة',
        _ => 'السجلات',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final f = widget.facility;
    final color = f.color;

    final metaStream = _db
        ?.collection('village_institutions')
        .doc('facility_meta_${f.id}')
        .snapshots();

    final instStream = _contentService?.watchInstitutions() ??
        Stream.value(const <VillageInstitution>[]);

    return Scaffold(
      appBar: QurityAppBar(
        title: f.title,
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'إضافة سجل / فرع',
              icon: const Icon(Icons.add_circle_outline_rounded),
              onPressed: () => _openRecordSheet(context),
            ),
          IconButton(
            tooltip: 'مشاركة',
            icon: const Icon(Icons.share_rounded),
            onPressed: () {
              ShareService.shareContent(
                title: '${f.title} — قرية أبودشيشة',
                body: '${f.description}\nالموقع: ${f.location}',
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: metaStream,
        builder: (context, metaSnap) {
          final meta = metaSnap.data?.data();
          final coverImage = (meta?['imageUrl'] as String? ?? '').trim();
          final desc = (meta?['description'] as String? ?? '').trim().isNotEmpty
              ? (meta!['description'] as String).trim()
              : f.description;
          final hours =
              (meta?['workingHours'] as String? ?? '').trim().isNotEmpty
                  ? (meta!['workingHours'] as String).trim()
                  : f.workingHours;
          final location = (meta?['location'] as String? ?? '').trim().isNotEmpty
              ? (meta!['location'] as String).trim()
              : f.location;
          final phone = (meta?['phone'] as String? ?? '').trim().isNotEmpty
              ? (meta!['phone'] as String).trim()
              : f.phone;

          return StreamBuilder<List<VillageInstitution>>(
            stream: instStream,
            builder: (context, instSnap) {
              final records = (instSnap.data ?? const <VillageInstitution>[])
                  .where((i) => i.type == f.typeKey)
                  .toList();

              return Column(
                children: [
                  _buildIdentityHero(
                    color: color,
                    coverImage: coverImage,
                    hours: hours,
                    location: location,
                    recordsCount: records.length,
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                      tabs: [
                        Tab(text: _firstTabLabel),
                        Tab(
                          text: f.id == 'mosques'
                              ? _secondTabLabel
                              : '$_secondTabLabel (${records.length})',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        f.id == 'mosques'
                            ? _buildMosquesDirectoryTab(
                                theme: theme,
                                color: color,
                                records: records,
                                desc: desc,
                                location: location,
                                hours: hours,
                              )
                            : _buildOverviewTab(
                                theme: theme,
                                color: color,
                                desc: desc,
                                hours: hours,
                                location: location,
                                phone: phone,
                              ),
                        f.id == 'mosques'
                            ? _buildOverviewTab(
                                theme: theme,
                                color: color,
                                desc: desc,
                                hours: hours,
                                location: location,
                                phone: phone,
                              )
                            : _buildRecordsTab(
                                theme: theme,
                                color: color,
                                records: records,
                              ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildIdentityHero({
    required Color color,
    required String coverImage,
    required String hours,
    required String location,
    required int recordsCount,
  }) {
    final f = widget.facility;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      height: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (coverImage.isNotEmpty)
            CachedNetworkImage(imageUrl: coverImage, fit: BoxFit.cover)
          else
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    color,
                    Color.lerp(color, Colors.black, 0.35) ?? color,
                  ],
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: coverImage.isNotEmpty ? 0.25 : 0.05),
                  Colors.black.withValues(alpha: coverImage.isNotEmpty ? 0.80 : 0.38),
                ],
              ),
            ),
          ),
          Positioned(
            left: -16,
            top: -12,
            child: Icon(
              f.icon,
              size: 110,
              color: Colors.white.withValues(alpha: 0.12),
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
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(f.icon, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            f.subtitle,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _HeroPill(icon: Icons.schedule_rounded, label: hours),
                    _HeroPill(
                      icon: Icons.location_on_outlined,
                      label: location,
                    ),
                    if (recordsCount > 0)
                      _HeroPill(
                        icon: Icons.folder_copy_outlined,
                        label: '$recordsCount سجل مسجل',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab({
    required ThemeData theme,
    required Color color,
    required String desc,
    required String hours,
    required String location,
    required String phone,
  }) {
    final f = widget.facility;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (f.id == 'health_unit') ...[
          _HighlightBanner(
            color: color,
            icon: Icons.emergency_rounded,
            title: 'رعاية صحية أولية وطوارئ',
            subtitle:
                'تطعيمات الأطفال الدورية • متابعة الحوامل • صرف الألبان والأدوية الأساسية',
          ),
          const SizedBox(height: 12),
        ] else if (f.id == 'post_office') ...[
          _HighlightBanner(
            color: color,
            icon: Icons.support_agent_rounded,
            title: 'الخط الساخن للبريد المصري: ${phone.isNotEmpty ? phone : "16789"}',
            subtitle:
                'صرف المعاشات وتكافل وكرامة • الحوالات الفورية • سداد الفواتير وشحن الكروت',
          ),
          const SizedBox(height: 12),
        ] else if (f.id == 'agricultural_coop') ...[
          _HighlightBanner(
            color: color,
            icon: Icons.credit_card_rounded,
            title: 'بوابة الفلاح والأسمدة المدعومة',
            subtitle:
                'توزيع حصص الأسمدة • كارت الفلاح الذكي • التقاوي المعتمدة والإرشاد الزراعي',
          ),
          const SizedBox(height: 12),
        ] else if (f.id == 'awqaf_office') ...[
          _HighlightBanner(
            color: color,
            icon: Icons.verified_user_rounded,
            title: 'الإشراف الدعوي ومكاتب التحفيظ',
            subtitle:
                'متابعة مساجد القرية والأئمة • قوافل الوعظ • اعتماد مكاتب تحفيظ القرآن',
          ),
          const SizedBox(height: 12),
        ],

        _SectionBox(
          title: 'نبذة عن ${f.title}',
          icon: f.icon,
          color: color,
          child: Text(desc, style: const TextStyle(fontSize: 13, height: 1.55)),
        ),
        const SizedBox(height: 12),
        _SectionBox(
          title: 'الخدمات والمهام الأساسية',
          icon: Icons.checklist_rounded,
          color: color,
          child: Column(
            children: f.services
                .map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_circle_rounded,
                              size: 17, color: color),
                          const SizedBox(width: 8),
                          Expanded(
                            child:
                                Text(s, style: const TextStyle(fontSize: 12.5)),
                          ),
                        ],
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        _SectionBox(
          title: 'مواعيد العمل والتواصل',
          icon: Icons.contact_phone_outlined,
          color: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailLine(
                  icon: Icons.schedule_rounded, label: 'المواعيد', value: hours),
              _DetailLine(
                  icon: Icons.location_on_outlined,
                  label: 'الموقع',
                  value: location),
              if (phone.isNotEmpty) ...[
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: color),
                        onPressed: () => launchContactUrl(
                          'tel:$phone',
                          unavailable: 'لا يوجد تطبيق اتصال متاح',
                          failed: 'تعذر بدء المكالمة',
                        ),
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: Text('اتصال: $phone'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: 'نسخ الرقم',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: phone));
                        AppHelpers.showToast('تم نسخ الرقم');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMosquesDirectoryTab({
    required ThemeData theme,
    required Color color,
    required List<VillageInstitution> records,
    required String desc,
    required String location,
    required String hours,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (_isAdmin) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => _openRecordSheet(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة مسجد في دليل القرية'),
          ),
          const SizedBox(height: 10),
        ],
        if (records.isEmpty)
          _EmptyRecordsCard(
            color: color,
            icon: Icons.mosque_rounded,
            message:
                'يمكن لإدارة القرية إضافة مساجد القرية وأسماء الأئمة وحلقات التحفيظ لتظهر هنا.',
          )
        else
          ...records.map((r) => _RecordTile(
                record: r,
                color: color,
                icon: Icons.mosque_rounded,
                isAdmin: _isAdmin,
                onEdit: () => _openRecordSheet(context, editing: r),
                onDelete: () =>
                    _contentService?.deleteDoc('village_institutions', r.id),
              )),
      ],
    );
  }

  Widget _buildRecordsTab({
    required ThemeData theme,
    required Color color,
    required List<VillageInstitution> records,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (_isAdmin) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => _openRecordSheet(context),
            icon: const Icon(Icons.add_rounded),
            label: Text('إضافة سجل جديد في ${widget.facility.title}'),
          ),
          const SizedBox(height: 10),
        ],
        if (records.isEmpty)
          _EmptyRecordsCard(
            color: color,
            icon: widget.facility.icon,
            message: 'لا توجد سجلات مضافة حالياً في ${widget.facility.title}.',
          )
        else
          ...records.map((r) => _RecordTile(
                record: r,
                color: color,
                icon: widget.facility.icon,
                isAdmin: _isAdmin,
                onEdit: () => _openRecordSheet(context, editing: r),
                onDelete: () =>
                    _contentService?.deleteDoc('village_institutions', r.id),
              )),
      ],
    );
  }

  Future<void> _openRecordSheet(BuildContext context,
      {VillageInstitution? editing}) async {
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final supCtrl = TextEditingController(text: editing?.supervisor ?? '');
    final phoneCtrl = TextEditingController(text: editing?.phone ?? '');
    final hoursCtrl = TextEditingController(text: editing?.workingHours ?? '');
    final locCtrl = TextEditingController(text: editing?.location ?? '');
    final descCtrl = TextEditingController(text: editing?.description ?? '');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                editing == null
                    ? 'إضافة سجل في ${widget.facility.title}'
                    : 'تعديل ${editing.name}',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'الاسم / العنوان *',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: supCtrl,
                decoration: const InputDecoration(
                    labelText: 'المسؤول / الإمام / الطبيب',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'رقم الهاتف', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: hoursCtrl,
                decoration: const InputDecoration(
                    labelText: 'المواعيد', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(
                    labelText: 'المكان', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'تفاصيل إضافية', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: widget.facility.color),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await _contentService?.saveInstitution(
                    VillageInstitution(
                      id: editing?.id ?? '',
                      name: nameCtrl.text.trim(),
                      type: widget.facility.typeKey,
                      supervisor: supCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      workingHours: hoursCtrl.text.trim(),
                      location: locCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                    ),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightBanner extends StatelessWidget {
  const _HighlightBanner({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: const TextStyle(fontSize: 11.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionBox extends StatelessWidget {
  const _SectionBox({
    required this.title,
    required this.icon,
    required this.color,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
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
              Text(
                title,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w900, color: color),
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

class _DetailLine extends StatelessWidget {
  const _DetailLine({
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
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: Colors.grey),
          const SizedBox(width: 8),
          Text('$label: ',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12.5))),
        ],
      ),
    );
  }
}

class _EmptyRecordsCard extends StatelessWidget {
  const _EmptyRecordsCard({
    required this.color,
    required this.icon,
    required this.message,
  });

  final Color color;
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
          Icon(icon, size: 42, color: color.withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.record,
    required this.color,
    required this.icon,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  final VillageInstitution record;
  final Color color;
  final IconData icon;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  record.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 14),
                ),
              ),
              if (isAdmin) ...[
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: onEdit,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      size: 18, color: Colors.red),
                  onPressed: onDelete,
                ),
              ],
            ],
          ),
          if (record.supervisor.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('المسؤول: ${record.supervisor}',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700)),
          ],
          if (record.workingHours.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('المواعيد: ${record.workingHours}',
                style: const TextStyle(fontSize: 12)),
          ],
          if (record.location.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('المكان: ${record.location}',
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
          if (record.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(record.description, style: const TextStyle(fontSize: 12.5)),
          ],
          if (record.phone.isNotEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => launchContactUrl(
                'tel:${record.phone}',
                unavailable: 'لا يوجد تطبيق اتصال متاح',
                failed: 'تعذر بدء المكالمة',
              ),
              icon: const Icon(Icons.call_rounded, size: 16),
              label: Text('اتصال: ${record.phone}'),
            ),
          ],
        ],
      ),
    );
  }
}
