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
import '../../widgets/full_fit_image.dart';
import '../../widgets/qurity_app_bar.dart';
import 'facility_ui_components.dart';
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
  late final TabController _tabController = TabController(
      length: widget.facility.id == 'agricultural_coop' ? 2 : 3, vsync: this);
  bool _isAdmin = false;
  String _archiveFilter = 'all';
  String _healthFilter = 'الكل';
  String _awqafFilter = 'الكل';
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
        'agricultural_coop' => 'رئيس مجلس الإدارة',
        'mosques' => 'المسؤول عن المساجد',
        'awqaf_office' => 'مدير مكتب الأوقاف',
        _ => 'مدير المنشأة',
      };

  String get _deputyTitle => switch (widget.facility.id) {
        'health_unit' => 'رئيسة التمريض / الوكيل',
        'post_office' => 'مسؤول المعاشات والشبابيك',
        'agricultural_coop' => 'نائب رئيس مجلس الإدارة',
        'mosques' => 'منسق حلقات التحفيظ',
        'awqaf_office' => 'المفتش والمنسق الدعوي',
        _ => 'الوكيل / النائب',
      };

  String get _staffTitle => switch (widget.facility.id) {
        'health_unit' => 'الأطباء وهيئة التمريض',
        'post_office' => 'فريق العمل بالمكتب',
        'agricultural_coop' => 'أعضاء مجلس الإدارة',
        'mosques' => 'الأئمة والمحفظون',
        'awqaf_office' => 'الوعاظ والدعاة',
        _ => 'فريق العمل',
      };

  String get _thirdTabLabel => switch (widget.facility.id) {
        'health_unit' => 'القوافل والأرشيف',
        'post_office' => 'إعلانات المكتب',
        'agricultural_coop' => 'المخزن',
        'mosques' => 'الأرشيف',
        'awqaf_office' => 'الدروس والمنشورات',
        _ => 'الأرشيف',
      };

  String get _firstTabLabel => switch (widget.facility.id) {
        'health_unit' => 'عن الوحدة',
        'post_office' => 'الخدمات البريدية',
        'agricultural_coop' => 'مجلس الإدارة',
        'mosques' => 'مساجد القرية',
        'awqaf_office' => 'الإشراف والوعظ',
        _ => 'عن المنشأة',
      };

  String get _secondTabLabel => switch (widget.facility.id) {
        'health_unit' => 'الأقسام والأطباء',
        'post_office' => 'شبابيك المكتب',
        'agricultural_coop' => 'المخزن',
        'mosques' => 'الأرشيف',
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
          if (metaSnap.hasError) {
            return FacilityErrorState(onRetry: () => setState(() {}));
          }
          final meta = metaSnap.data?.data();
          final coverImage = (meta?['imageUrl'] as String? ?? '').trim();
          final iconImage = (meta?['iconImageUrl'] as String? ?? '').trim();
          final desc = (meta?['description'] as String? ?? '').trim().isNotEmpty
              ? (meta!['description'] as String).trim()
              : f.description;
          final hours =
              (meta?['workingHours'] as String? ?? '').trim().isNotEmpty
                  ? (meta!['workingHours'] as String).trim()
                  : f.workingHours;
          final location =
              (meta?['location'] as String? ?? '').trim().isNotEmpty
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
          final deputyImage = (meta?['deputyImageUrl'] as String? ?? '').trim();
          final rawStaff = meta?['staffMembers'] as List<dynamic>? ?? const [];
          final staffMembers = rawStaff
              .whereType<Map<String, dynamic>>()
              .map(EducationalStaffMember.fromJson)
              .where((m) => m.name.isNotEmpty)
              .toList();

          return StreamBuilder<List<VillageInstitution>>(
            stream: instStream,
            builder: (context, instSnap) {
              if (instSnap.hasError) {
                return FacilityErrorState(onRetry: () => setState(() {}));
              }
              final records = (instSnap.data ?? const <VillageInstitution>[])
                  .where((i) => i.type == f.typeKey)
                  .toList();

              return Column(
                children: [
                  _buildIdentityHero(
                    color: color,
                    coverImage: coverImage,
                    iconImage: iconImage,
                  ),
                  if (f.id == 'mosques')
                    Expanded(
                      child: _buildMosquesDirectoryTab(
                        theme: theme,
                        color: color,
                        records: records,
                      ),
                    )
                  else ...[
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
                        unselectedLabelColor:
                            theme.colorScheme.onSurfaceVariant,
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                        tabs: f.id == 'agricultural_coop'
                            ? [
                                Tab(text: _firstTabLabel),
                                Tab(text: 'المخزن (${records.length})'),
                              ]
                            : [
                                Tab(text: _firstTabLabel),
                                Tab(
                                    text:
                                        '$_secondTabLabel (${records.length})'),
                                Tab(text: _thirdTabLabel),
                              ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: f.id == 'agricultural_coop'
                            ? [
                                _buildOverviewTab(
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
                                  deputyImage: deputyImage,
                                  staffMembers: staffMembers,
                                ),
                                _buildRecordsTab(
                                  theme: theme,
                                  color: color,
                                  records: records,
                                ),
                              ]
                            : [
                                _buildOverviewTab(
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
                                  deputyImage: deputyImage,
                                  staffMembers: staffMembers,
                                ),
                                _buildRecordsTab(
                                  theme: theme,
                                  color: color,
                                  records: records,
                                ),
                                _buildFacilityArchiveTab(
                                    theme: theme, color: color),
                              ],
                      ),
                    ),
                  ],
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
    String iconImage = '',
  }) {
    final f = widget.facility;
    return FacilityHeroHeader(
      title: f.title,
      subtitle: f.subtitle,
      description: f.description,
      icon: f.icon,
      color: color,
      coverImageUrl: coverImage,
      iconImageUrl: iconImage,
      onCoverTap: coverImage.isEmpty
          ? null
          : () => _showFullScreenImage(context, coverImage, title: f.title),
      trailing: _isAdmin
          ? IconButton.filledTonal(
              tooltip: 'تغيير صورة الغلاف',
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: .45),
                foregroundColor: Colors.white,
              ),
              onPressed: () => _updateFacilityCover(coverImage),
              icon: const Icon(Icons.add_a_photo_rounded, size: 18),
            )
          : null,
      stats: [
        FacilityHeroStat(Icons.schedule_rounded, f.workingHours),
        FacilityHeroStat(Icons.location_on_outlined, f.location),
      ],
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
    String deputyImage = '',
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
            title:
                'الخط الساخن للبريد المصري: ${phone.isNotEmpty ? phone : "16789"}',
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
                      GestureDetector(
                        onTap: deputyImage.isNotEmpty
                            ? () => _showFullScreenImage(
                                  context,
                                  deputyImage,
                                  title: '$_deputyTitle: $deputyName',
                                )
                            : null,
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: color.withValues(alpha: 0.1),
                          backgroundImage: deputyImage.isNotEmpty
                              ? CachedNetworkImageProvider(deputyImage)
                              : null,
                          child: deputyImage.isEmpty
                              ? Icon(Icons.badge_outlined,
                                  size: 19, color: color)
                              : null,
                        ),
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
                            GestureDetector(
                              onTap: m.photoUrl.isNotEmpty
                                  ? () => _showFullScreenImage(
                                        context,
                                        m.photoUrl,
                                        title: m.name,
                                      )
                                  : null,
                              child: CircleAvatar(
                                radius: 19,
                                backgroundColor: color.withValues(alpha: 0.1),
                                backgroundImage: m.photoUrl.isNotEmpty
                                    ? CachedNetworkImageProvider(m.photoUrl)
                                    : null,
                                child: m.photoUrl.isEmpty
                                    ? Icon(Icons.person_outline_rounded,
                                        size: 17, color: color)
                                    : null,
                              ),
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
                                        color:
                                            theme.colorScheme.onSurfaceVariant),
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
                  icon: Icons.schedule_rounded,
                  label: 'المواعيد',
                  value: hours),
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
                            border:
                                Border.all(color: color.withValues(alpha: 0.2)),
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
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        if (_isAdmin) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => _openRecordSheet(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة مسجد'),
          ),
          const SizedBox(height: 12),
        ],
        if (records.isEmpty)
          _EmptyRecordsCard(
            color: color,
            icon: Icons.mosque_rounded,
            message: 'لا توجد مساجد مضافة حالياً.',
          )
        else
          ...records.map((r) => _MosqueCard(
                mosque: r,
                color: color,
                isAdmin: _isAdmin,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => _MosqueDetailScreen(
                        mosque: r,
                        facility: widget.facility,
                        isAdmin: _isAdmin,
                        contentService: _contentService,
                        archiveService: _archiveService,
                        onEdit: () => _openRecordSheet(context, editing: r),
                      ),
                    ),
                  );
                },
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
    final fid = widget.facility.id;
    final addLabel = switch (fid) {
      'agricultural_coop' => 'إضافة منتج / كيماوي للمخزن',
      'health_unit' => 'إضافة قسم طبي جديد',
      'post_office' => 'إضافة سجل / شباك جديد',
      _ => 'إضافة سجل جديد في ${widget.facility.title}',
    };
    final emptyMsg = switch (fid) {
      'agricultural_coop' =>
        'لا توجد منتجات أو كيماويات مسجلة في المخزن حالياً.',
      'health_unit' => 'لا توجد أقسام طبية مضافة حالياً.',
      _ => 'لا توجد سجلات مضافة حالياً في ${widget.facility.title}.',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (_isAdmin) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => _openRecordSheet(context),
            icon: const Icon(Icons.add_rounded),
            label: Text(addLabel),
          ),
          const SizedBox(height: 10),
        ],
        if (records.isEmpty)
          _EmptyRecordsCard(
            color: color,
            icon: widget.facility.icon,
            message: emptyMsg,
          )
        else if (fid == 'agricultural_coop')
          ...records.map((r) => _AgriWarehouseCard(
                item: r,
                color: color,
                isAdmin: _isAdmin,
                onEdit: () => _openRecordSheet(context, editing: r),
                onDelete: () =>
                    _contentService?.deleteDoc('village_institutions', r.id),
              ))
        else if (fid == 'health_unit')
          ...records.map((r) => _HealthDepartmentCard(
                department: r,
                color: color,
                isAdmin: _isAdmin,
                onAddDoctor: () => _openAddDoctorToDepartmentSheet(context, r),
                onRemoveDoctor: (idx) async {
                  final updated =
                      List<EducationalStaffMember>.from(r.facultyMembers)
                        ..removeAt(idx);
                  await _contentService
                      ?.saveInstitution(r.copyWith(facultyMembers: updated));
                },
                onEdit: () => _openRecordSheet(context, editing: r),
                onDelete: () =>
                    _contentService?.deleteDoc('village_institutions', r.id),
              ))
        else if (fid == 'post_office')
          ...records.map((r) => _PostOfficeRecordCard(
                record: r,
                color: color,
                isAdmin: _isAdmin,
                onEdit: () => _openRecordSheet(context, editing: r),
                onDelete: () =>
                    _contentService?.deleteDoc('village_institutions', r.id),
              ))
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
    final fid = widget.facility.id;
    return StreamBuilder<List<InstitutionArchiveItem>>(
      stream: svc.watchByFacilityType(widget.facility.typeKey),
      builder: (context, snap) {
        if (snap.hasError) {
          return FacilityErrorState(onRetry: () => setState(() {}));
        }
        final all = List<InstitutionArchiveItem>.from(
            snap.data ?? const <InstitutionArchiveItem>[]);

        if (fid == 'health_unit') {
          all.sort((a, b) {
            final da = a.eventDate.trim();
            final db = b.eventDate.trim();
            if (da.isNotEmpty && db.isNotEmpty) {
              final cmp = db.compareTo(da);
              if (cmp != 0) return cmp;
            } else if (da.isNotEmpty) {
              return -1;
            } else if (db.isNotEmpty) {
              return 1;
            }
            return (b.createdAt ?? DateTime(2000))
                .compareTo(a.createdAt ?? DateTime(2000));
          });
        } else {
          all.sort((a, b) => (b.createdAt ?? DateTime(2000))
              .compareTo(a.createdAt ?? DateTime(2000)));
        }

        final List<InstitutionArchiveItem> filtered;
        if (fid == 'health_unit') {
          filtered = _healthFilter == 'الكل'
              ? all
              : all.where((a) => a.itemType == _healthFilter).toList();
        } else if (fid == 'awqaf_office') {
          filtered = _awqafFilter == 'الكل'
              ? all
              : all.where((a) => a.itemType == _awqafFilter).toList();
        } else if (fid == 'post_office') {
          filtered = all;
        } else {
          filtered = _archiveFilter == 'all'
              ? all
              : all.where((a) => a.category.code == _archiveFilter).toList();
        }

        final addButtonText = switch (fid) {
          'health_unit' => 'إضافة قافلة / حملة / مبادرة / أرشيف',
          'post_office' => 'إضافة إعلان أو إجراء للمكتب',
          'awqaf_office' => 'إضافة درس أو منشور',
          _ => 'إضافة صورة / منشور في $_thirdTabLabel',
        };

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
                label: Text(addButtonText),
              ),
              const SizedBox(height: 10),
            ],
            if (fid == 'health_unit') ...[
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    'الكل',
                    'قافلة طبية',
                    'حملة طبية',
                    'مبادرة طبية',
                    'أرشيف الوحدة',
                  ].map((t) {
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(t, style: const TextStyle(fontSize: 12)),
                        selected: _healthFilter == t,
                        selectedColor: color.withValues(alpha: 0.16),
                        onSelected: (_) => setState(() => _healthFilter = t),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
            ] else if (fid == 'awqaf_office') ...[
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: ['الكل', 'درس', 'منشور'].map((t) {
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(t, style: const TextStyle(fontSize: 12)),
                        selected: _awqafFilter == t,
                        selectedColor: color.withValues(alpha: 0.16),
                        onSelected: (_) => setState(() => _awqafFilter = t),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
            ] else if (fid != 'post_office') ...[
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
            ],
            if (filtered.isEmpty)
              _EmptyRecordsCard(
                color: color,
                icon: Icons.photo_library_outlined,
                message: fid == 'post_office'
                    ? 'لا توجد منشورات أو إعلانات لمكتب البريد حالياً'
                    : fid == 'awqaf_office'
                        ? 'لا توجد دروس أو منشورات مضافة حالياً'
                        : 'لا توجد صور أو فعاليات مضافة في ${widget.facility.title} بعد',
              )
            else
              ...filtered.map((item) {
                final badgeLabel = item.itemType.isNotEmpty
                    ? item.itemType
                    : (fid == 'post_office'
                        ? 'إعلان المكتب'
                        : item.category.labelArabic);
                final createdLabel = item.createdAt != null
                    ? '${item.createdAt!.year}-${item.createdAt!.month.toString().padLeft(2, '0')}-${item.createdAt!.day.toString().padLeft(2, '0')}'
                    : '';
                return Container(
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
                        LayoutBuilder(
                          builder: (context, constraints) => FullFitImage(
                            imageUrl: item.imageUrl,
                            width: constraints.maxWidth,
                            radius: 0,
                            onTap: () => _showFullScreenImage(
                              context,
                              item.imageUrl,
                              title: item.title,
                            ),
                            fallback: const SizedBox.shrink(),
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
                                  label: badgeLabel,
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
                                    fontWeight: FontWeight.w900, fontSize: 14)),
                            if (item.eventDate.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text('تاريخ الحدث: ${item.eventDate}',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey)),
                            ] else if (createdLabel.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text('تاريخ الإضافة: $createdLabel',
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
                );
              }),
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
        surfaceTintColor: Theme.of(ctx).colorScheme.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
        contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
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
    var depImageUrl = meta['deputyImageUrl'] as String? ?? '';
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
      builder: (ctx) => FacilityModalShell(
        title: 'إدارة ${widget.facility.title}',
        subtitle: 'بيانات المسؤولين، ساعات العمل وأعضاء القسم',
        color: widget.facility.color,
        icon: Icons.settings_suggest_rounded,
        child: StatefulBuilder(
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
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final url =
                          await pickAndUploadImage(ctx, current: depImageUrl);
                      if (url != null && url.isNotEmpty) {
                        setSheetState(() => depImageUrl = url);
                      }
                    },
                    icon: const Icon(Icons.badge_outlined, size: 18),
                    label: Text(depImageUrl.isNotEmpty
                        ? 'صورة $_deputyTitle ✅'
                        : 'صورة $_deputyTitle'),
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
                        labelText: 'مواعيد العمل',
                        border: OutlineInputBorder()),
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
                          var memberPhotoUrl = '';
                          var uploadingMemberPhoto = false;
                          final ok = await showDialog<bool>(
                            context: ctx,
                            builder: (dCtx) => StatefulBuilder(
                              builder: (dCtx, setDialogState) => AlertDialog(
                                surfaceTintColor:
                                    Theme.of(dCtx).colorScheme.surface,
                                insetPadding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 24),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24)),
                                titlePadding:
                                    const EdgeInsets.fromLTRB(24, 22, 24, 8),
                                contentPadding:
                                    const EdgeInsets.fromLTRB(24, 8, 24, 12),
                                title: Text('إضافة عضو في $_staffTitle'),
                                content: SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: uploadingMemberPhoto
                                            ? null
                                            : () async {
                                                setDialogState(() =>
                                                    uploadingMemberPhoto =
                                                        true);
                                                try {
                                                  final url =
                                                      await pickAndUploadImage(
                                                          dCtx,
                                                          current:
                                                              memberPhotoUrl);
                                                  if (url != null &&
                                                      url.isNotEmpty) {
                                                    setDialogState(() =>
                                                        memberPhotoUrl = url);
                                                  }
                                                } finally {
                                                  setDialogState(() =>
                                                      uploadingMemberPhoto =
                                                          false);
                                                }
                                              },
                                        icon: const Icon(
                                            Icons.add_a_photo_rounded,
                                            size: 18),
                                        label: Text(uploadingMemberPhoto
                                            ? 'جاري الرفع...'
                                            : (memberPhotoUrl.isNotEmpty
                                                ? 'تم اختيار الصورة ✅'
                                                : 'إضافة صورة شخصية')),
                                      ),
                                      const SizedBox(height: 8),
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
                                      onPressed: () =>
                                          Navigator.pop(dCtx, false),
                                      child: const Text('إلغاء')),
                                  FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(dCtx, true),
                                      child: const Text('إضافة')),
                                ],
                              ),
                            ),
                          );
                          if (ok == true && n.text.trim().isNotEmpty) {
                            setSheetState(() {
                              staffList.add(EducationalStaffMember(
                                name: n.text.trim(),
                                roleTitle: r.text.trim(),
                                subject: s.text.trim(),
                                phone: p.text.trim(),
                                photoUrl: memberPhotoUrl,
                              ));
                            });
                          }
                          n.dispose();
                          r.dispose();
                          s.dispose();
                          p.dispose();
                        },
                        icon: const Icon(Icons.person_add_alt_1_rounded,
                            size: 17),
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
                        'deputyImageUrl': depImageUrl,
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

  Future<void> _openAddDoctorToDepartmentSheet(
      BuildContext context, VillageInstitution department) async {
    final nameCtrl = TextEditingController();
    final specCtrl = TextEditingController();
    final hoursCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    var photoUrl = '';
    var uploading = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => FacilityModalShell(
        title: 'إضافة طبيب للقسم',
        subtitle: department.name,
        color: widget.facility.color,
        icon: Icons.medical_services_rounded,
        child: StatefulBuilder(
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
                    'إضافة طبيب لقسم ${department.name}',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: uploading
                        ? null
                        : () async {
                            setSheetState(() => uploading = true);
                            try {
                              final url = await pickAndUploadImage(ctx,
                                  current: photoUrl);
                              if (url != null && url.isNotEmpty) {
                                setSheetState(() => photoUrl = url);
                              }
                            } finally {
                              setSheetState(() => uploading = false);
                            }
                          },
                    icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                    label: Text(uploading
                        ? 'جاري رفع الصورة...'
                        : (photoUrl.isNotEmpty
                            ? 'تم اختيار صورة الطبيب ✅'
                            : 'إضافة صورة الطبيب')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                        labelText: 'اسم الطبيب *',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: specCtrl,
                    decoration: const InputDecoration(
                        labelText: 'التخصص الطبي',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: hoursCtrl,
                    decoration: const InputDecoration(
                        labelText: 'مواعيد العمل والتواجد بالقسم',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                        labelText: 'رقم الهاتف', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: widget.facility.color),
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) {
                        AppHelpers.showToast('يرجى إدخال اسم الطبيب');
                        return;
                      }
                      final updated = List<EducationalStaffMember>.from(
                          department.facultyMembers)
                        ..add(EducationalStaffMember(
                          name: nameCtrl.text.trim(),
                          roleTitle: specCtrl.text.trim(),
                          subject: hoursCtrl.text.trim(),
                          phone: phoneCtrl.text.trim(),
                          photoUrl: photoUrl,
                        ));
                      await _contentService?.saveInstitution(
                          department.copyWith(facultyMembers: updated));
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('حفظ الطبيب بالقسم'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    specCtrl.dispose();
    hoursCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _openRecordSheet(BuildContext context,
      {VillageInstitution? editing}) async {
    final fid = widget.facility.id;
    final isMosque = fid == 'mosques';
    final isAgri = fid == 'agricultural_coop';
    final isHealth = fid == 'health_unit';
    final isPost = fid == 'post_office';

    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final supCtrl = TextEditingController(text: editing?.supervisor ?? '');
    final phoneCtrl = TextEditingController(text: editing?.phone ?? '');
    final hoursCtrl = TextEditingController(text: editing?.workingHours ?? '');
    final locCtrl = TextEditingController(text: editing?.location ?? '');
    final descCtrl = TextEditingController(text: editing?.description ?? '');
    final priceCtrl = TextEditingController(text: editing?.fees ?? '');
    final qtyCtrl = TextEditingController(text: editing?.capacity ?? '');
    var imageUrl = editing?.imageUrl ?? '';
    var uploading = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => FacilityModalShell(
        title: editing == null ? 'إضافة سجل جديد' : 'تعديل السجل',
        subtitle: widget.facility.title,
        color: widget.facility.color,
        icon: Icons.edit_note_rounded,
        child: StatefulBuilder(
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
                    editing == null
                        ? (isMosque
                            ? 'إضافة مسجد جديد'
                            : isAgri
                                ? 'إضافة منتج / كيماوي للمخزن'
                                : isHealth
                                    ? 'إضافة قسم طبي بالوحدة'
                                    : 'إضافة سجل في ${widget.facility.title}')
                        : 'تعديل ${editing.name}',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  if (isMosque || isAgri) ...[
                    OutlinedButton.icon(
                      onPressed: uploading
                          ? null
                          : () async {
                              setSheetState(() => uploading = true);
                              try {
                                final url = await pickAndUploadImage(ctx,
                                    current: imageUrl);
                                if (url != null && url.isNotEmpty) {
                                  setSheetState(() => imageUrl = url);
                                }
                              } finally {
                                setSheetState(() => uploading = false);
                              }
                            },
                      icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                      label: Text(uploading
                          ? 'جاري رفع الصورة...'
                          : (imageUrl.isNotEmpty
                              ? 'تم اختيار الصورة ✅'
                              : (isMosque
                                  ? 'اختيار صورة المسجد'
                                  : 'صورة المنتج (اختياري)'))),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                        labelText: isMosque
                            ? 'اسم المسجد *'
                            : isAgri
                                ? 'اسم المنتج / الكيماوي *'
                                : isHealth
                                    ? 'اسم القسم / العيادة *'
                                    : isPost
                                        ? 'اسم الشباك / الخدمة البريدية *'
                                        : 'الاسم / العنوان *',
                        border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  if (isAgri) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            decoration: const InputDecoration(
                                labelText: 'السعر * (مثال: 250 ج.م)',
                                border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: qtyCtrl,
                            decoration: const InputDecoration(
                                labelText: 'الكمية / العبوة المتاحة',
                                border: OutlineInputBorder()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ] else ...[
                    TextField(
                      controller: supCtrl,
                      decoration: InputDecoration(
                          labelText: isMosque
                              ? 'اسم الإمام / المسؤول'
                              : isHealth
                                  ? 'رئيس القسم (اختياري)'
                                  : isPost
                                      ? 'الموظف المسؤول'
                                      : 'المسؤول',
                          border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: 'رقم الهاتف',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: hoursCtrl,
                      decoration: InputDecoration(
                          labelText: isMosque
                              ? 'مواعيد الصلوات / الدروس'
                              : 'مواعيد العمل',
                          border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: locCtrl,
                      decoration: InputDecoration(
                          labelText: isPost ? 'رقم الشباك / المكان' : 'المكان',
                          border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                        labelText:
                            isAgri ? 'تفاصيل ومواصفات المنتج' : 'تفاصيل إضافية',
                        border: const OutlineInputBorder()),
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
                          fees: priceCtrl.text.trim(),
                          capacity: qtyCtrl.text.trim(),
                          imageUrls: imageUrl.isNotEmpty
                              ? [imageUrl]
                              : (editing?.imageUrls ?? const []),
                          facultyMembers: editing?.facultyMembers ?? const [],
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
        ),
      ),
    );
    nameCtrl.dispose();
    supCtrl.dispose();
    phoneCtrl.dispose();
    hoursCtrl.dispose();
    locCtrl.dispose();
    descCtrl.dispose();
    priceCtrl.dispose();
    qtyCtrl.dispose();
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
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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
    this.customInstitutionId,
    this.customInstitutionName,
  });

  final FacilityInfo facility;
  final InstitutionArchiveService archiveService;
  final String? customInstitutionId;
  final String? customInstitutionName;

  @override
  State<_FacilityArchiveUploadSheet> createState() =>
      _FacilityArchiveUploadSheetState();
}

class _FacilityArchiveUploadSheetState
    extends State<_FacilityArchiveUploadSheet> {
  InstitutionArchiveCategory _category = InstitutionArchiveCategory.event;
  late String _itemType = switch (widget.facility.id) {
    'health_unit' => 'قافلة طبية',
    'awqaf_office' => 'درس',
    'post_office' => 'إعلان المكتب',
    _ => '',
  };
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && mounted) {
      setState(() {
        _dateCtrl.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      AppHelpers.showToast('يرجى كتابة العنوان أولاً');
      return;
    }
    if (widget.facility.id == 'health_unit' && _dateCtrl.text.trim().isEmpty) {
      AppHelpers.showToast('يرجى تحديد تاريخ القافلة / الحدث');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.archiveService.addArchiveItem(
        InstitutionArchiveItem(
          institutionId:
              widget.customInstitutionId ?? 'facility_${widget.facility.id}',
          institutionName:
              widget.customInstitutionName ?? widget.facility.title,
          facilityType: widget.facility.typeKey,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          imageUrl: _imageUrl,
          category: _category,
          itemType: _itemType,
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
    final fid = widget.facility.id;
    final isHealth = fid == 'health_unit';
    final isAwqaf = fid == 'awqaf_office';
    final isPost = fid == 'post_office';

    return FacilityModalShell(
      title: 'إضافة عنصر للأرشيف',
      subtitle: widget.customInstitutionName != null
          ? widget.customInstitutionName!
          : widget.facility.title,
      color: widget.facility.color,
      icon: Icons.photo_library_rounded,
      child: Padding(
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
                widget.customInstitutionName != null
                    ? 'إضافة صورة لأرشيف ${widget.customInstitutionName}'
                    : isPost
                        ? 'إضافة إعلان أو إجراء بمكتب البريد'
                        : isAwqaf
                            ? 'إضافة درس أو منشور'
                            : 'إضافة في أرشيف ${widget.facility.title}',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _uploading ? null : _pickImage,
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: Text(_uploading
                    ? 'جاري رفع الصورة...'
                    : (_imageUrl.isNotEmpty
                        ? 'تم اختيار الصورة ✅'
                        : 'اختيار صورة')),
              ),
              const SizedBox(height: 10),
              if (isHealth) ...[
                const Text('النوع *',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    'قافلة طبية',
                    'حملة طبية',
                    'مبادرة طبية',
                    'أرشيف الوحدة',
                  ].map((t) {
                    return ChoiceChip(
                      label: Text(t, style: const TextStyle(fontSize: 12)),
                      selected: _itemType == t,
                      selectedColor:
                          widget.facility.color.withValues(alpha: 0.16),
                      onSelected: (_) => setState(() => _itemType = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
              ] else if (isAwqaf) ...[
                const Text('التصنيف *',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: ['درس', 'منشور'].map((t) {
                    return ChoiceChip(
                      label: Text(t, style: const TextStyle(fontSize: 12)),
                      selected: _itemType == t,
                      selectedColor:
                          widget.facility.color.withValues(alpha: 0.16),
                      onSelected: (_) => setState(() => _itemType = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
              ] else if (isPost) ...[
                Wrap(
                  spacing: 6,
                  children: ['إعلان المكتب', 'إجراء بريدى'].map((t) {
                    return ChoiceChip(
                      label: Text(t, style: const TextStyle(fontSize: 12)),
                      selected: _itemType == t,
                      selectedColor:
                          widget.facility.color.withValues(alpha: 0.16),
                      onSelected: (_) => setState(() => _itemType = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
              ] else ...[
                Wrap(
                  spacing: 6,
                  children: InstitutionArchiveCategory.values.map((c) {
                    return ChoiceChip(
                      label: Text(c.labelArabic,
                          style: const TextStyle(fontSize: 12)),
                      selected: _category == c,
                      selectedColor:
                          widget.facility.color.withValues(alpha: 0.16),
                      onSelected: (_) => setState(() => _category = c),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'العنوان *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _dateCtrl,
                      decoration: InputDecoration(
                        labelText: isHealth
                            ? 'تاريخ الحدث * (YYYY-MM-DD)'
                            : 'التاريخ (اختياري)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'اختيار التاريخ',
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_month_rounded),
                  ),
                ],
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
      ),
    );
  }
}

class _MosqueCard extends StatelessWidget {
  const _MosqueCard({
    required this.mosque,
    required this.color,
    required this.isAdmin,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final VillageInstitution mosque;
  final Color color;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mosque.imageUrl.isNotEmpty)
              LayoutBuilder(
                builder: (context, constraints) => FullFitImage(
                  imageUrl: mosque.imageUrl,
                  width: constraints.maxWidth,
                  fixedHeight: 165,
                  radius: 0,
                  fallback: const SizedBox.shrink(),
                ),
              )
            else
              Container(
                height: 90,
                width: double.infinity,
                color: color.withValues(alpha: 0.08),
                child: Icon(Icons.mosque_rounded, size: 42, color: color),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mosque.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                        if (mosque.supervisor.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text('الإمام: ${mosque.supervisor}',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: color)),
                        ],
                        if (mosque.location.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text('📍 ${mosque.location}',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ],
                    ),
                  ),
                  if (isAdmin) ...[
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 19),
                      onPressed: onEdit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          size: 19, color: Colors.red),
                      onPressed: onDelete,
                    ),
                  ],
                  Icon(Icons.arrow_forward_ios_rounded, size: 15, color: color),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MosqueDetailScreen extends StatefulWidget {
  const _MosqueDetailScreen({
    required this.mosque,
    required this.facility,
    required this.isAdmin,
    required this.contentService,
    required this.archiveService,
    required this.onEdit,
  });

  final VillageInstitution mosque;
  final FacilityInfo facility;
  final bool isAdmin;
  final VillageContentService? contentService;
  final InstitutionArchiveService? archiveService;
  final VoidCallback onEdit;

  @override
  State<_MosqueDetailScreen> createState() => _MosqueDetailScreenState();
}

class _MosqueDetailScreenState extends State<_MosqueDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.facility.color;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return StreamBuilder<List<VillageInstitution>>(
      stream: widget.contentService?.watchInstitutions(),
      builder: (context, snap) {
        final m = (snap.data ?? const <VillageInstitution>[]).firstWhere(
          (i) => i.id == widget.mosque.id,
          orElse: () => widget.mosque,
        );
        return Scaffold(
          appBar: QurityAppBar(
            title: m.name,
            actions: [
              if (widget.isAdmin)
                IconButton(
                  tooltip: 'تعديل بيانات المسجد',
                  icon:
                      const Icon(Icons.edit_note_rounded, color: Colors.amber),
                  onPressed: widget.onEdit,
                ),
            ],
          ),
          body: Column(
            children: [
              if (m.imageUrl.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: LayoutBuilder(
                    builder: (context, constraints) => FullFitImage(
                      imageUrl: m.imageUrl,
                      width: constraints.maxWidth,
                      fixedHeight: 185,
                      radius: 20,
                      fallback: const SizedBox.shrink(),
                      onTap: () => _showFullScreenImage(context, m.imageUrl,
                          title: m.name),
                    ),
                  ),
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
                      fontWeight: FontWeight.w800, fontSize: 12.5),
                  tabs: const [
                    Tab(text: 'بيانات المسجد'),
                    Tab(text: 'أرشيف المسجد'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      children: [
                        _SectionBox(
                          title: 'تفاصيل المسجد',
                          icon: Icons.mosque_rounded,
                          color: color,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (m.supervisor.isNotEmpty)
                                _DetailLine(
                                  icon: Icons.person_outline_rounded,
                                  label: 'الإمام / المسؤول',
                                  value: m.supervisor,
                                ),
                              if (m.location.isNotEmpty)
                                _DetailLine(
                                  icon: Icons.location_on_outlined,
                                  label: 'الموقع',
                                  value: m.location,
                                ),
                              if (m.workingHours.isNotEmpty)
                                _DetailLine(
                                  icon: Icons.schedule_rounded,
                                  label: 'المواعيد والأنشطة',
                                  value: m.workingHours,
                                ),
                              if (m.description.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  m.description,
                                  style: const TextStyle(
                                      fontSize: 13, height: 1.5),
                                ),
                              ],
                              if (m.phone.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () => launchContactUrl(
                                    'tel:${m.phone}',
                                    unavailable: 'لا يوجد تطبيق اتصال متاح',
                                    failed: 'تعذر بدء المكالمة',
                                  ),
                                  icon:
                                      const Icon(Icons.call_rounded, size: 17),
                                  label: Text('اتصال: ${m.phone}'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    _buildMosqueArchiveTab(theme, color, m),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMosqueArchiveTab(
      ThemeData theme, Color color, VillageInstitution m) {
    final svc = widget.archiveService;
    if (svc == null) {
      return const Center(child: Text('الأرشيف غير متاح حالياً'));
    }
    return StreamBuilder<List<InstitutionArchiveItem>>(
      stream: svc.watchByInstitution(m.id),
      builder: (context, snap) {
        final items = snap.data ?? const <InstitutionArchiveItem>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            if (widget.isAdmin) ...[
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
                      customInstitutionId: m.id,
                      customInstitutionName: m.name,
                    ),
                  );
                },
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: const Text('إضافة صورة لأرشيف المسجد'),
              ),
              const SizedBox(height: 12),
            ],
            if (items.isEmpty)
              _EmptyRecordsCard(
                color: color,
                icon: Icons.photo_library_outlined,
                message: 'لا توجد صور أرشيفية مضافة لـ ${m.name} بعد.',
              )
            else
              ...items.map((item) => Container(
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
                          LayoutBuilder(
                            builder: (context, constraints) => FullFitImage(
                              imageUrl: item.imageUrl,
                              width: constraints.maxWidth,
                              radius: 0,
                              onTap: () => _showFullScreenImage(
                                context,
                                item.imageUrl,
                                title: item.title,
                              ),
                              fallback: const SizedBox.shrink(),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13.5)),
                                    if (item.eventDate.isNotEmpty)
                                      Text(item.eventDate,
                                          style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey)),
                                    if (item.description.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(item.description,
                                          style: const TextStyle(fontSize: 12)),
                                    ],
                                  ],
                                ),
                              ),
                              if (widget.isAdmin)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      size: 18, color: Colors.red),
                                  onPressed: () =>
                                      svc.deleteArchiveItem(item.id),
                                ),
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
}

class _AgriWarehouseCard extends StatelessWidget {
  const _AgriWarehouseCard({
    required this.item,
    required this.color,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  final VillageInstitution item;
  final Color color;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.imageUrl.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) => FullFitImage(
                imageUrl: item.imageUrl,
                width: constraints.maxWidth,
                fixedHeight: 150,
                radius: 0,
                onTap: () => _showFullScreenImage(context, item.imageUrl,
                    title: item.name),
                fallback: const SizedBox.shrink(),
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
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.inventory_2_rounded,
                          color: color, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14.5),
                      ),
                    ),
                    if (item.fees.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.green.shade300),
                        ),
                        child: Text(
                          'السعر: ${item.fees}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.green.shade800,
                          ),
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
                if (item.capacity.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('المتاح بالمخزن: ${item.capacity}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: color)),
                ],
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(item.description,
                      style: const TextStyle(fontSize: 12.5, height: 1.4)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthDepartmentCard extends StatelessWidget {
  const _HealthDepartmentCard({
    required this.department,
    required this.color,
    required this.isAdmin,
    required this.onAddDoctor,
    required this.onRemoveDoctor,
    required this.onEdit,
    required this.onDelete,
  });

  final VillageInstitution department;
  final Color color;
  final bool isAdmin;
  final VoidCallback onAddDoctor;
  final void Function(int index) onRemoveDoctor;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final doctors = department.facultyMembers;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.09),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(17)),
            ),
            child: Row(
              children: [
                Icon(Icons.medical_services_rounded, color: color, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        department.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 15),
                      ),
                      if (department.workingHours.isNotEmpty)
                        Text(
                          'مواعيد القسم: ${department.workingHours}',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: color),
                        ),
                    ],
                  ),
                ),
                if (isAdmin) ...[
                  TextButton.icon(
                    onPressed: onAddDoctor,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                    label: const Text('طبيب', style: TextStyle(fontSize: 12)),
                  ),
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
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (department.location.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('📍 ${department.location}',
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey)),
                  ),
                if (department.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(department.description,
                        style: const TextStyle(fontSize: 12.5, height: 1.4)),
                  ),
                if (doctors.isNotEmpty) ...[
                  Text(
                    'أطباء القسم (${doctors.length})',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: color),
                  ),
                  const SizedBox(height: 8),
                  ...doctors.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final doc = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: color.withValues(alpha: 0.16)),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: doc.photoUrl.isNotEmpty
                                ? () => _showFullScreenImage(
                                      context,
                                      doc.photoUrl,
                                      title: doc.name,
                                    )
                                : null,
                            child: CircleAvatar(
                              radius: 22,
                              backgroundColor: color.withValues(alpha: 0.14),
                              backgroundImage: doc.photoUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(doc.photoUrl)
                                  : null,
                              child: doc.photoUrl.isEmpty
                                  ? Icon(Icons.person_rounded,
                                      size: 22, color: color)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(doc.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5)),
                                if (doc.roleTitle.isNotEmpty)
                                  Text(doc.roleTitle,
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: color)),
                                if (doc.subject.isNotEmpty)
                                  Text('التواجد: ${doc.subject}',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: theme
                                              .colorScheme.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          if (doc.phone.isNotEmpty)
                            IconButton(
                              tooltip: 'اتصال',
                              icon: Icon(Icons.call_rounded,
                                  size: 18, color: color),
                              onPressed: () => launchContactUrl(
                                'tel:${doc.phone}',
                                unavailable: 'لا يوجد تطبيق اتصال متاح',
                                failed: 'تعذر بدء المكالمة',
                              ),
                            ),
                          if (isAdmin)
                            IconButton(
                              tooltip: 'إزالة الطبيب',
                              icon: const Icon(Icons.close_rounded,
                                  size: 18, color: Colors.red),
                              onPressed: () => onRemoveDoctor(idx),
                            ),
                        ],
                      ),
                    );
                  }),
                ] else if (department.supervisor.isNotEmpty) ...[
                  Text('المسؤول: ${department.supervisor}',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w800)),
                ] else
                  Text(
                    'لم يُضف أطباء لهذا القسم بعد.',
                    style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostOfficeRecordCard extends StatelessWidget {
  const _PostOfficeRecordCard({
    required this.record,
    required this.color,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  final VillageInstitution record;
  final Color color;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(17)),
            ),
            child: Row(
              children: [
                Icon(Icons.local_post_office_rounded, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    record.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 14.5),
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
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (record.supervisor.isNotEmpty)
                  _DetailLine(
                    icon: Icons.badge_outlined,
                    label: 'المسؤول',
                    value: record.supervisor,
                  ),
                if (record.workingHours.isNotEmpty)
                  _DetailLine(
                    icon: Icons.schedule_rounded,
                    label: 'مواعيد العمل',
                    value: record.workingHours,
                  ),
                if (record.location.isNotEmpty)
                  _DetailLine(
                    icon: Icons.window_rounded,
                    label: 'الشباك / المكان',
                    value: record.location,
                  ),
                if (record.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(record.description,
                      style: const TextStyle(fontSize: 12.5, height: 1.45)),
                ],
                if (record.phone.isNotEmpty) ...[
                  const SizedBox(height: 10),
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
          ),
        ],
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
