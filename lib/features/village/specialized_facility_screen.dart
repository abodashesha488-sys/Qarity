import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/contact_links.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/launch_link.dart';
import '../../models/data_models.dart';
import '../../models/institution_archive_model.dart';
import '../../models/institution_honor_model.dart';
import '../../models/village_content_models.dart';
import '../../services/institution_archive_service.dart';
import '../../services/institution_educational_service.dart';
import '../../services/share_service.dart';
import '../../services/user_service.dart';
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
    this.archiveService,
    this.educationalService,
    this.firestoreOverride,
    this.isAdminOverride,
  });

  final FacilityInfo facility;
  final VillageContentService? contentService;
  final InstitutionArchiveService? archiveService;
  final InstitutionEducationalService? educationalService;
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
  late final InstitutionArchiveService? _archiveService = _initArchiveService();
  late final InstitutionEducationalService? _eduService = _initEduService();
  late final TabController _tabController =
      TabController(length: 3, vsync: this);
  bool _isAdmin = false;
  String _archiveFilter = 'all';
  String _inquiryType = 'استفسار';
  final TextEditingController _inquiryMsgCtrl = TextEditingController();
  bool _sendingInquiry = false;

  InstitutionArchiveService? _initArchiveService() {
    if (widget.archiveService != null) return widget.archiveService;
    if (widget.firestoreOverride != null) {
      return InstitutionArchiveService(firestore: widget.firestoreOverride);
    }
    try {
      if (Firebase.apps.isNotEmpty) return InstitutionArchiveService();
    } catch (_) {}
    return null;
  }

  InstitutionEducationalService? _initEduService() {
    if (widget.educationalService != null) return widget.educationalService;
    if (widget.firestoreOverride != null) {
      return InstitutionEducationalService(firestore: widget.firestoreOverride);
    }
    try {
      if (Firebase.apps.isNotEmpty) return InstitutionEducationalService();
    } catch (_) {}
    return null;
  }

  String? get _currentUid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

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
    _inquiryMsgCtrl.dispose();
    super.dispose();
  }

  String get _directorTitle => switch (widget.facility.id) {
        'health_unit' => 'مدير الوحدة الصحية',
        'post_office' => 'مدير مكتب البريد',
        'agricultural_coop' => 'مدير الجمعية الزراعية',
        'mosques' => 'المسؤول عن المساجد',
        'awqaf_office' => 'مدير مكتب الأوقاف',
        _ => 'مدير المنشأة',
      };

  String get _deputyTitle => switch (widget.facility.id) {
        'health_unit' => 'رئيسة التمريض / الوكيل',
        'post_office' => 'مسؤول المعاشات والشبابيك',
        'agricultural_coop' => 'رئيس مجلس الإدارة',
        'mosques' => 'منسق حلقات التحفيظ',
        'awqaf_office' => 'المفتش والمنسق الدعوي',
        _ => 'الوكيل / النائب',
      };

  String get _staffTitle => switch (widget.facility.id) {
        'health_unit' => 'الأطباء وهيئة التمريض',
        'post_office' => 'فريق العمل بالمكتب',
        'agricultural_coop' => 'المهندسون والمشرفون الزراعيون',
        'mosques' => 'الأئمة والمحفظون',
        'awqaf_office' => 'الوعاظ والدعاة',
        _ => 'فريق العمل',
      };

  String get _thirdTabLabel => switch (widget.facility.id) {
        'health_unit' => 'القوافل والمبادرات 🩺',
        'post_office' => 'إعلانات المكتب 📢',
        'agricultural_coop' => 'إرشادات وتوزيعات 🌾',
        'mosques' => 'الفعاليات والتحفيظ 📖',
        'awqaf_office' => 'الدروس والمنشورات 🕌',
        _ => 'الأرشيف 📸',
      };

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
          if (_isAdmin) ...[
            IconButton(
              tooltip: 'تعديل بيانات وإدارة ${f.title}',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => _openMetaEditSheet(context),
            ),
            IconButton(
              tooltip: 'إضافة سجل / فرع',
              icon: const Icon(Icons.add_circle_outline_rounded),
              onPressed: () => _openRecordSheet(context),
            ),
          ],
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
          final directorName = (meta?['directorName'] as String? ?? '').trim();
          final directorPhone =
              (meta?['directorPhone'] as String? ?? '').trim();
          final directorImage =
              (meta?['directorImageUrl'] as String? ?? '').trim();
          final deputyName = (meta?['deputyName'] as String? ?? '').trim();
          final deputyPhone = (meta?['deputyPhone'] as String? ?? '').trim();
          final rawStaff = meta?['staffMembers'] as List<dynamic>? ?? const [];
          final staffMembers = rawStaff
              .whereType<Map<String, dynamic>>()
              .map(EducationalStaffMember.fromJson)
              .where((m) => m.name.isNotEmpty)
              .toList();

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
                      isScrollable: true,
                      tabAlignment: TabAlignment.center,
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
                        fontSize: 12,
                      ),
                      tabs: [
                        Tab(text: _firstTabLabel),
                        Tab(
                          text: f.id == 'mosques'
                              ? _secondTabLabel
                              : '$_secondTabLabel (${records.length})',
                        ),
                        Tab(text: _thirdTabLabel),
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
                                directorName: directorName,
                                directorPhone: directorPhone,
                                directorImage: directorImage,
                                deputyName: deputyName,
                                deputyPhone: deputyPhone,
                                staffMembers: staffMembers,
                              ),
                        f.id == 'mosques'
                            ? _buildOverviewTab(
                                theme: theme,
                                color: color,
                                desc: desc,
                                hours: hours,
                                location: location,
                                phone: phone,
                                directorName: directorName,
                                directorPhone: directorPhone,
                                directorImage: directorImage,
                                deputyName: deputyName,
                                deputyPhone: deputyPhone,
                                staffMembers: staffMembers,
                              )
                            : _buildRecordsTab(
                                theme: theme,
                                color: color,
                                records: records,
                              ),
                        _buildFacilityArchiveTab(theme: theme, color: color),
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
    return GestureDetector(
      onTap: coverImage.isNotEmpty
          ? () => _showFullScreenImage(context, coverImage, title: f.title)
          : null,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        height: 155,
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
                    if (_isAdmin)
                      IconButton.filledTonal(
                        tooltip: 'تغيير صورة الغلاف',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.45),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _updateFacilityCover(coverImage),
                        icon: const Icon(Icons.add_a_photo_rounded, size: 18),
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
    String directorName = '',
    String directorPhone = '',
    String directorImage = '',
    String deputyName = '',
    String deputyPhone = '',
    List<EducationalStaffMember> staffMembers = const [],
  }) {
    final f = widget.facility;
    final uid = _currentUid;
    final facilityInquiryId = 'facility_${f.id}';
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

        if (directorName.isNotEmpty ||
            deputyName.isNotEmpty ||
            staffMembers.isNotEmpty) ...[
          _SectionBox(
            title: 'الإدارة وفريق العمل',
            icon: Icons.admin_panel_settings_outlined,
            color: color,
            child: Column(
              children: [
                if (directorName.isNotEmpty)
                  Row(
                    children: [
                      GestureDetector(
                        onTap: directorImage.isNotEmpty
                            ? () => _showFullScreenImage(
                                  context,
                                  directorImage,
                                  title: '$_directorTitle: $directorName',
                                )
                            : null,
                        child: CircleAvatar(
                          radius: 26,
                          backgroundColor: color.withValues(alpha: 0.14),
                          backgroundImage: directorImage.isNotEmpty
                              ? CachedNetworkImageProvider(directorImage)
                              : null,
                          child: directorImage.isEmpty
                              ? Icon(Icons.person_rounded,
                                  size: 26, color: color)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _directorTitle,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                            Text(
                              directorName,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w900),
                            ),
                            if (directorPhone.isNotEmpty)
                              Text(
                                directorPhone,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: theme.colorScheme.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                      if (directorPhone.isNotEmpty) ...[
                        IconButton.outlined(
                          tooltip: 'اتصال',
                          onPressed: () => launchContactUrl(
                            'tel:$directorPhone',
                            unavailable: 'لا يوجد تطبيق اتصال متاح',
                            failed: 'تعذر بدء المكالمة',
                          ),
                          icon: const Icon(Icons.call_rounded, size: 17),
                        ),
                        const SizedBox(width: 4),
                        IconButton.filledTonal(
                          tooltip: 'واتساب',
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFDCFCE7),
                            foregroundColor: const Color(0xFF15803D),
                          ),
                          onPressed: () =>
                              _openWhatsApp(directorPhone, _directorTitle),
                          icon: const Icon(Icons.chat_rounded, size: 17),
                        ),
                      ],
                    ],
                  ),
                if (deputyName.isNotEmpty) ...[
                  if (directorName.isNotEmpty) const Divider(height: 16),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: color.withValues(alpha: 0.1),
                        child: Icon(Icons.badge_outlined,
                            size: 19, color: color),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _deputyTitle,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: color),
                            ),
                            Text(
                              deputyName,
                              style: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w800),
                            ),
                            if (deputyPhone.isNotEmpty)
                              Text(
                                deputyPhone,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: theme.colorScheme.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                      if (deputyPhone.isNotEmpty) ...[
                        IconButton.outlined(
                          tooltip: 'اتصال',
                          onPressed: () => launchContactUrl(
                            'tel:$deputyPhone',
                            unavailable: 'لا يوجد تطبيق اتصال متاح',
                            failed: 'تعذر بدء المكالمة',
                          ),
                          icon: const Icon(Icons.call_rounded, size: 17),
                        ),
                        const SizedBox(width: 4),
                        IconButton.filledTonal(
                          tooltip: 'واتساب',
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFDCFCE7),
                            foregroundColor: const Color(0xFF15803D),
                          ),
                          onPressed: () =>
                              _openWhatsApp(deputyPhone, _deputyTitle),
                          icon: const Icon(Icons.chat_rounded, size: 17),
                        ),
                      ],
                    ],
                  ),
                ],
                if (staffMembers.isNotEmpty) ...[
                  const Divider(height: 16),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      _staffTitle,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: color),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...staffMembers.map((m) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 17,
                              backgroundColor: color.withValues(alpha: 0.1),
                              child: Icon(Icons.person_outline_rounded,
                                  size: 17, color: color),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5)),
                                  Text(
                                    [
                                      if (m.roleTitle.isNotEmpty) m.roleTitle,
                                      if (m.subject.isNotEmpty) m.subject,
                                    ].join(' • '),
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: theme
                                            .colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            if (m.phone.isNotEmpty) ...[
                              IconButton(
                                icon: Icon(Icons.call_rounded,
                                    size: 17, color: color),
                                onPressed: () => launchContactUrl(
                                  'tel:${m.phone}',
                                  unavailable: 'لا يوجد تطبيق اتصال متاح',
                                  failed: 'تعذر بدء المكالمة',
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chat_rounded,
                                    size: 17, color: Color(0xFF15803D)),
                                onPressed: () => _openWhatsApp(m.phone, m.name),
                              ),
                            ],
                          ],
                        ),
                      )),
                ],
              ],
            ),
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
                    if (egyptianWhatsAppUrl(phone) != null) ...[
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'واتساب',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFDCFCE7),
                          foregroundColor: const Color(0xFF15803D),
                        ),
                        onPressed: () => _openWhatsApp(phone, f.title),
                        icon: const Icon(Icons.chat_rounded, size: 18),
                      ),
                    ],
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
        const SizedBox(height: 12),
        _SectionBox(
          title: 'تواصل مع إدارة ${f.title} داخل التطبيق',
          icon: Icons.mark_chat_unread_outlined,
          color: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                children: ['استفسار', 'شكوى', 'طلب'].map((t) {
                  return ChoiceChip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    selected: _inquiryType == t,
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _inquiryType = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _inquiryMsgCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'اكتب $_inquiryType موجهاً إلى إدارة ${f.title}...',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: _sendingInquiry
                    ? null
                    : () => _submitFacilityInquiry(facilityInquiryId),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(_sendingInquiry
                    ? 'جاري الإرسال...'
                    : 'إرسال لإدارة ${f.title}'),
              ),
              if (_eduService != null && (_isAdmin || uid != null)) ...[
                const Divider(height: 20),
                Text(
                  _isAdmin
                      ? 'الرسائل الواردة لإدارة ${f.title}'
                      : 'رسائلي وردود الإدارة',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<InstitutionInquiryItem>>(
                  stream: _isAdmin
                      ? _eduService.watchAllInquiries(facilityInquiryId)
                      : _eduService.watchMyInquiries(facilityInquiryId, uid!),
                  builder: (context, snap) {
                    final list = snap.data ?? const <InstitutionInquiryItem>[];
                    if (list.isEmpty) {
                      return Text(
                        _isAdmin
                            ? 'لا توجد رسائل واردة حالياً.'
                            : 'لم ترسل أي رسالة لهذه المنشأة بعد.',
                        style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant),
                      );
                    }
                    return Column(
                      children: list.map((inq) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: color.withValues(alpha: 0.2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _StatusTag(
                                      label: inq.inquiryType, color: color),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      inq.userName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12),
                                    ),
                                  ),
                                  _StatusTag(
                                    label: inq.isReplied
                                        ? 'تم الرد ✅'
                                        : 'قيد المراجعة',
                                    color: inq.isReplied
                                        ? Colors.green.shade700
                                        : Colors.orange.shade800,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(inq.message,
                                  style: const TextStyle(fontSize: 12.5)),
                              if (inq.reply.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.09),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'رد الإدارة: ${inq.reply}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.green.shade800,
                                    ),
                                  ),
                                ),
                              ],
                              if (_isAdmin)
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton.icon(
                                    onPressed: () => _openReplyDialog(inq),
                                    icon: const Icon(Icons.reply_rounded,
                                        size: 16),
                                    label: Text(inq.isReplied
                                        ? 'تعديل الرد'
                                        : 'رد على المرسل'),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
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

  Widget _buildFacilityArchiveTab({
    required ThemeData theme,
    required Color color,
  }) {
    final svc = _archiveService;
    if (svc == null) {
      return const Center(child: Text('الأرشيف غير متاح حالياً'));
    }
    return StreamBuilder<List<InstitutionArchiveItem>>(
      stream: svc.watchByFacilityType(widget.facility.typeKey),
      builder: (context, snap) {
        final all = snap.data ?? const <InstitutionArchiveItem>[];
        final filtered = _archiveFilter == 'all'
            ? all
            : all.where((a) => a.category.code == _archiveFilter).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            if (_isAdmin) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: theme.colorScheme.surface,
                    shape: const RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    builder: (_) => _FacilityArchiveUploadSheet(
                      facility: widget.facility,
                      archiveService: svc,
                    ),
                  );
                },
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: Text('إضافة صورة / منشور في $_thirdTabLabel'),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ChoiceChip(
                    label: const Text('الكل', style: TextStyle(fontSize: 12)),
                    selected: _archiveFilter == 'all',
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _archiveFilter = 'all'),
                  ),
                  const SizedBox(width: 6),
                  ...InstitutionArchiveCategory.values.map((cat) {
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(cat.labelArabic,
                            style: const TextStyle(fontSize: 12)),
                        selected: _archiveFilter == cat.code,
                        selectedColor: color.withValues(alpha: 0.16),
                        onSelected: (_) =>
                            setState(() => _archiveFilter = cat.code),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              _EmptyRecordsCard(
                color: color,
                icon: Icons.photo_library_outlined,
                message: 'لا توجد صور أو فعاليات مضافة في ${widget.facility.title} بعد',
              )
            else
              ...filtered.map((item) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: color.withValues(alpha: 0.25)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.imageUrl.isNotEmpty)
                          GestureDetector(
                            onTap: () => _showFullScreenImage(
                              context,
                              item.imageUrl,
                              title: item.title,
                            ),
                            child: CachedNetworkImage(
                              imageUrl: item.imageUrl,
                              height: 190,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _StatusTag(
                                    label: item.category.labelArabic,
                                    color: color,
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'مشاركة',
                                    icon: Icon(Icons.share_rounded,
                                        size: 18, color: color),
                                    onPressed: () {
                                      ShareService.shareContent(
                                        title:
                                            '${item.title} — ${widget.facility.title}',
                                        body: item.description,
                                        imageUrls: item.imageUrl.isNotEmpty
                                            ? [item.imageUrl]
                                            : const [],
                                      );
                                    },
                                  ),
                                  if (_isAdmin)
                                    IconButton(
                                      tooltip: 'حذف',
                                      icon: const Icon(Icons.delete_outline,
                                          size: 18, color: Colors.red),
                                      onPressed: () =>
                                          svc.deleteArchiveItem(item.id),
                                    ),
                                ],
                              ),
                              Text(item.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14)),
                              if (item.eventDate.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text('التاريخ: ${item.eventDate}',
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.grey)),
                              ],
                              if (item.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(item.description,
                                    style: const TextStyle(
                                        fontSize: 12.5, height: 1.45)),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  )),
          ],
        );
      },
    );
  }

  Future<void> _openWhatsApp(String phone, String label) async {
    final url = egyptianWhatsAppUrl(phone);
    if (url == null) {
      AppHelpers.showToast('رقم واتساب $label غير صالح');
      return;
    }
    await launchContactUrl(
      url,
      unavailable: 'تعذر فتح تطبيق واتساب',
      failed: 'تعذر بدء محادثة واتساب',
    );
  }

  Future<void> _updateFacilityCover(String currentUrl) async {
    final url = await pickAndUploadImage(context, current: currentUrl);
    if (url == null || url.isEmpty || url == currentUrl) return;
    await _db
        ?.collection('village_institutions')
        .doc('facility_meta_${widget.facility.id}')
        .set({'imageUrl': url}, SetOptions(merge: true));
    if (mounted) {
      AppHelpers.showToast('تم تحديث صورة الغلاف بنجاح ✅');
    }
  }

  Future<void> _submitFacilityInquiry(String facilityInquiryId) async {
    final msg = _inquiryMsgCtrl.text.trim();
    if (msg.isEmpty) {
      AppHelpers.showToast('يرجى كتابة نص الرسالة أولاً');
      return;
    }
    final uid = _currentUid;
    if (uid == null) {
      AppHelpers.showToast('يرجى تسجيل الدخول أولاً للتواصل مع الإدارة');
      return;
    }
    setState(() => _sendingInquiry = true);
    try {
      UserModel? profile;
      try {
        profile = await UserService().getCurrentUser();
      } catch (_) {}
      await _eduService?.submitInquiry(
        InstitutionInquiryItem(
          institutionId: facilityInquiryId,
          institutionName: widget.facility.title,
          facilityType: widget.facility.typeKey,
          userId: uid,
          userName: (profile?.name.trim().isNotEmpty == true)
              ? profile!.name.trim()
              : 'أحد أهالي القرية',
          userPhone: profile?.phone ?? '',
          inquiryType: _inquiryType,
          message: msg,
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) {
        _inquiryMsgCtrl.clear();
        AppHelpers.showToast(
            'تم إرسال رسالتك إلى إدارة ${widget.facility.title} بنجاح ✅');
      }
    } finally {
      if (mounted) setState(() => _sendingInquiry = false);
    }
  }

  Future<void> _openReplyDialog(InstitutionInquiryItem inquiry) async {
    final ctrl = TextEditingController(text: inquiry.reply);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('الرد على ${inquiry.userName}'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'اكتب رد الإدارة هنا...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('إرسال الرد'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null || result.isEmpty) return;
    await _eduService?.replyToInquiry(
      inquiry: inquiry,
      replyText: result,
      repliedByUid: _currentUid ?? 'admin',
    );
    if (mounted) {
      AppHelpers.showToast('تم إرسال الرد وإشعار المرسل ✅');
    }
  }

  Future<void> _openMetaEditSheet(BuildContext context) async {
    final db = _db;
    if (db == null) return;
    final docRef = db
        .collection('village_institutions')
        .doc('facility_meta_${widget.facility.id}');
    final snap = await docRef.get();
    final meta = snap.data() ?? const <String, dynamic>{};
    if (!context.mounted) return;

    final descCtrl = TextEditingController(
        text: (meta['description'] as String? ?? '').isNotEmpty
            ? meta['description'] as String
            : widget.facility.description);
    final hoursCtrl = TextEditingController(
        text: (meta['workingHours'] as String? ?? '').isNotEmpty
            ? meta['workingHours'] as String
            : widget.facility.workingHours);
    final locCtrl = TextEditingController(
        text: (meta['location'] as String? ?? '').isNotEmpty
            ? meta['location'] as String
            : widget.facility.location);
    final phoneCtrl = TextEditingController(
        text: (meta['phone'] as String? ?? '').isNotEmpty
            ? meta['phone'] as String
            : widget.facility.phone);
    final dirNameCtrl =
        TextEditingController(text: meta['directorName'] as String? ?? '');
    final dirPhoneCtrl =
        TextEditingController(text: meta['directorPhone'] as String? ?? '');
    var dirImageUrl = meta['directorImageUrl'] as String? ?? '';
    final depNameCtrl =
        TextEditingController(text: meta['deputyName'] as String? ?? '');
    final depPhoneCtrl =
        TextEditingController(text: meta['deputyPhone'] as String? ?? '');
    final staffList = (meta['staffMembers'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(EducationalStaffMember.fromJson)
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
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
                  'تعديل بيانات وإدارة ${widget.facility.title}',
                  style: const TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final url =
                        await pickAndUploadImage(ctx, current: dirImageUrl);
                    if (url != null && url.isNotEmpty) {
                      setSheetState(() => dirImageUrl = url);
                    }
                  },
                  icon: const Icon(Icons.person_pin_outlined, size: 18),
                  label: Text(dirImageUrl.isNotEmpty
                      ? 'صورة $_directorTitle ✅'
                      : 'صورة $_directorTitle'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: dirNameCtrl,
                        decoration: InputDecoration(
                            labelText: 'اسم $_directorTitle',
                            border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: dirPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                            labelText: 'هاتف $_directorTitle',
                            border: const OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: depNameCtrl,
                        decoration: InputDecoration(
                            labelText: 'اسم $_deputyTitle',
                            border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: depPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                            labelText: 'هاتف $_deputyTitle',
                            border: const OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'هاتف المنشأة العام',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hoursCtrl,
                  decoration: const InputDecoration(
                      labelText: 'مواعيد العمل', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                      labelText: 'الموقع', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'نبذة عن المنشأة',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text('$_staffTitle (${staffList.length})',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final n = TextEditingController();
                        final r = TextEditingController();
                        final s = TextEditingController();
                        final p = TextEditingController();
                        final ok = await showDialog<bool>(
                          context: ctx,
                          builder: (dCtx) => AlertDialog(
                            title: Text('إضافة عضو في $_staffTitle'),
                            content: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextField(
                                      controller: n,
                                      decoration: const InputDecoration(
                                          labelText: 'الاسم *',
                                          border: OutlineInputBorder())),
                                  const SizedBox(height: 8),
                                  TextField(
                                      controller: r,
                                      decoration: const InputDecoration(
                                          labelText: 'الصفة',
                                          border: OutlineInputBorder())),
                                  const SizedBox(height: 8),
                                  TextField(
                                      controller: s,
                                      decoration: const InputDecoration(
                                          labelText: 'التخصص',
                                          border: OutlineInputBorder())),
                                  const SizedBox(height: 8),
                                  TextField(
                                      controller: p,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                          labelText: 'الهاتف',
                                          border: OutlineInputBorder())),
                                ],
                              ),
                            ),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(dCtx, false),
                                  child: const Text('إلغاء')),
                              FilledButton(
                                  onPressed: () => Navigator.pop(dCtx, true),
                                  child: const Text('إضافة')),
                            ],
                          ),
                        );
                        if (ok == true && n.text.trim().isNotEmpty) {
                          setSheetState(() {
                            staffList.add(EducationalStaffMember(
                              name: n.text.trim(),
                              roleTitle: r.text.trim(),
                              subject: s.text.trim(),
                              phone: p.text.trim(),
                            ));
                          });
                        }
                        n.dispose();
                        r.dispose();
                        s.dispose();
                        p.dispose();
                      },
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                      label: const Text('إضافة'),
                    ),
                  ],
                ),
                ...staffList.asMap().entries.map((e) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(e.value.name,
                          style: const TextStyle(fontSize: 12.5)),
                      subtitle: Text(
                          [e.value.roleTitle, e.value.subject, e.value.phone]
                              .where((x) => x.isNotEmpty)
                              .join(' • '),
                          style: const TextStyle(fontSize: 11)),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.red),
                        onPressed: () =>
                            setSheetState(() => staffList.removeAt(e.key)),
                      ),
                    )),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: widget.facility.color),
                  onPressed: () async {
                    await docRef.set({
                      'description': descCtrl.text.trim(),
                      'workingHours': hoursCtrl.text.trim(),
                      'location': locCtrl.text.trim(),
                      'phone': phoneCtrl.text.trim(),
                      'directorName': dirNameCtrl.text.trim(),
                      'directorPhone': dirPhoneCtrl.text.trim(),
                      'directorImageUrl': dirImageUrl,
                      'deputyName': depNameCtrl.text.trim(),
                      'deputyPhone': depPhoneCtrl.text.trim(),
                      'staffMembers':
                          staffList.map((m) => m.toJson()).toList(),
                    }, SetOptions(merge: true));
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('حفظ التعديلات'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    descCtrl.dispose();
    hoursCtrl.dispose();
    locCtrl.dispose();
    phoneCtrl.dispose();
    dirNameCtrl.dispose();
    dirPhoneCtrl.dispose();
    depNameCtrl.dispose();
    depPhoneCtrl.dispose();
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
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => launchContactUrl(
                    'tel:${record.phone}',
                    unavailable: 'لا يوجد تطبيق اتصال متاح',
                    failed: 'تعذر بدء المكالمة',
                  ),
                  icon: const Icon(Icons.call_rounded, size: 16),
                  label: Text('اتصال: ${record.phone}'),
                ),
                if (egyptianWhatsAppUrl(record.phone) != null) ...[
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'واتساب',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFDCFCE7),
                      foregroundColor: const Color(0xFF15803D),
                    ),
                    onPressed: () {
                      final url = egyptianWhatsAppUrl(record.phone);
                      if (url != null) {
                        launchContactUrl(
                          url,
                          unavailable: 'تعذر فتح واتساب',
                          failed: 'تعذر بدء محادثة واتساب',
                        );
                      }
                    },
                    icon: const Icon(Icons.chat_rounded, size: 17),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}

class _FacilityArchiveUploadSheet extends StatefulWidget {
  const _FacilityArchiveUploadSheet({
    required this.facility,
    required this.archiveService,
  });

  final FacilityInfo facility;
  final InstitutionArchiveService archiveService;

  @override
  State<_FacilityArchiveUploadSheet> createState() =>
      _FacilityArchiveUploadSheetState();
}

class _FacilityArchiveUploadSheetState
    extends State<_FacilityArchiveUploadSheet> {
  InstitutionArchiveCategory _category = InstitutionArchiveCategory.event;
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _dateCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  String _imageUrl = '';
  bool _uploading = false;
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _dateCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _uploading = true);
    try {
      final url = await pickAndUploadImage(context, current: _imageUrl);
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _imageUrl = url);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      AppHelpers.showToast('يرجى كتابة العنوان أولاً');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.archiveService.addArchiveItem(
        InstitutionArchiveItem(
          institutionId: 'facility_${widget.facility.id}',
          institutionName: widget.facility.title,
          facilityType: widget.facility.typeKey,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          imageUrl: _imageUrl,
          category: _category,
          eventDate: _dateCtrl.text.trim(),
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'إضافة في أرشيف ${widget.facility.title}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _uploading ? null : _pickImage,
              icon: const Icon(Icons.add_a_photo_rounded, size: 18),
              label: Text(_uploading
                  ? 'جاري رفع الصورة...'
                  : (_imageUrl.isNotEmpty ? 'تم اختيار الصورة ✅' : 'اختيار صورة')),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: InstitutionArchiveCategory.values.map((c) {
                return ChoiceChip(
                  label: Text(c.labelArabic, style: const TextStyle(fontSize: 12)),
                  selected: _category == c,
                  selectedColor: widget.facility.color.withValues(alpha: 0.16),
                  onSelected: (_) => setState(() => _category = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'العنوان *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _dateCtrl,
              decoration: const InputDecoration(
                labelText: 'التاريخ (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'التفاصيل',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: widget.facility.color),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'جاري الحفظ...' : 'نشر'),
            ),
          ],
        ),
      ),
    );
  }
}

void _showFullScreenImage(BuildContext context, String imageUrl,
    {String? title}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          InteractiveViewer(
            maxScale: 4.0,
            child: Center(
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                errorWidget: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 48,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  if (title != null && title.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
