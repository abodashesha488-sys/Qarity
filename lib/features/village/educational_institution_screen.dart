import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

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

/// شاشة متخصصة للمنشآت التعليمية بالقرية (مدارس القرية / المعاهد الدينية).
/// تحوّل سجلات `village_institutions` الحالية إلى منشآت فرعية متكاملة
/// مع بيانات التواصل وأرشيف صور تذكارية وفاعليات لكل منشأة.
class EducationalInstitutionScreen extends StatefulWidget {
  const EducationalInstitutionScreen({
    super.key,
    required this.facility,
    this.contentService,
    this.archiveService,
    this.educationalService,
    this.isAdminOverride,
  });

  final FacilityInfo facility;
  final VillageContentService? contentService;
  final InstitutionArchiveService? archiveService;
  final InstitutionEducationalService? educationalService;
  final bool? isAdminOverride;

  @override
  State<EducationalInstitutionScreen> createState() =>
      _EducationalInstitutionScreenState();
}

class _EducationalInstitutionScreenState
    extends State<EducationalInstitutionScreen>
    with SingleTickerProviderStateMixin {
  late final VillageContentService? _contentService = _initContentService();
  late final InstitutionArchiveService _archiveService =
      widget.archiveService ?? InstitutionArchiveService();
  late final InstitutionEducationalService? _educationalService =
      _initEduService();
  late final FirebaseFirestore? _db = _initFirestore();
  late final TabController _tabController =
      TabController(length: 2, vsync: this);

  bool _isAdmin = false;
  Set<String> _managedInstitutionIds = const {};
  String _selectedStage = 'الكل';
  String _selectedArchiveBranchId = 'all';
  String _selectedArchiveCategory = 'all';

  bool get _isAzhar => widget.facility.typeKey == InstitutionType.azhar;
  String get _branchSingular => _isAzhar ? 'معهد' : 'مدرسة';
  String get _branchesTitle =>
      _isAzhar ? 'المعاهد الدينية الفرعية' : 'المدارس الفرعية';
  bool _canManageBranch(String branchId) =>
      _isAdmin || _managedInstitutionIds.contains(branchId);

  InstitutionEducationalService? _initEduService() {
    if (widget.educationalService != null) return widget.educationalService;
    try {
      return InstitutionEducationalService();
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? _initFirestore() {
    try {
      return Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null;
    } catch (_) {
      return null;
    }
  }

  VillageContentService? _initContentService() {
    if (widget.contentService != null) return widget.contentService;
    try {
      return VillageContentService();
    } catch (_) {
      return null;
    }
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
      Set<String> managed = const {};
      if (!ok) {
        final profile = await UserService().getCurrentUser();
        if (profile != null && profile.hasRole('institution_admin')) {
          managed = profile.managedInstitutionIds.toSet();
        }
      }
      if (mounted) {
        setState(() {
          _isAdmin = ok;
          _managedInstitutionIds = managed;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = widget.facility.color;

    final institutionsStream = _contentService?.watchInstitutions() ??
        Stream.value(const <VillageInstitution>[]);
    final metaStream = _db
        ?.collection('village_institutions')
        .doc('facility_meta_${widget.facility.id}')
        .snapshots();

    return Scaffold(
      appBar: QurityAppBar(
        title: widget.facility.title,
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'إضافة $_branchSingular فرعية',
              icon: const Icon(Icons.add_business_rounded),
              onPressed: () => _openBranchForm(context),
            ),
          IconButton(
            tooltip: 'مشاركة',
            icon: const Icon(Icons.share_rounded),
            onPressed: () {
              ShareService.shareContent(
                title: '${widget.facility.title} — قرية أبودشيشة',
                body: widget.facility.description,
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>?>(
        stream: metaStream ?? const Stream.empty(),
        builder: (context, metaSnap) {
          final meta = metaSnap.data?.data();
          final coverImage = (meta?['imageUrl'] as String? ?? '').trim();
          final iconImage = (meta?['iconImageUrl'] as String? ?? '').trim();
          return StreamBuilder<List<VillageInstitution>>(
            stream: institutionsStream,
            builder: (context, instSnap) {
              if (instSnap.hasError) {
                return FacilityErrorState(onRetry: () => setState(() {}));
              }
              final allInst = instSnap.data ?? const <VillageInstitution>[];
              final branches = allInst
                  .where((i) => i.type == widget.facility.typeKey)
                  .toList();

              return StreamBuilder<List<InstitutionArchiveItem>>(
                stream: _archiveService
                    .watchByFacilityType(widget.facility.typeKey),
                builder: (context, archSnap) {
                  if (archSnap.hasError) {
                    return FacilityErrorState(onRetry: () => setState(() {}));
                  }
                  final archives =
                      archSnap.data ?? const <InstitutionArchiveItem>[];

                  return Column(
                    children: [
                      FacilityHeroHeader(
                        title: widget.facility.title,
                        subtitle: _isAzhar
                            ? 'منظومة المعاهد الأزهرية بقرية أبودشيشة'
                            : 'منظومة التعليم العام والأساسي بقرية أبودشيشة',
                        description: widget.facility.description,
                        icon: widget.facility.icon,
                        color: color,
                        coverImageUrl: coverImage,
                        iconImageUrl: iconImage,
                        stats: [
                          FacilityHeroStat(Icons.apartment_rounded,
                              '${branches.length} $_branchesTitle'),
                          FacilityHeroStat(Icons.photo_library_outlined,
                              '${archives.length} صورة وفعالية'),
                          FacilityHeroStat(Icons.schedule_rounded,
                              widget.facility.workingHours),
                        ],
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
                          unselectedLabelColor:
                              theme.colorScheme.onSurfaceVariant,
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                          tabs: [
                            Tab(text: '$_branchesTitle (${branches.length})'),
                            Tab(
                                text:
                                    'الأرشيف والفاعليات (${archives.length})'),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildBranchesTab(
                              theme: theme,
                              color: color,
                              branches: branches,
                              archives: archives,
                              loading: instSnap.connectionState ==
                                      ConnectionState.waiting &&
                                  !instSnap.hasData,
                            ),
                            _buildArchiveTab(
                              theme: theme,
                              color: color,
                              branches: branches,
                              archives: archives,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildBranchesTab({
    required ThemeData theme,
    required Color color,
    required List<VillageInstitution> branches,
    required List<InstitutionArchiveItem> archives,
    required bool loading,
  }) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final stages = <String>{
      'الكل',
      for (final b in branches)
        if (b.stage.trim().isNotEmpty) b.stage.trim(),
    }.toList();

    final filtered = _selectedStage == 'الكل'
        ? branches
        : branches.where((b) => b.stage.trim() == _selectedStage).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (stages.length > 1) ...[
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: stages.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, idx) {
                final st = stages[idx];
                final active = _selectedStage == st;
                return ChoiceChip(
                  label: Text(st, style: const TextStyle(fontSize: 12)),
                  selected: active,
                  selectedColor: color.withValues(alpha: 0.16),
                  onSelected: (_) => setState(() => _selectedStage = st),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_isAdmin) ...[
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color.withValues(alpha: 0.5)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => _openBranchForm(context),
            icon: const Icon(Icons.add_rounded),
            label: Text('إضافة $_branchSingular فرعية جديدة'),
          ),
          const SizedBox(height: 10),
        ],
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                Icon(widget.facility.icon,
                    size: 46, color: color.withValues(alpha: 0.5)),
                const SizedBox(height: 10),
                Text(
                  'لا توجد منشآت فرعية مسجلة في $_branchesTitle حالياً',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ],
            ),
          )
        else
          ...filtered.map((branch) {
            final branchArchiveCount =
                archives.where((a) => a.institutionId == branch.id).length;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _BranchCard(
                branch: branch,
                color: color,
                fallbackIcon: widget.facility.icon,
                archiveCount: branchArchiveCount,
                isAdmin: _canManageBranch(branch.id),
                onOpenDetail: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EducationalBranchDetailScreen(
                        facility: widget.facility,
                        branch: branch,
                        contentService: _contentService,
                        archiveService: _archiveService,
                        educationalService: _educationalService,
                        isAdminOverride: widget.isAdminOverride ??
                            (_canManageBranch(branch.id) ? true : null),
                      ),
                    ),
                  );
                },
                onEdit: () => _openBranchForm(context, editing: branch),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildArchiveTab({
    required ThemeData theme,
    required Color color,
    required List<VillageInstitution> branches,
    required List<InstitutionArchiveItem> archives,
  }) {
    final filtered = archives.where((item) {
      final branchOk = _selectedArchiveBranchId == 'all' ||
          item.institutionId == _selectedArchiveBranchId;
      final catOk = _selectedArchiveCategory == 'all' ||
          item.category.code == _selectedArchiveCategory;
      return branchOk && catOk;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (_isAdmin && branches.isNotEmpty) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: color,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => _openArchiveForm(context, branches),
            icon: const Icon(Icons.add_a_photo_rounded, size: 18),
            label: const Text('إضافة صورة تذكارية أو فعالية للأرشيف'),
          ),
          const SizedBox(height: 10),
        ],
        if (branches.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            initialValue: _selectedArchiveBranchId,
            decoration: InputDecoration(
              labelText: 'تصفية حسب $_branchSingular',
              isDense: true,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            items: [
              const DropdownMenuItem(value: 'all', child: Text('كل المنشآت')),
              ...branches.map((b) => DropdownMenuItem(
                    value: b.id,
                    child: Text(b.name),
                  )),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _selectedArchiveBranchId = v);
            },
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              ChoiceChip(
                label: const Text('الكل', style: TextStyle(fontSize: 12)),
                selected: _selectedArchiveCategory == 'all',
                selectedColor: color.withValues(alpha: 0.16),
                onSelected: (_) =>
                    setState(() => _selectedArchiveCategory = 'all'),
              ),
              const SizedBox(width: 6),
              ...InstitutionArchiveCategory.values.map((cat) {
                final active = _selectedArchiveCategory == cat.code;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(cat.labelArabic,
                        style: const TextStyle(fontSize: 12)),
                    selected: active,
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) =>
                        setState(() => _selectedArchiveCategory = cat.code),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                Icon(Icons.photo_album_outlined,
                    size: 44, color: color.withValues(alpha: 0.5)),
                const SizedBox(height: 8),
                const Text(
                  'لا توجد صور تذكارية أو فاعليات مسجلة في هذا التصنيف بعد',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ...filtered.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ArchiveCard(
                  item: item,
                  color: color,
                  isAdmin: _isAdmin,
                  onDelete: () => _archiveService.deleteArchiveItem(item.id),
                ),
              )),
      ],
    );
  }

  Future<void> _openBranchForm(BuildContext context,
      {VillageInstitution? editing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EducationalBranchFormSheet(
        facility: widget.facility,
        contentService: _contentService,
        editing: editing,
      ),
    );
  }

  Future<void> _openArchiveForm(
      BuildContext context, List<VillageInstitution> branches) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ArchiveUploadSheet(
        facilityType: widget.facility.typeKey,
        color: widget.facility.color,
        branches: branches,
        archiveService: _archiveService,
      ),
    );
  }
}

/// شاشة الملف المتخصص للمنشأة الفرعية (مدرسة أو معهد ديني معين) مع أرشيفها الخاص.
class EducationalBranchDetailScreen extends StatefulWidget {
  const EducationalBranchDetailScreen({
    super.key,
    required this.facility,
    required this.branch,
    this.contentService,
    this.archiveService,
    this.educationalService,
    this.isAdminOverride,
  });

  final FacilityInfo facility;
  final VillageInstitution branch;
  final VillageContentService? contentService;
  final InstitutionArchiveService? archiveService;
  final InstitutionEducationalService? educationalService;
  final bool? isAdminOverride;

  @override
  State<EducationalBranchDetailScreen> createState() =>
      _EducationalBranchDetailScreenState();
}

class _EducationalBranchDetailScreenState
    extends State<EducationalBranchDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: 3, vsync: this);
  late final InstitutionArchiveService _archiveService =
      widget.archiveService ?? InstitutionArchiveService();
  late final InstitutionEducationalService? _eduService = _initEduService();
  late final VillageContentService? _contentService = _initContentService();

  late VillageInstitution _branch = widget.branch;
  bool _isBranchAdmin = false;
  String _selectedCat = 'all';
  String _selectedHonorYear = 'الكل';
  String _selectedHonorTerm = 'الكل';
  String _inquiryType = 'استفسار';
  final TextEditingController _inquiryMsgCtrl = TextEditingController();
  bool _sendingInquiry = false;

  bool get _isAzhar => widget.facility.typeKey == InstitutionType.azhar;
  String get _directorTitle => _isAzhar ? 'شيخ المعهد' : 'مدير المدرسة';
  String get _deputyTitle => _isAzhar ? 'وكيل المعهد' : 'وكيل المدرسة';
  String get _facultyTitle => _isAzhar
      ? 'المعلمون والشيوخ وهيئة التدريس'
      : 'أعضاء هيئة التدريس والمدرسون';
  String get _classroomsLabel =>
      _isAzhar ? 'عدد الفصول والحلقات' : 'عدد الفصول الدراسية';
  String get _facilitySingular => _isAzhar ? 'المعهد' : 'المدرسة';
  String get _adminRoleLabel => _isAzhar ? 'إدارة المعهد' : 'إدارة المدرسة';

  String get _branchDeepLink =>
      'https://abudshisha.web.app/#/educational-branch?id=${_branch.id}&type=${widget.facility.typeKey}';

  InstitutionEducationalService? _initEduService() {
    if (widget.educationalService != null) return widget.educationalService;
    try {
      return InstitutionEducationalService();
    } catch (_) {
      return null;
    }
  }

  VillageContentService? _initContentService() {
    if (widget.contentService != null) return widget.contentService;
    try {
      return VillageContentService();
    } catch (_) {
      return null;
    }
  }

  String? get _currentUid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _isBranchAdmin = widget.isAdminOverride ?? false;
    if (widget.isAdminOverride == null) {
      _resolveBranchAdmin();
    }
  }

  Future<void> _resolveBranchAdmin() async {
    try {
      final globalOk = await canManageVillageContent();
      bool branchOk = globalOk;
      if (!branchOk) {
        final profile = await UserService().getCurrentUser();
        if (profile != null &&
            profile.hasRole('institution_admin') &&
            profile.managedInstitutionIds.contains(_branch.id)) {
          branchOk = true;
        }
      }
      if (mounted && branchOk != _isBranchAdmin) {
        setState(() => _isBranchAdmin = branchOk);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inquiryMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _updateCoverPhoto() async {
    final url = await pickAndUploadImage(context, current: _branch.imageUrl);
    if (url == null || url.isEmpty || url == _branch.imageUrl) return;
    final updated = _branch.copyWith(imageUrls: [url]);
    await _contentService?.saveInstitution(updated);
    if (mounted) {
      setState(() => _branch = updated);
      AppHelpers.showToast('تم تحديث صورة الغلاف بنجاح');
    }
  }

  Future<void> _updateDirectorPhoto() async {
    final url =
        await pickAndUploadImage(context, current: _branch.directorImageUrl);
    if (url == null || url.isEmpty || url == _branch.directorImageUrl) return;
    final updated = _branch.copyWith(directorImageUrl: url);
    await _contentService?.saveInstitution(updated);
    if (mounted) {
      setState(() => _branch = updated);
      AppHelpers.showToast('تم تحديث صورة $_directorTitle بنجاح');
    }
  }

  Future<void> _openEditBranchSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EducationalBranchFormSheet(
        facility: widget.facility,
        contentService: _contentService,
        editing: _branch,
        onSaved: (saved) {
          if (mounted) setState(() => _branch = saved);
        },
      ),
    );
  }

  Future<void> _sendWhatsApp(String phone, String roleLabel) async {
    final url = egyptianWhatsAppUrl(phone);
    if (url == null) {
      AppHelpers.showToast('رقم واتساب $roleLabel غير صالح');
      return;
    }
    await launchContactUrl(
      url,
      unavailable: 'تعذر فتح تطبيق واتساب',
      failed: 'تعذر بدء محادثة واتساب',
    );
  }

  Future<void> _submitInquiry() async {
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
      final item = InstitutionInquiryItem(
        institutionId: _branch.id,
        institutionName: _branch.name,
        facilityType: widget.facility.typeKey,
        userId: uid,
        userName: (profile?.name.trim().isNotEmpty == true)
            ? profile!.name.trim()
            : 'أحد أهالي القرية',
        userPhone: profile?.phone ?? '',
        inquiryType: _inquiryType,
        message: msg,
        createdAt: DateTime.now(),
      );
      await _eduService?.submitInquiry(item);
      if (mounted) {
        _inquiryMsgCtrl.clear();
        AppHelpers.showToast('تم إرسال رسالتك إلى $_adminRoleLabel بنجاح ✅');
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
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = widget.facility.color;
    final b = _branch;

    return Scaffold(
      appBar: QurityAppBar(
        title: b.name,
        actions: [
          if (_isBranchAdmin)
            IconButton(
              tooltip: 'تعديل بيانات $_facilitySingular',
              icon: const Icon(Icons.edit_rounded),
              onPressed: _openEditBranchSheet,
            ),
          IconButton(
            tooltip: 'مشاركة',
            icon: const Icon(Icons.share_rounded),
            onPressed: () {
              ShareService.shareContent(
                title: b.name,
                body:
                    '${b.description}\nالعنوان: ${b.location}\n${b.phone.isNotEmpty ? "الهاتف: ${b.phone}" : ""}',
                link: _branchDeepLink,
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<InstitutionArchiveItem>>(
        stream: _archiveService.watchByInstitution(b.id),
        builder: (context, archSnap) {
          final archives = archSnap.data ?? const <InstitutionArchiveItem>[];
          return StreamBuilder<List<InstitutionHonorItem>>(
            stream: _eduService?.watchHonors(b.id) ??
                const Stream<List<InstitutionHonorItem>>.empty(),
            builder: (context, honorSnap) {
              final honors = honorSnap.data ?? const <InstitutionHonorItem>[];
              return Column(
                children: [
                  _buildBranchHeader(color, b),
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
                        const Tab(text: 'الإدارة والتواصل'),
                        Tab(text: 'لوحة المتفوقين (${honors.length})'),
                        Tab(text: 'الأرشيف (${archives.length})'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildBranchInfoTab(theme, color, b),
                        _buildHonorRollTab(theme, color, b, honors),
                        _buildBranchArchiveTab(theme, color, b, archives),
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

  Widget _buildBranchHeader(Color color, VillageInstitution b) {
    final hasCover = b.imageUrl.isNotEmpty;
    return GestureDetector(
      onTap: hasCover
          ? () => _showFullScreenImage(context, b.imageUrl, title: b.name)
          : null,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        height: hasCover ? 155 : null,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              color,
              Color.lerp(color, Colors.black, 0.32) ?? color,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Stack(
          fit: hasCover ? StackFit.expand : StackFit.passthrough,
          children: [
            if (hasCover)
              CachedNetworkImage(
                imageUrl: b.imageUrl,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            if (hasCover)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: hasCover
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.center,
                children: [
                  if (!hasCover) ...[
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(widget.facility.icon,
                          color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (b.stage.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              b.stage,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        Text(
                          b.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (b.supervisor.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            '$_directorTitle: ${b.supervisor}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_isBranchAdmin)
                    IconButton.filledTonal(
                      tooltip: 'تغيير صورة $_facilitySingular',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.45),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _updateCoverPhoto,
                      icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranchInfoTab(
      ThemeData theme, Color color, VillageInstitution b) {
    final uid = _currentUid;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (b.description.isNotEmpty) ...[
          _DetailCard(
            title: 'نبذة عن $_facilitySingular',
            icon: Icons.info_outline_rounded,
            color: color,
            child: Text(b.description,
                style: const TextStyle(fontSize: 13, height: 1.55)),
          ),
          const SizedBox(height: 12),
        ],
        _DetailCard(
          title: '$_adminRoleLabel والقيادة',
          icon: Icons.admin_panel_settings_outlined,
          color: color,
          child: Column(
            children: [
              Row(
                children: [
                  Stack(
                    children: [
                      GestureDetector(
                        onTap: b.directorImageUrl.isNotEmpty
                            ? () => _showFullScreenImage(
                                  context,
                                  b.directorImageUrl,
                                  title: '$_directorTitle: ${b.supervisor}',
                                )
                            : null,
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: color.withValues(alpha: 0.14),
                          backgroundImage: b.directorImageUrl.isNotEmpty
                              ? CachedNetworkImageProvider(b.directorImageUrl)
                              : null,
                          child: b.directorImageUrl.isEmpty
                              ? Icon(Icons.person_rounded,
                                  size: 30, color: color)
                              : null,
                        ),
                      ),
                      if (_isBranchAdmin)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          child: InkWell(
                            onTap: _updateDirectorPhoto,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 1.5),
                              ),
                              child: const Icon(Icons.camera_alt_rounded,
                                  size: 12, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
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
                        const SizedBox(height: 2),
                        Text(
                          b.supervisor.isNotEmpty
                              ? b.supervisor
                              : 'غير مسجل حالياً',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (b.phone.isNotEmpty)
                          Text(
                            b.phone,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (b.phone.isNotEmpty) ...[
                    IconButton.filledTonal(
                      tooltip: 'اتصال بـ$_directorTitle',
                      onPressed: () => launchContactUrl(
                        'tel:${b.phone}',
                        unavailable: 'لا يوجد تطبيق اتصال متاح',
                        failed: 'تعذر بدء المكالمة',
                      ),
                      icon: const Icon(Icons.call_rounded, size: 18),
                    ),
                    const SizedBox(width: 4),
                    IconButton.filledTonal(
                      tooltip: 'واتساب $_directorTitle',
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFDCFCE7),
                        foregroundColor: const Color(0xFF15803D),
                      ),
                      onPressed: () => _sendWhatsApp(b.phone, _directorTitle),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                    ),
                  ],
                ],
              ),
              if (b.deputyName.isNotEmpty || b.deputyPhone.isNotEmpty) ...[
                const Divider(height: 18),
                Row(
                  children: [
                    GestureDetector(
                      onTap: b.deputyImageUrl.isNotEmpty
                          ? () => _showFullScreenImage(
                                context,
                                b.deputyImageUrl,
                                title: b.deputyName.isNotEmpty
                                    ? b.deputyName
                                    : _deputyTitle,
                              )
                          : null,
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: color.withValues(alpha: 0.1),
                        backgroundImage: b.deputyImageUrl.isNotEmpty
                            ? CachedNetworkImageProvider(b.deputyImageUrl)
                            : null,
                        child: b.deputyImageUrl.isEmpty
                            ? Icon(Icons.badge_outlined, size: 20, color: color)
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
                              color: color,
                            ),
                          ),
                          Text(
                            b.deputyName.isNotEmpty
                                ? b.deputyName
                                : _deputyTitle,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (b.deputyPhone.isNotEmpty)
                            Text(
                              b.deputyPhone,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (b.deputyPhone.isNotEmpty) ...[
                      IconButton.outlined(
                        tooltip: 'اتصال بـ$_deputyTitle',
                        onPressed: () => launchContactUrl(
                          'tel:${b.deputyPhone}',
                          unavailable: 'لا يوجد تطبيق اتصال متاح',
                          failed: 'تعذر بدء المكالمة',
                        ),
                        icon: const Icon(Icons.call_rounded, size: 17),
                      ),
                      const SizedBox(width: 4),
                      IconButton.filledTonal(
                        tooltip: 'واتساب $_deputyTitle',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFDCFCE7),
                          foregroundColor: const Color(0xFF15803D),
                        ),
                        onPressed: () =>
                            _sendWhatsApp(b.deputyPhone, _deputyTitle),
                        icon: const Icon(Icons.chat_rounded, size: 17),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _DetailCard(
          title: 'البيانات الأساسية',
          icon: Icons.school_outlined,
          color: color,
          child: Column(
            children: [
              if (b.stage.isNotEmpty)
                _InfoRow(
                    icon: Icons.school_outlined,
                    label: 'المرحلة الدراسية',
                    value: b.stage),
              if (b.workingHours.isNotEmpty)
                _InfoRow(
                    icon: Icons.schedule_rounded,
                    label: 'مواعيد الدراسة',
                    value: b.workingHours),
              if (b.capacity.isNotEmpty)
                _InfoRow(
                    icon: Icons.meeting_room_outlined,
                    label: _classroomsLabel,
                    value: b.capacity),
              if (b.fees.isNotEmpty)
                _InfoRow(
                    icon: Icons.payments_outlined,
                    label: 'المصروفات',
                    value: b.fees),
              if (b.location.isNotEmpty)
                _InfoRow(
                    icon: Icons.location_on_outlined,
                    label: 'العنوان',
                    value: b.location),
              if (b.phone.isNotEmpty) ...[
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: color),
                        onPressed: () => launchContactUrl(
                          'tel:${b.phone}',
                          unavailable: 'لا يوجد تطبيق اتصال متاح',
                          failed: 'تعذر بدء المكالمة',
                        ),
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: Text('اتصال: ${b.phone}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: 'نسخ الرقم',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: b.phone));
                        AppHelpers.showToast('تم نسخ رقم الهاتف');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (b.facultyMembers.isNotEmpty) ...[
          const SizedBox(height: 12),
          _DetailCard(
            title: _facultyTitle,
            icon: Icons.groups_rounded,
            color: color,
            child: Column(
              children: b.facultyMembers.map((m) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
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
                          radius: 18,
                          backgroundColor: color.withValues(alpha: 0.12),
                          backgroundImage: m.photoUrl.isNotEmpty
                              ? CachedNetworkImageProvider(m.photoUrl)
                              : null,
                          child: m.photoUrl.isEmpty
                              ? Icon(Icons.person_outline_rounded,
                                  size: 18, color: color)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                            Text(
                              [
                                if (m.roleTitle.isNotEmpty) m.roleTitle,
                                if (m.subject.isNotEmpty) m.subject,
                              ].join(' • '),
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      if (m.phone.isNotEmpty) ...[
                        IconButton(
                          tooltip: 'اتصال',
                          icon:
                              Icon(Icons.call_rounded, size: 18, color: color),
                          onPressed: () => launchContactUrl(
                            'tel:${m.phone}',
                            unavailable: 'لا يوجد تطبيق اتصال متاح',
                            failed: 'تعذر بدء المكالمة',
                          ),
                        ),
                        IconButton(
                          tooltip: 'واتساب',
                          icon: const Icon(Icons.chat_rounded,
                              size: 18, color: Color(0xFF15803D)),
                          onPressed: () => _sendWhatsApp(m.phone, m.name),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        if (b.services.isNotEmpty) ...[
          const SizedBox(height: 12),
          _DetailCard(
            title: 'الأنشطة والخدمات المتاحة',
            icon: Icons.verified_outlined,
            color: color,
            child: Column(
              children: b.services
                  .map((s) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_rounded,
                                size: 16, color: color),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(s,
                                    style: const TextStyle(fontSize: 12.5))),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _DetailCard(
          title: 'تواصل مع $_adminRoleLabel داخل التطبيق',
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
                  hintText: 'اكتب $_inquiryType موجهاً إلى $_adminRoleLabel...',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: _sendingInquiry ? null : _submitInquiry,
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(_sendingInquiry
                    ? 'جاري الإرسال...'
                    : 'إرسال إلى $_adminRoleLabel'),
              ),
              if (_eduService != null && (_isBranchAdmin || uid != null)) ...[
                const Divider(height: 20),
                Text(
                  _isBranchAdmin
                      ? 'الرسائل والشكاوى الواردة للإدارة'
                      : 'رسائلي وردود $_adminRoleLabel',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<InstitutionInquiryItem>>(
                  stream: _isBranchAdmin
                      ? _eduService.watchAllInquiries(b.id)
                      : _eduService.watchMyInquiries(b.id, uid!),
                  builder: (context, snap) {
                    final list = snap.data ?? const <InstitutionInquiryItem>[];
                    if (list.isEmpty) {
                      return Text(
                        _isBranchAdmin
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
                                  _MiniTag(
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
                                  _MiniTag(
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
                              if (_isBranchAdmin)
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

  Widget _buildBranchArchiveTab(
    ThemeData theme,
    Color color,
    VillageInstitution b,
    List<InstitutionArchiveItem> archives,
  ) {
    final filtered = _selectedCat == 'all'
        ? archives
        : archives.where((a) => a.category.code == _selectedCat).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (_isBranchAdmin) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: theme.colorScheme.surface,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (_) => _ArchiveUploadSheet(
                  facilityType: widget.facility.typeKey,
                  color: color,
                  branches: [b],
                  initialBranch: b,
                  archiveService: _archiveService,
                ),
              );
            },
            icon: const Icon(Icons.add_a_photo_rounded, size: 18),
            label: const Text('إضافة صورة تذكارية / فعالية لهذه المنشأة'),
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
                selected: _selectedCat == 'all',
                selectedColor: color.withValues(alpha: 0.16),
                onSelected: (_) => setState(() => _selectedCat = 'all'),
              ),
              const SizedBox(width: 6),
              ...InstitutionArchiveCategory.values.map((cat) {
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(cat.labelArabic,
                        style: const TextStyle(fontSize: 12)),
                    selected: _selectedCat == cat.code,
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _selectedCat = cat.code),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                Icon(Icons.photo_library_outlined,
                    size: 42, color: color.withValues(alpha: 0.5)),
                const SizedBox(height: 8),
                Text(
                  'لا توجد صور أو فاعليات مضافة في أرشيف ${b.name} بعد',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ...filtered.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ArchiveCard(
                  item: item,
                  color: color,
                  isAdmin: _isBranchAdmin,
                  onDelete: () => _archiveService.deleteArchiveItem(item.id),
                ),
              )),
      ],
    );
  }

  Widget _buildHonorRollTab(
    ThemeData theme,
    Color color,
    VillageInstitution b,
    List<InstitutionHonorItem> honors,
  ) {
    final years = <String>{
      'الكل',
      for (final h in honors)
        if (h.academicYear.trim().isNotEmpty) h.academicYear.trim(),
    }.toList();
    final terms = <String>{
      'الكل',
      for (final h in honors)
        if (h.monthOrTerm.trim().isNotEmpty) h.monthOrTerm.trim(),
    }.toList();

    final filtered = honors.where((h) {
      if (_selectedHonorYear != 'الكل' &&
          h.academicYear.trim() != _selectedHonorYear) {
        return false;
      }
      if (_selectedHonorTerm != 'الكل' &&
          h.monthOrTerm.trim() != _selectedHonorTerm) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        Row(
          children: [
            if (_isBranchAdmin)
              Expanded(
                child: FilledButton.icon(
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
                      builder: (_) => _HonorStudentSheet(
                        branch: b,
                        facilityType: widget.facility.typeKey,
                        color: color,
                        eduService: _eduService,
                      ),
                    );
                  },
                  icon: const Icon(Icons.emoji_events_rounded, size: 18),
                  label: const Text('إضافة متفوق 🏆'),
                ),
              ),
            if (_isBranchAdmin && filtered.isNotEmpty) const SizedBox(width: 8),
            if (filtered.isNotEmpty)
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: color,
                    side: BorderSide(color: color.withValues(alpha: 0.5)),
                  ),
                  onPressed: () {
                    final summary = filtered
                        .take(5)
                        .map((s) =>
                            '• ${s.studentName} (${s.gradeLevel}${s.percentage.isNotEmpty ? " - ${s.percentage}" : ""})')
                        .join('\n');
                    ShareService.shareContent(
                      title: 'لوحة المتفوقين — ${b.name}',
                      body: 'تهنئة من ${b.name} لأبنائنا المتفوقين:\n$summary',
                      link: _branchDeepLink,
                    );
                  },
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: const Text('مشاركة اللوحة'),
                ),
              ),
          ],
        ),
        if (years.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: years.map((y) {
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(y == 'الكل' ? 'كل السنوات' : y,
                        style: const TextStyle(fontSize: 12)),
                    selected: _selectedHonorYear == y,
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _selectedHonorYear = y),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        if (terms.length > 1) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: terms.map((t) {
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(t == 'الكل' ? 'كل الفترات' : t,
                        style: const TextStyle(fontSize: 12)),
                    selected: _selectedHonorTerm == t,
                    selectedColor: Colors.amber.withValues(alpha: 0.2),
                    onSelected: (_) => setState(() => _selectedHonorTerm = t),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                Icon(Icons.emoji_events_outlined,
                    size: 46, color: Colors.amber.shade700),
                const SizedBox(height: 8),
                Text(
                  'لا يوجد طلاب مسجلون في لوحة المتفوقين لـ ${b.name} بعد',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ..._buildGroupedHonorSections(theme, color, b, filtered),
      ],
    );
  }

  List<Widget> _buildGroupedHonorSections(
    ThemeData theme,
    Color fallbackColor,
    VillageInstitution b,
    List<InstitutionHonorItem> filtered,
  ) {
    final orderedGrades = _isAzhar ? _kAzharGrades : _kSchoolGrades;
    final grouped = <String, List<InstitutionHonorItem>>{};
    for (final item in filtered) {
      final key =
          item.gradeLevel.trim().isEmpty ? 'صفوف أخرى' : item.gradeLevel.trim();
      grouped.putIfAbsent(key, () => []).add(item);
    }

    final sortedKeys = grouped.keys.toList()
      ..sort((a, z) {
        final ia = orderedGrades.indexOf(a);
        final iz = orderedGrades.indexOf(z);
        if (ia != -1 && iz != -1) return ia.compareTo(iz);
        if (ia != -1) return -1;
        if (iz != -1) return 1;
        return a.compareTo(z);
      });

    final widgets = <Widget>[];
    for (final grade in sortedKeys) {
      final list = List<InstitutionHonorItem>.from(grouped[grade]!)
        ..sort((a, z) {
          final rankCmp =
              _rankSortOrder(a.rank).compareTo(_rankSortOrder(z.rank));
          if (rankCmp != 0) return rankCmp;
          return a.studentName.compareTo(z.studentName);
        });
      final stageStyle = _stageStyleForGrade(grade, fallback: fallbackColor);

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: stageStyle.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: stageStyle.primary.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(stageStyle.icon, size: 15, color: stageStyle.primary),
                    const SizedBox(width: 6),
                    Text(
                      grade,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: stageStyle.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${list.length} متفوق',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );

      for (final student in list) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _HonorStudentCard(
              item: student,
              stageStyle: stageStyle,
              isAdmin: _isBranchAdmin,
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: theme.colorScheme.surface,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (_) => _HonorStudentDetailSheet(
                  student: student,
                  branch: b,
                  stageStyle: stageStyle,
                  deepLink: _branchDeepLink,
                ),
              ),
              onShare: () => _shareHonorCard(
                context,
                student: student,
                branch: b,
                stageStyle: stageStyle,
                deepLink: _branchDeepLink,
              ),
              onDelete: () => _eduService?.deleteHonor(student.id),
            ),
          ),
        );
      }
    }
    return widgets;
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.branch,
    required this.color,
    required this.fallbackIcon,
    required this.archiveCount,
    required this.isAdmin,
    required this.onOpenDetail,
    required this.onEdit,
  });

  final VillageInstitution branch;
  final Color color;
  final IconData fallbackIcon;
  final int archiveCount;
  final bool isAdmin;
  final VoidCallback onOpenDetail;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpenDetail,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: branch.imageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: branch.imageUrl,
                            width: 54,
                            height: 54,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            width: 54,
                            height: 54,
                            color: color.withValues(alpha: 0.12),
                            child: Icon(fallbackIcon, color: color, size: 28),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          branch.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14.5),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (branch.stage.isNotEmpty)
                              _MiniTag(label: branch.stage, color: color),
                            _MiniTag(
                              label: 'الأرشيف ($archiveCount)',
                              color: Colors.amber.shade800,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (isAdmin)
                    IconButton(
                      tooltip: 'تعديل',
                      icon: const Icon(Icons.edit_outlined, size: 19),
                      onPressed: onEdit,
                    ),
                ],
              ),
              if (branch.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  branch.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  if (branch.supervisor.isNotEmpty)
                    Expanded(
                      child: Text(
                        'الإدارة: ${branch.supervisor}',
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  else
                    const Spacer(),
                  TextButton.icon(
                    onPressed: onOpenDetail,
                    icon: const Icon(Icons.folder_open_rounded, size: 17),
                    label: const Text('الملف والأرشيف'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArchiveCard extends StatelessWidget {
  const _ArchiveCard({
    required this.item,
    required this.color,
    required this.isAdmin,
    required this.onDelete,
  });

  final InstitutionArchiveItem item;
  final Color color;
  final bool isAdmin;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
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
                    _MiniTag(label: item.category.labelArabic, color: color),
                    const SizedBox(width: 6),
                    if (item.institutionName.isNotEmpty)
                      Expanded(
                        child: Text(
                          item.institutionName,
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (isAdmin)
                      IconButton(
                        tooltip: 'حذف من الأرشيف',
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.red),
                        onPressed: onDelete,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(item.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 14)),
                if (item.eventDate.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text('التاريخ: ${item.eventDate}',
                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ],
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(item.description,
                      style: const TextStyle(fontSize: 12.5, height: 1.45)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EducationalBranchFormSheet extends StatefulWidget {
  const _EducationalBranchFormSheet({
    required this.facility,
    required this.contentService,
    this.editing,
    this.onSaved,
  });

  final FacilityInfo facility;
  final VillageContentService? contentService;
  final VillageInstitution? editing;
  final ValueChanged<VillageInstitution>? onSaved;

  @override
  State<_EducationalBranchFormSheet> createState() =>
      _EducationalBranchFormSheetState();
}

class _EducationalBranchFormSheetState
    extends State<_EducationalBranchFormSheet> {
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.editing?.name ?? '');
  late final TextEditingController _stageCtrl =
      TextEditingController(text: widget.editing?.stage ?? '');
  late final TextEditingController _supervisorCtrl =
      TextEditingController(text: widget.editing?.supervisor ?? '');
  late final TextEditingController _phoneCtrl =
      TextEditingController(text: widget.editing?.phone ?? '');
  late final TextEditingController _deputyNameCtrl =
      TextEditingController(text: widget.editing?.deputyName ?? '');
  late final TextEditingController _deputyPhoneCtrl =
      TextEditingController(text: widget.editing?.deputyPhone ?? '');
  late final TextEditingController _hoursCtrl =
      TextEditingController(text: widget.editing?.workingHours ?? '');
  late final TextEditingController _capacityCtrl =
      TextEditingController(text: widget.editing?.capacity ?? '');
  late final TextEditingController _feesCtrl =
      TextEditingController(text: widget.editing?.fees ?? '');
  late final TextEditingController _locationCtrl =
      TextEditingController(text: widget.editing?.location ?? '');
  late final TextEditingController _descCtrl =
      TextEditingController(text: widget.editing?.description ?? '');

  late String _coverUrl = widget.editing?.imageUrl ?? '';
  late String _directorImageUrl = widget.editing?.directorImageUrl ?? '';
  late String _deputyImageUrl = widget.editing?.deputyImageUrl ?? '';
  late final List<EducationalStaffMember> _facultyMembers =
      List<EducationalStaffMember>.from(
          widget.editing?.facultyMembers ?? const []);

  bool _saving = false;
  bool _uploadingCover = false;
  bool _uploadingDirector = false;
  bool _uploadingDeputy = false;

  bool get _isAzhar => widget.facility.typeKey == InstitutionType.azhar;
  String get _directorLabel => _isAzhar ? 'شيخ المعهد' : 'مدير المدرسة';
  String get _deputyLabel => _isAzhar ? 'وكيل المعهد' : 'وكيل المدرسة';
  String get _classroomsLabel =>
      _isAzhar ? 'عدد الفصول والحلقات' : 'عدد الفصول الدراسية';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _stageCtrl.dispose();
    _supervisorCtrl.dispose();
    _phoneCtrl.dispose();
    _deputyNameCtrl.dispose();
    _deputyPhoneCtrl.dispose();
    _hoursCtrl.dispose();
    _capacityCtrl.dispose();
    _feesCtrl.dispose();
    _locationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    setState(() => _uploadingCover = true);
    try {
      final url = await pickAndUploadImage(context, current: _coverUrl);
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _coverUrl = url);
      }
    } finally {
      if (mounted) setState(() => _uploadingCover = false);
    }
  }

  Future<void> _pickDirectorPhoto() async {
    setState(() => _uploadingDirector = true);
    try {
      final url = await pickAndUploadImage(context, current: _directorImageUrl);
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _directorImageUrl = url);
      }
    } finally {
      if (mounted) setState(() => _uploadingDirector = false);
    }
  }

  Future<void> _pickDeputyPhoto() async {
    setState(() => _uploadingDeputy = true);
    try {
      final url = await pickAndUploadImage(context, current: _deputyImageUrl);
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _deputyImageUrl = url);
      }
    } finally {
      if (mounted) setState(() => _uploadingDeputy = false);
    }
  }

  Future<void> _addFacultyDialog() async {
    final nameCtrl = TextEditingController();
    final roleCtrl =
        TextEditingController(text: _isAzhar ? 'معلم / شيخ' : 'مدرس');
    final subjectCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    var photoUrl = '';
    var uploadingPhoto = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          surfaceTintColor: Theme.of(ctx).colorScheme.surface,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
          title: Text(_isAzhar
              ? 'إضافة عضو هيئة التدريس بالمعهد'
              : 'إضافة عضو هيئة التدريس بالمدرسة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: uploadingPhoto
                      ? null
                      : () async {
                          setDialogState(() => uploadingPhoto = true);
                          try {
                            final url = await pickAndUploadImage(ctx,
                                current: photoUrl);
                            if (url != null && url.isNotEmpty) {
                              setDialogState(() => photoUrl = url);
                            }
                          } finally {
                            setDialogState(() => uploadingPhoto = false);
                          }
                        },
                  icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                  label: Text(uploadingPhoto
                      ? 'جاري رفع الصورة...'
                      : (photoUrl.isNotEmpty
                          ? 'تم اختيار الصورة ✅'
                          : 'إضافة صورة شخصية')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'الاسم *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: roleCtrl,
                  decoration: const InputDecoration(
                      labelText: 'الصفة الوظيفية',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: subjectCtrl,
                  decoration: const InputDecoration(
                      labelText: 'التخصص / المادة',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'رقم الهاتف', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('إضافة')),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty && mounted) {
      setState(() {
        _facultyMembers.add(EducationalStaffMember(
          name: nameCtrl.text.trim(),
          roleTitle: roleCtrl.text.trim(),
          subject: subjectCtrl.text.trim(),
          phone: phoneCtrl.text.trim(),
          photoUrl: photoUrl,
        ));
      });
    }
    nameCtrl.dispose();
    roleCtrl.dispose();
    subjectCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      AppHelpers.showToast('يرجى كتابة اسم المنشأة الفرعية');
      return;
    }
    setState(() => _saving = true);
    try {
      final item = VillageInstitution(
        id: widget.editing?.id ?? '',
        name: _nameCtrl.text.trim(),
        type: widget.facility.typeKey,
        stage: _stageCtrl.text.trim(),
        supervisor: _supervisorCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        directorImageUrl: _directorImageUrl,
        deputyName: _deputyNameCtrl.text.trim(),
        deputyPhone: _deputyPhoneCtrl.text.trim(),
        deputyImageUrl: _deputyImageUrl,
        facultyMembers: List<EducationalStaffMember>.from(_facultyMembers),
        workingHours: _hoursCtrl.text.trim(),
        capacity: _capacityCtrl.text.trim(),
        fees: _feesCtrl.text.trim(),
        location: _locationCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        imageUrls: _coverUrl.isNotEmpty
            ? [_coverUrl]
            : (widget.editing?.imageUrls ?? const []),
        services: widget.editing?.services ?? const [],
      );
      await widget.contentService?.saveInstitution(item);
      widget.onSaved?.call(item);
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FacilityModalShell(
      title: widget.editing == null
          ? 'إضافة منشأة تعليمية'
          : 'تعديل المنشأة التعليمية',
      subtitle: widget.facility.title,
      color: widget.facility.color,
      icon: Icons.school_rounded,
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
                widget.editing == null
                    ? 'إضافة منشأة فرعية في ${widget.facility.title}'
                    : 'تعديل بيانات ${widget.editing!.name}',
                style: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploadingCover ? null : _pickCover,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(_uploadingCover
                          ? 'جاري الرفع...'
                          : (_coverUrl.isNotEmpty
                              ? 'تغيير صورة الواجهة ✅'
                              : 'صورة الواجهة')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploadingDirector ? null : _pickDirectorPhoto,
                      icon: const Icon(Icons.person_pin_outlined, size: 18),
                      label: Text(_uploadingDirector
                          ? 'جاري الرفع...'
                          : (_directorImageUrl.isNotEmpty
                              ? 'صورة $_directorLabel ✅'
                              : 'صورة $_directorLabel')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _uploadingDeputy ? null : _pickDeputyPhoto,
                icon: const Icon(Icons.badge_outlined, size: 18),
                label: Text(_uploadingDeputy
                    ? 'جاري الرفع...'
                    : (_deputyImageUrl.isNotEmpty
                        ? 'صورة $_deputyLabel ✅'
                        : 'صورة $_deputyLabel')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: _isAzhar ? 'اسم المعهد *' : 'اسم المدرسة *',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _stageCtrl,
                decoration: const InputDecoration(
                  labelText: 'المرحلة الدراسية (ابتدائي / إعدادي...)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _supervisorCtrl,
                      decoration: InputDecoration(
                        labelText: 'اسم $_directorLabel',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'هاتف $_directorLabel',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _deputyNameCtrl,
                      decoration: InputDecoration(
                        labelText: 'اسم $_deputyLabel',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _deputyPhoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'هاتف $_deputyLabel',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _hoursCtrl,
                decoration: const InputDecoration(
                  labelText: 'مواعيد الدراسة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _capacityCtrl,
                      decoration: InputDecoration(
                        labelText: _classroomsLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _feesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'المصروفات',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _locationCtrl,
                decoration: const InputDecoration(
                  labelText: 'العنوان داخل القرية',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'نبذة وتفاصيل',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isAzhar
                          ? 'المعلمون والشيوخ (${_facultyMembers.length})'
                          : 'أعضاء هيئة التدريس (${_facultyMembers.length})',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _addFacultyDialog,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                    label: const Text('إضافة عضو'),
                  ),
                ],
              ),
              if (_facultyMembers.isNotEmpty)
                ..._facultyMembers.asMap().entries.map((e) {
                  final idx = e.key;
                  final m = e.value;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor:
                          widget.facility.color.withValues(alpha: 0.12),
                      backgroundImage: m.photoUrl.isNotEmpty
                          ? CachedNetworkImageProvider(m.photoUrl)
                          : null,
                      child: m.photoUrl.isEmpty
                          ? Icon(Icons.person_outline_rounded,
                              size: 16, color: widget.facility.color)
                          : null,
                    ),
                    title: Text(m.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12.5)),
                    subtitle: Text(
                      [
                        if (m.roleTitle.isNotEmpty) m.roleTitle,
                        if (m.subject.isNotEmpty) m.subject,
                        if (m.phone.isNotEmpty) m.phone,
                      ].join(' • '),
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.red, size: 18),
                      onPressed: () =>
                          setState(() => _facultyMembers.removeAt(idx)),
                    ),
                  );
                }),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.facility.color,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'جاري الحفظ...' : 'حفظ المنشأة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArchiveUploadSheet extends StatefulWidget {
  const _ArchiveUploadSheet({
    required this.facilityType,
    required this.color,
    required this.branches,
    required this.archiveService,
    this.initialBranch,
  });

  final String facilityType;
  final Color color;
  final List<VillageInstitution> branches;
  final InstitutionArchiveService archiveService;
  final VillageInstitution? initialBranch;

  @override
  State<_ArchiveUploadSheet> createState() => _ArchiveUploadSheetState();
}

class _ArchiveUploadSheetState extends State<_ArchiveUploadSheet> {
  late VillageInstitution _selectedBranch =
      widget.initialBranch ?? widget.branches.first;
  InstitutionArchiveCategory _category = InstitutionArchiveCategory.memorial;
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
      AppHelpers.showToast('يرجى كتابة عنوان الصورة أو الفعالية');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.archiveService.addArchiveItem(
        InstitutionArchiveItem(
          institutionId: _selectedBranch.id,
          institutionName: _selectedBranch.name,
          facilityType: widget.facilityType,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          category: _category,
          eventDate: _dateCtrl.text.trim(),
          imageUrl: _imageUrl,
        ),
      );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FacilityModalShell(
      title: 'إضافة عنصر للأرشيف',
      subtitle: 'وثّق صورة أو فعالية للمنشأة التعليمية',
      color: widget.color,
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
              const Text(
                'إضافة للأرشيف والفاعليات 📸',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              if (widget.branches.length > 1) ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedBranch.id,
                  decoration: const InputDecoration(
                    labelText: 'المنشأة الفرعية',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.branches
                      .map((b) =>
                          DropdownMenuItem(value: b.id, child: Text(b.name)))
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    setState(() {
                      _selectedBranch =
                          widget.branches.firstWhere((b) => b.id == id);
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],
              DropdownButtonFormField<InstitutionArchiveCategory>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'التصنيف',
                  border: OutlineInputBorder(),
                ),
                items: InstitutionArchiveCategory.values
                    .map((c) =>
                        DropdownMenuItem(value: c, child: Text(c.labelArabic)))
                    .toList(),
                onChanged: (c) {
                  if (c != null) setState(() => _category = c);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'عنوان الصورة أو الفعالية *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _dateCtrl,
                decoration: const InputDecoration(
                  labelText: 'تاريخ الفعالية / السنة (اختياري)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'وصف مختصر',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _uploading ? null : _pickImage,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(_uploading
                    ? 'جاري رفع الصورة...'
                    : (_imageUrl.isNotEmpty
                        ? 'تم إرفاق الصورة ✅ (تغيير)'
                        : 'اختر صورة من المعرض')),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.color,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: (_saving || _uploading) ? null : _save,
                child: Text(_saving ? 'جاري الحفظ...' : 'نشر في الأرشيف'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.color});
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
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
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
        border: Border.all(color: color.withValues(alpha: 0.25)),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: Colors.grey),
          const SizedBox(width: 8),
          Text('$label: ',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

const List<String> _kSchoolGrades = [
  'الأول الابتدائي',
  'الثاني الابتدائي',
  'الثالث الابتدائي',
  'الرابع الابتدائي',
  'الخامس الابتدائي',
  'السادس الابتدائي',
  'الأول الإعدادي',
  'الثاني الإعدادي',
  'الثالث الإعدادي',
  'الأول الثانوي',
  'الثاني الثانوي',
  'الثالث الثانوي',
];

const List<String> _kAzharGrades = [
  'الأول الابتدائي الأزهري',
  'الثاني الابتدائي الأزهري',
  'الثالث الابتدائي الأزهري',
  'الرابع الابتدائي الأزهري',
  'الخامس الابتدائي الأزهري',
  'السادس الابتدائي الأزهري',
  'الأول الإعدادي الأزهري',
  'الثاني الإعدادي الأزهري',
  'الثالث الإعدادي الأزهري',
  'الأول الثانوي الأزهري',
  'الثاني الثانوي الأزهري',
  'الثالث الثانوي الأزهري',
];

const List<String> _kHonorRanks = [
  'الأول',
  'الأول مكرر',
  'الثاني',
  'الثاني مكرر',
  'الثالث',
  'الثالث مكرر',
  'الرابع',
  'الرابع مكرر',
  'الخامس',
  'الخامس مكرر',
];

class _HonorStageStyle {
  const _HonorStageStyle({
    required this.primary,
    required this.secondary,
    required this.cardTint,
    required this.stageLabel,
    required this.icon,
    required this.badgeLabel,
  });

  final Color primary;
  final Color secondary;
  final Color cardTint;
  final String stageLabel;
  final IconData icon;
  final String badgeLabel;
}

_HonorStageStyle _stageStyleForGrade(String gradeLevel,
    {Color fallback = Colors.amber}) {
  if (gradeLevel.contains('ابتدائي')) {
    return const _HonorStageStyle(
      primary: Color(0xFF0F766E),
      secondary: Color(0xFF14B8A6),
      cardTint: Color(0xFFF0FDFA),
      stageLabel: 'المرحلة الابتدائية',
      icon: Icons.auto_stories_rounded,
      badgeLabel: 'نجم الابتدائي',
    );
  }
  if (gradeLevel.contains('إعدادي')) {
    return const _HonorStageStyle(
      primary: Color(0xFF1D4ED8),
      secondary: Color(0xFF3B82F6),
      cardTint: Color(0xFFEFF6FF),
      stageLabel: 'المرحلة الإعدادية',
      icon: Icons.workspace_premium_rounded,
      badgeLabel: 'متفوق الإعدادي',
    );
  }
  if (gradeLevel.contains('ثانوي')) {
    return const _HonorStageStyle(
      primary: Color(0xFF7C3AED),
      secondary: Color(0xFFA855F7),
      cardTint: Color(0xFFF5F3FF),
      stageLabel: 'المرحلة الثانوية',
      icon: Icons.military_tech_rounded,
      badgeLabel: 'أوائل الثانوي',
    );
  }
  return _HonorStageStyle(
    primary: fallback,
    secondary: Colors.amber.shade700,
    cardTint: const Color(0xFFFFFBEB),
    stageLabel: 'لوحة المتفوقين',
    icon: Icons.emoji_events_rounded,
    badgeLabel: 'متفوق',
  );
}

int _rankSortOrder(String rank) {
  final exact = _kHonorRanks.indexOf(rank.trim());
  if (exact != -1) return exact;
  final r = rank.trim();
  if (r.contains('الأول')) return r.contains('مكرر') ? 1 : 0;
  if (r.contains('الثاني')) return r.contains('مكرر') ? 3 : 2;
  if (r.contains('الثالث')) return r.contains('مكرر') ? 5 : 4;
  if (r.contains('الرابع')) return r.contains('مكرر') ? 7 : 6;
  if (r.contains('الخامس')) return r.contains('مكرر') ? 9 : 8;
  return 99;
}

class _HonorStudentCard extends StatelessWidget {
  const _HonorStudentCard({
    required this.item,
    required this.stageStyle,
    required this.isAdmin,
    required this.onTap,
    required this.onShare,
    required this.onDelete,
  });

  final InstitutionHonorItem item;
  final _HonorStageStyle stageStyle;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = stageStyle.primary;
    return Material(
      color: isDark ? theme.colorScheme.surface : stageStyle.cardTint,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.4)),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: item.photoUrl.isNotEmpty
                        ? () => _showFullScreenImage(
                              context,
                              item.photoUrl,
                              title: item.studentName,
                            )
                        : null,
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [stageStyle.primary, stageStyle.secondary],
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 27,
                        backgroundColor: Colors.white,
                        backgroundImage: item.photoUrl.isNotEmpty
                            ? CachedNetworkImageProvider(item.photoUrl)
                            : null,
                        child: item.photoUrl.isEmpty
                            ? Icon(stageStyle.icon, size: 26, color: accent)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.studentName,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.gradeLevel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'مشاركة تفوق الطالب',
                    icon: Icon(Icons.share_rounded, color: accent, size: 20),
                    onPressed: onShare,
                  ),
                  if (isAdmin)
                    IconButton(
                      tooltip: 'حذف',
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.red, size: 20),
                      onPressed: onDelete,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (item.rank.isNotEmpty)
                    _MiniTag(
                        label: '🏅 ${item.rank}', color: Colors.amber.shade900),
                  if (item.percentage.isNotEmpty)
                    _MiniTag(
                        label: '📊 ${item.percentage}',
                        color: Colors.green.shade700),
                  if (item.score.isNotEmpty)
                    _MiniTag(label: '📝 الدرجة: ${item.score}', color: accent),
                  if (item.academicYear.isNotEmpty)
                    _MiniTag(
                        label: '📅 ${item.academicYear}',
                        color: Colors.blueGrey.shade700),
                  if (item.monthOrTerm.isNotEmpty)
                    _MiniTag(
                        label: item.monthOrTerm,
                        color: Colors.deepPurple.shade600),
                ],
              ),
              if (item.notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  item.notes,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HonorStudentDetailSheet extends StatelessWidget {
  const _HonorStudentDetailSheet({
    required this.student,
    required this.branch,
    required this.stageStyle,
    required this.deepLink,
  });

  final InstitutionHonorItem student;
  final VillageInstitution branch;
  final _HonorStageStyle stageStyle;
  final String deepLink;

  @override
  Widget build(BuildContext context) {
    return FacilityModalShell(
      title: 'بطاقة المتفوق',
      subtitle: '${student.studentName} • ${branch.name}',
      color: stageStyle.primary,
      icon: Icons.emoji_events_rounded,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              _HonorShareCardWidget(
                student: student,
                branch: branch,
                stageStyle: stageStyle,
                onPhotoTap: student.photoUrl.isNotEmpty
                    ? () => _showFullScreenImage(
                          context,
                          student.photoUrl,
                          title: student.studentName,
                        )
                    : null,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: stageStyle.primary,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: () => _shareHonorCard(
                        context,
                        student: student,
                        branch: branch,
                        stageStyle: stageStyle,
                        deepLink: deepLink,
                      ),
                      icon: const Icon(Icons.share_rounded, size: 19),
                      label: const Text('مشاركة بطاقة المتفوق 📸',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HonorShareCardWidget extends StatelessWidget {
  const _HonorShareCardWidget({
    required this.student,
    required this.branch,
    required this.stageStyle,
    this.onPhotoTap,
    this.showShareFooter = false,
  });

  final InstitutionHonorItem student;
  final VillageInstitution branch;
  final _HonorStageStyle stageStyle;
  final VoidCallback? onPhotoTap;
  final bool showShareFooter;

  @override
  Widget build(BuildContext context) {
    final isPrimary = student.gradeLevel.contains('ابتدائي');
    final isPrep = student.gradeLevel.contains('إعدادي');
    final frameRadius = isPrimary ? 56.0 : (isPrep ? 24.0 : 16.0);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            stageStyle.primary.withValues(alpha: 0.14),
            Colors.white,
            stageStyle.secondary.withValues(alpha: 0.1),
          ],
        ),
        border: Border.all(
          color: stageStyle.primary.withValues(alpha: 0.45),
          width: 2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [stageStyle.primary, stageStyle.secondary],
              ),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Column(
              children: [
                Text(
                  'لوحة المتفوقين — ${branch.name}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    stageStyle.stageLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              children: [
                GestureDetector(
                  onTap: onPhotoTap,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(frameRadius + 6),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          stageStyle.primary,
                          Colors.amber.shade600,
                          stageStyle.secondary,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: stageStyle.primary.withValues(alpha: 0.25),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(frameRadius + 3),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(frameRadius),
                        child: SizedBox(
                          width: 112,
                          height: 112,
                          child: student.photoUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: student.photoUrl,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => Icon(
                                    stageStyle.icon,
                                    size: 52,
                                    color: stageStyle.primary,
                                  ),
                                )
                              : ColoredBox(
                                  color: stageStyle.cardTint,
                                  child: Icon(
                                    stageStyle.icon,
                                    size: 52,
                                    color: stageStyle.primary,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  student.studentName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  student.gradeLevel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: stageStyle.primary,
                  ),
                ),
                if (student.rank.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.amber.shade400),
                    ),
                    child: Text(
                      '🏅 المركز: ${student.rank}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (student.percentage.isNotEmpty)
                      Expanded(
                        child: _ReportStatTile(
                          label: 'النسبة المئوية',
                          value: student.percentage,
                          color: Colors.green.shade700,
                        ),
                      ),
                    if (student.percentage.isNotEmpty &&
                        student.score.isNotEmpty)
                      const SizedBox(width: 8),
                    if (student.score.isNotEmpty)
                      Expanded(
                        child: _ReportStatTile(
                          label: 'المجموع / الدرجة',
                          value: student.score,
                          color: stageStyle.primary,
                        ),
                      ),
                  ],
                ),
                if (student.academicYear.isNotEmpty ||
                    student.monthOrTerm.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (student.academicYear.isNotEmpty)
                        Expanded(
                          child: _ReportStatTile(
                            label: 'العام الدراسي',
                            value: student.academicYear,
                            color: Colors.blueGrey.shade700,
                          ),
                        ),
                      if (student.academicYear.isNotEmpty &&
                          student.monthOrTerm.isNotEmpty)
                        const SizedBox(width: 8),
                      if (student.monthOrTerm.isNotEmpty)
                        Expanded(
                          child: _ReportStatTile(
                            label: 'الفترة / الترم',
                            value: student.monthOrTerm,
                            color: Colors.deepPurple.shade700,
                          ),
                        ),
                    ],
                  ),
                ],
                if (student.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: stageStyle.cardTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: stageStyle.primary.withValues(alpha: 0.25)),
                    ),
                    child: Text(
                      student.notes,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
                if (showShareFooter) ...[
                  const SizedBox(height: 14),
                  Divider(color: stageStyle.primary.withValues(alpha: 0.25)),
                  const SizedBox(height: 6),
                  Text(
                    'تمت المشاركة من تطبيق قرية أبودشيشة - لوحة المتفوقين - ${branch.name}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: stageStyle.primary,
                    ),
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

class _ReportStatTile extends StatelessWidget {
  const _ReportStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _shareHonorCard(
  BuildContext context, {
  required InstitutionHonorItem student,
  required VillageInstitution branch,
  required _HonorStageStyle stageStyle,
  required String deepLink,
}) async {
  final shareText = [
    'تمت المشاركة من تطبيق قرية أبودشيشة - لوحة المتفوقين - ${branch.name}',
    'الطالب المتفوق: ${student.studentName}',
    'الصف الدراسي: ${student.gradeLevel}',
    if (student.rank.isNotEmpty) 'الترتيب: ${student.rank}',
    if (student.score.isNotEmpty) 'الدرجة: ${student.score}',
    if (student.percentage.isNotEmpty) 'النسبة المئوية: ${student.percentage}',
    'العام الدراسي: ${student.academicYear}${student.monthOrTerm.isNotEmpty ? " (${student.monthOrTerm})" : ""}',
    deepLink,
  ].join('\n');

  final overlay = Overlay.maybeOf(context);
  if (overlay == null) {
    await ShareService.shareContent(
      title: 'تفوق الطالب ${student.studentName} — ${branch.name}',
      body: shareText,
      imageUrls: student.photoUrl.isNotEmpty ? [student.photoUrl] : const [],
      link: deepLink,
    );
    return;
  }

  if (student.photoUrl.isNotEmpty) {
    try {
      await precacheImage(
        CachedNetworkImageProvider(student.photoUrl),
        context,
      ).timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  final boundaryKey = GlobalKey();
  const cardWidth = 380.0;
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: -cardWidth * 2,
      top: 0,
      width: cardWidth,
      child: Material(
        color: Colors.transparent,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: boundaryKey,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: _HonorShareCardWidget(
                student: student,
                branch: branch,
                stageStyle: stageStyle,
                showShareFooter: true,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  try {
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    final renderObject = boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (renderObject == null) {
      throw StateError('Honor share card boundary unavailable');
    }
    final image = await renderObject.toImage(pixelRatio: 2.5);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to encode honor card image');
    }
    final bytes = byteData.buffer.asUint8List();
    if (!kIsWeb) {
      final tempDir = await getTemporaryDirectory();
      final file = File(
          '${tempDir.path}/honor_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(text: shareText, files: [XFile(file.path)]),
      );
    } else {
      await SharePlus.instance.share(
        ShareParams(
          text: shareText,
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'image/png',
              name: 'honor_${student.id}.png',
            ),
          ],
        ),
      );
    }
  } catch (_) {
    await ShareService.shareContent(
      title: 'تفوق الطالب ${student.studentName} — ${branch.name}',
      body: shareText,
      imageUrls: student.photoUrl.isNotEmpty ? [student.photoUrl] : const [],
      link: deepLink,
    );
  } finally {
    entry.remove();
  }
}

class _HonorStudentSheet extends StatefulWidget {
  const _HonorStudentSheet({
    required this.branch,
    required this.facilityType,
    required this.color,
    required this.eduService,
  });

  final VillageInstitution branch;
  final String facilityType;
  final Color color;
  final InstitutionEducationalService? eduService;

  @override
  State<_HonorStudentSheet> createState() => _HonorStudentSheetState();
}

class _HonorStudentSheetState extends State<_HonorStudentSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _yearCtrl =
      TextEditingController(text: '${DateTime.now().year}');
  final TextEditingController _termCtrl = TextEditingController();
  final TextEditingController _scoreCtrl = TextEditingController();
  final TextEditingController _percentCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  bool get _isAzhar => widget.facilityType == InstitutionType.azhar;
  List<String> get _gradeOptions => _isAzhar ? _kAzharGrades : _kSchoolGrades;

  late String _selectedGrade = _gradeOptions.first;
  String _selectedRank = _kHonorRanks.first;
  String _photoUrl = '';
  bool _uploading = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _yearCtrl.dispose();
    _termCtrl.dispose();
    _scoreCtrl.dispose();
    _percentCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    setState(() => _uploading = true);
    try {
      final url = await pickAndUploadImage(context, current: _photoUrl);
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _photoUrl = url);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty || _selectedGrade.trim().isEmpty) {
      AppHelpers.showToast('يرجى إدخال اسم الطالب والصف الدراسي');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.eduService?.addHonor(
        InstitutionHonorItem(
          institutionId: widget.branch.id,
          institutionName: widget.branch.name,
          facilityType: widget.facilityType,
          studentName: _nameCtrl.text.trim(),
          gradeLevel: _selectedGrade,
          academicYear: _yearCtrl.text.trim(),
          monthOrTerm: _termCtrl.text.trim(),
          score: _scoreCtrl.text.trim(),
          percentage: _percentCtrl.text.trim(),
          rank: _selectedRank,
          photoUrl: _photoUrl,
          notes: _notesCtrl.text.trim(),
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
              'إضافة طالب للوحة المتفوقين — ${widget.branch.name}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _uploading ? null : _pickPhoto,
              icon: const Icon(Icons.add_a_photo_rounded, size: 18),
              label: Text(_uploading
                  ? 'جاري رفع الصورة...'
                  : (_photoUrl.isNotEmpty
                      ? 'تم اختيار صورة الطالب ✅'
                      : 'اختيار صورة الطالب')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم الطالب *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _selectedGrade,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'الصف الدراسي *',
                border: OutlineInputBorder(),
              ),
              items: _gradeOptions
                  .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedGrade = v);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _yearCtrl,
                    decoration: const InputDecoration(
                      labelText: 'السنة / العام الدراسي',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _termCtrl,
                    decoration: const InputDecoration(
                      labelText: 'الشهر / الترم',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _scoreCtrl,
                    decoration: const InputDecoration(
                      labelText: 'المجموع / الدرجات',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _percentCtrl,
                    decoration: const InputDecoration(
                      labelText: 'النسبة المئوية (99%)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _selectedRank,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'الترتيب *',
                border: OutlineInputBorder(),
              ),
              items: _kHonorRanks
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedRank = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظة أو كلمة تهنئة',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: widget.color,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'جاري الحفظ...' : 'حفظ في لوحة المتفوقين'),
            ),
          ],
        ),
      ),
    );
  }
}

/// شاشة فتح المدرسة أو المعهد مباشرة عبر الرابط المشارك (`/educational-branch?id=...&type=...`).
class EducationalBranchDeepLinkScreen extends StatelessWidget {
  const EducationalBranchDeepLinkScreen({
    super.key,
    required this.branchId,
    required this.facilityType,
  });

  final String branchId;
  final String facilityType;

  @override
  Widget build(BuildContext context) {
    final facility = kVillageFacilities.firstWhere(
      (f) => f.typeKey == facilityType,
      orElse: () => kVillageFacilities.firstWhere(
        (f) => f.typeKey == InstitutionType.schools,
      ),
    );

    return StreamBuilder<List<VillageInstitution>>(
      stream: VillageContentService().watchInstitutions().map(
          (list) => list.where((i) => i.type == facility.typeKey).toList()),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Scaffold(
            appBar: QurityAppBar(title: 'جاري التحميل...'),
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final list = snap.data ?? const <VillageInstitution>[];
        final match = list.where((b) => b.id == branchId).toList();
        if (match.isEmpty) {
          return EducationalInstitutionScreen(facility: facility);
        }
        return EducationalBranchDetailScreen(
          facility: facility,
          branch: match.first,
        );
      },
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
