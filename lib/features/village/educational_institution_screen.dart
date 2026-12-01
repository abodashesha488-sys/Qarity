import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/utils/helpers.dart';
import '../../core/utils/launch_link.dart';
import '../../models/institution_archive_model.dart';
import '../../models/village_content_models.dart';
import '../../services/image_upload_service.dart';
import '../../services/institution_archive_service.dart';
import '../../services/share_service.dart';
import '../../services/village_content_service.dart';
import '../../widgets/qurity_app_bar.dart';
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
    this.isAdminOverride,
  });

  final FacilityInfo facility;
  final VillageContentService? contentService;
  final InstitutionArchiveService? archiveService;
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
  late final TabController _tabController =
      TabController(length: 2, vsync: this);

  bool _isAdmin = false;
  String _selectedStage = 'الكل';
  String _selectedArchiveBranchId = 'all';
  String _selectedArchiveCategory = 'all';

  bool get _isAzhar => widget.facility.typeKey == InstitutionType.azhar;
  String get _branchSingular => _isAzhar ? 'معهد' : 'مدرسة';
  String get _branchesTitle =>
      _isAzhar ? 'المعاهد الدينية الفرعية' : 'المدارس الفرعية';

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
      if (mounted) setState(() => _isAdmin = ok);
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
      body: StreamBuilder<List<VillageInstitution>>(
        stream: institutionsStream,
        builder: (context, instSnap) {
          final allInst = instSnap.data ?? const <VillageInstitution>[];
          final branches = allInst
              .where((i) => i.type == widget.facility.typeKey)
              .toList();

          return StreamBuilder<List<InstitutionArchiveItem>>(
            stream:
                _archiveService.watchByFacilityType(widget.facility.typeKey),
            builder: (context, archSnap) {
              final archives =
                  archSnap.data ?? const <InstitutionArchiveItem>[];

              return Column(
                children: [
                  _buildHeroBanner(
                    theme: theme,
                    color: color,
                    branchesCount: branches.length,
                    archivesCount: archives.length,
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
                        Tab(text: '$_branchesTitle (${branches.length})'),
                        Tab(text: 'الأرشيف والفاعليات (${archives.length})'),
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
      ),
    );
  }

  Widget _buildHeroBanner({
    required ThemeData theme,
    required Color color,
    required int branchesCount,
    required int archivesCount,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [color, Color.lerp(color, Colors.black, 0.28) ?? color],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(widget.facility.icon, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.facility.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isAzhar
                          ? 'منظومة المعاهد الأزهرية الشريفة بقرية أبودشيشة'
                          : 'منظومة التعليم العام والأساسي بقرية أبودشيشة',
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
          const SizedBox(height: 10),
          Text(
            widget.facility.description,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              height: 1.45,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _EduBadge(
                icon: Icons.apartment_rounded,
                label: '$branchesCount $_branchesTitle',
              ),
              _EduBadge(
                icon: Icons.photo_library_outlined,
                label: '$archivesCount صورة وفعالية',
              ),
              _EduBadge(
                icon: Icons.schedule_rounded,
                label: widget.facility.workingHours,
              ),
            ],
          ),
        ],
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
                isAdmin: _isAdmin,
                onOpenDetail: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EducationalBranchDetailScreen(
                        facility: widget.facility,
                        branch: branch,
                        contentService: _contentService,
                        archiveService: _archiveService,
                        isAdminOverride: _isAdmin,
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
    this.isAdminOverride,
  });

  final FacilityInfo facility;
  final VillageInstitution branch;
  final VillageContentService? contentService;
  final InstitutionArchiveService? archiveService;
  final bool? isAdminOverride;

  @override
  State<EducationalBranchDetailScreen> createState() =>
      _EducationalBranchDetailScreenState();
}

class _EducationalBranchDetailScreenState
    extends State<EducationalBranchDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: 2, vsync: this);
  late final InstitutionArchiveService _archiveService =
      widget.archiveService ?? InstitutionArchiveService();
  String _selectedCat = 'all';

  bool get _isAdmin => widget.isAdminOverride ?? false;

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
    final b = widget.branch;

    return Scaffold(
      appBar: QurityAppBar(
        title: b.name,
        actions: [
          IconButton(
            tooltip: 'مشاركة',
            icon: const Icon(Icons.share_rounded),
            onPressed: () {
              ShareService.shareContent(
                title: b.name,
                body:
                    '${b.description}\nالعنوان: ${b.location}\n${b.phone.isNotEmpty ? "الهاتف: ${b.phone}" : ""}',
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<InstitutionArchiveItem>>(
        stream: _archiveService.watchByInstitution(b.id),
        builder: (context, archSnap) {
          final archives = archSnap.data ?? const <InstitutionArchiveItem>[];
          return Column(
            children: [
              // ترويسة المنشأة الفرعية
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      color,
                      Color.lerp(color, Colors.black, 0.28) ?? color,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: b.imageUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: b.imageUrl,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                            )
                          : Container(
                              width: 64,
                              height: 64,
                              color: Colors.white.withValues(alpha: 0.16),
                              child: Icon(widget.facility.icon,
                                  color: Colors.white, size: 32),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (b.stage.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              'المرحلة: ${b.stage}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          if (b.supervisor.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'الإدارة: ${b.supervisor}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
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
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                  tabs: [
                    const Tab(text: 'البيانات والتواصل 📋'),
                    Tab(text: 'أرشيف المنشأة (${archives.length}) 📸'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildBranchInfoTab(theme, color, b),
                    _buildBranchArchiveTab(theme, color, b, archives),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBranchInfoTab(
      ThemeData theme, Color color, VillageInstitution b) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (b.description.isNotEmpty) ...[
          _DetailCard(
            title: 'نبذة عن المنشأة',
            icon: Icons.info_outline_rounded,
            color: color,
            child: Text(b.description,
                style: const TextStyle(fontSize: 13, height: 1.55)),
          ),
          const SizedBox(height: 12),
        ],
        _DetailCard(
          title: 'البيانات الأساسية والتواصل',
          icon: Icons.contact_phone_outlined,
          color: color,
          child: Column(
            children: [
              if (b.supervisor.isNotEmpty)
                _InfoRow(
                    icon: Icons.person_outline,
                    label: 'المدير / المسؤول',
                    value: b.supervisor),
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
                    label: 'الفصول / السعة',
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
        if (_isAdmin) ...[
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
                  isAdmin: _isAdmin,
                  onDelete: () => _archiveService.deleteArchiveItem(item.id),
                ),
              )),
      ],
    );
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
            CachedNetworkImage(
              imageUrl: item.imageUrl,
              height: 190,
              width: double.infinity,
              fit: BoxFit.cover,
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
  });

  final FacilityInfo facility;
  final VillageContentService? contentService;
  final VillageInstitution? editing;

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
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _stageCtrl.dispose();
    _supervisorCtrl.dispose();
    _phoneCtrl.dispose();
    _hoursCtrl.dispose();
    _capacityCtrl.dispose();
    _feesCtrl.dispose();
    _locationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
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
        workingHours: _hoursCtrl.text.trim(),
        capacity: _capacityCtrl.text.trim(),
        fees: _feesCtrl.text.trim(),
        location: _locationCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        imageUrls: widget.editing?.imageUrls ?? const [],
        services: widget.editing?.services ?? const [],
      );
      await widget.contentService?.saveInstitution(item);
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
              widget.editing == null
                  ? 'إضافة منشأة فرعية في ${widget.facility.title}'
                  : 'تعديل بيانات ${widget.editing!.name}',
              style:
                  const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم المدرسة / المعهد *',
                border: OutlineInputBorder(),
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
            TextField(
              controller: _supervisorCtrl,
              decoration: const InputDecoration(
                labelText: 'المدير / شيخ المعهد',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف للتواصل',
                border: OutlineInputBorder(),
              ),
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
                    decoration: const InputDecoration(
                      labelText: 'الفصول / السعة',
                      border: OutlineInputBorder(),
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
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final url = await ImageUploadService().uploadImage(bytes);
      if (url.isNotEmpty && mounted) setState(() => _imageUrl = url);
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
    );
  }
}

class _EduBadge extends StatelessWidget {
  const _EduBadge({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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
