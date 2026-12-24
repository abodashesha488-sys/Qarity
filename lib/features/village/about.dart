import 'package:async/async.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/helpers.dart';
import '../../models/data_models.dart';
import '../../models/village_content_models.dart';
import '../../routes/app_routes.dart';
import '../../services/share_service.dart';
import '../../services/village_content_service.dart';
import '../../services/village_extended_service.dart';
import '../../services/village_info_service.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/offline_stream_builder.dart';
import '../../widgets/qurity_app_bar.dart';
import 'about_archive_tab.dart';
import 'about_contribute_tab.dart';
import 'about_history_tab.dart';
import 'about_overview_tab.dart';
import 'about_people_tab.dart';
import 'about_widgets.dart';
import 'village_content_admin.dart';

/// «تعرف على القرية» — الموسوعة الرقمية الموحدة لقرية أبودشيشة:
/// تصميم عصري متكامل يجمع كل تاريخ القرية وعائلاتها وأعلامها ومعالمها
/// وأرشيفها وبوابة توثيق الأهالي في شاشة واحدة سلسة بلا تشتيت.
class VillageScreen extends StatefulWidget {
  const VillageScreen({
    super.key,
    this.initialTab = 'all',
    this.infoService,
    this.contentService,
    this.extendedService,
    this.isAdminOverride,
  });

  final String initialTab;
  final VillageInfoService? infoService;
  final VillageContentService? contentService;
  final VillageExtendedService? extendedService;
  final bool? isAdminOverride;

  @override
  State<VillageScreen> createState() => _VillageScreenState();
}

class _VillageScreenState extends State<VillageScreen>
    with SingleTickerProviderStateMixin {
  late final VillageInfoService _infoService =
      widget.infoService ?? VillageInfoService();
  late final VillageContentService _contentService =
      widget.contentService ?? VillageContentService();
  late final VillageExtendedService _extService =
      widget.extendedService ?? VillageExtendedService();

  late final TabController _tabController = TabController(
    length: 5,
    vsync: this,
    initialIndex: _initialTabIndex(widget.initialTab),
  );

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _isAdmin = false;

  static int _initialTabIndex(String initialTab) {
    switch (initialTab) {
      case 'story':
        return 1;
      case 'people':
        return 2;
      case 'landmarks':
      case 'videos':
      case 'heritage':
        return 3;
      default:
        return 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _infoService.seedIfEmpty().catchError((_) {});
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
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = kVillageAboutColor;

    return Scaffold(
      appBar: QurityAppBar(
        title: 'تعرف على القرية',
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'إدارة محتوى القرية',
              icon: const Icon(Icons.admin_panel_settings_rounded),
              onPressed: () => _openAdminHubSheet(context),
            ),
          IconButton(
            tooltip: 'مشاركة بطاقة القرية',
            icon: const Icon(Icons.share_rounded),
            onPressed: () {
              ShareService.shareContent(
                title: 'قرية أبودشيشة — موسوعة القرية الرقمية 🏡',
                body:
                    'تعرّف على تاريخ قرية أبودشيشة، عائلاتها، أعلامها، معالمها، وأرشيفها عبر تطبيق قرية أبودشيشة.',
              );
            },
          ),
        ],
      ),
      body: OfflineStreamBuilder<VillageInfo?>(
        stream: _infoService.getInfoStream(),
        cacheFirst: false,
        progressBuilder: (context) => const AboutLoading(),
        onlineBuilder: (context, infoSnap) {
          final info = infoSnap.data;
          return Column(
            children: [
              _buildHeroHeader(theme, color, info),
              _buildSearchBar(theme, color),
              if (_searchQuery.isNotEmpty)
                Expanded(child: _buildInstantSearchResults(theme, color, info))
              else ...[
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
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
                    tabs: const [
                      Tab(text: 'بطاقة القرية 🏡'),
                      Tab(text: 'التاريخ والتطور 📜'),
                      Tab(text: 'الأعلام والعائلات 👥'),
                      Tab(text: 'المعالم والأرشيف 📸'),
                      Tab(text: 'شارك في التوثيق ✍️'),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      AboutOverviewTab(
                        info: info,
                        color: color,
                        contentService: _contentService,
                        extService: _extService,
                        isAdmin: _isAdmin,
                      ),
                      AboutHistoryTab(
                        color: color,
                        contentService: _contentService,
                        extService: _extService,
                        isAdmin: _isAdmin,
                      ),
                      AboutPeopleTab(
                        color: color,
                        extService: _extService,
                        isAdmin: _isAdmin,
                      ),
                      AboutArchiveTab(
                        color: color,
                        contentService: _contentService,
                        extService: _extService,
                        isAdmin: _isAdmin,
                      ),
                      AboutContributeTab(
                        color: color,
                        extService: _extService,
                        isAdmin: _isAdmin,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
        cacheBuilder: (context) => const AboutLoading(),
        errorBuilder: (context, error, stack) => AboutError(
          message: 'تعذّر تحميل محتوى القرية',
          onRetry: () => setState(() {}),
        ),
      ),
    );
  }

  Widget _buildHeroHeader(
      ThemeData theme, Color color, VillageInfo? info) {
    final cover = info?.archive.isNotEmpty == true ? info!.archive.first : '';
    final title = (info?.name.trim().isNotEmpty == true)
        ? info!.name.trim()
        : 'قرية أبودشيشة';
    final adminPlace = (info?.administrative.trim().isNotEmpty == true)
        ? info!.administrative.trim()
        : 'مركز بلقاس • محافظة الدقهلية';

    return GestureDetector(
      onTap: cover.isNotEmpty
          ? () => AppImageViewer.showSingle(context, cover, title: title)
          : null,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        height: 148,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              color,
              Color.lerp(color, Colors.black, 0.35) ?? color,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover.isNotEmpty)
              CachedNetworkImage(
                imageUrl: cover,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) =>
                    Image.asset('assets/images/0.jpg', fit: BoxFit.cover),
              )
            else
              Image.asset('assets/images/0.jpg', fit: BoxFit.cover),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.2),
                    Colors.black.withValues(alpha: 0.8),
                  ],
                ),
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
                        child: const Icon(Icons.location_city_rounded,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              adminPlace,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isAdmin)
                        IconButton.filledTonal(
                          tooltip: 'تغيير صورة القرية',
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.45),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _updateVillageCover(info),
                          icon:
                              const Icon(Icons.add_a_photo_rounded, size: 18),
                        ),
                    ],
                  ),
                  const Spacer(),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      HeroActionChip(
                        icon: Icons.map_rounded,
                        label: 'خريطة القرية',
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.pushNamed(context, AppRoutes.villageMap);
                        },
                      ),
                      HeroActionChip(
                        icon: Icons.account_balance_rounded,
                        label: 'منشآت القرية',
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.pushNamed(
                              context, AppRoutes.villageFacilities);
                        },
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

  Widget _buildSearchBar(ThemeData theme, Color color) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _searchQuery = v.trim()),
        decoration: InputDecoration(
          isDense: true,
          hintText: 'ابحث في تاريخ القرية، العائلات، الأعلام، أو المعالم...',
          prefixIcon: Icon(Icons.search_rounded, color: color, size: 20),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          filled: true,
          fillColor: theme.colorScheme.surfaceContainerHighest
              .withValues(alpha: 0.45),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════
  // البحث الفوري الموحّد داخل القرية
  // ═════════════════════════════════════════════════════════════════════

  Widget _buildInstantSearchResults(
      ThemeData theme, Color color, VillageInfo? info) {
    final q = _searchQuery.toLowerCase();
    return OfflineStreamBuilder<List<dynamic>>(
      stream: _combinedSearchStream(),
      cacheFirst: false,
      progressBuilder: (context) => const Center(
          child: CircularProgressIndicator(strokeWidth: 2)),
      onlineBuilder: (context, snap) {
        final data = snap.data ?? const <List<dynamic>>[];
        final eras = data[0].cast<HistoryEra>().where((e) =>
            e.title.toLowerCase().contains(q) ||
            e.narrative.toLowerCase().contains(q))
            .toList();
        final families = data[1].cast<VillageFamily>().where((f) =>
            f.name.toLowerCase().contains(q) ||
            f.originHistory.toLowerCase().contains(q) ||
            f.description.toLowerCase().contains(q))
            .toList();
        final people = data[2].cast<VillageNotablePerson>().where((p) =>
            p.approvalStatus == 'approved' &&
            (p.fullName.toLowerCase().contains(q) ||
                p.field.toLowerCase().contains(q)))
            .toList();
        final landmarks = data[3].cast<VillageLandmark>().where((l) =>
            l.name.toLowerCase().contains(q) ||
            l.description.toLowerCase().contains(q))
            .toList();

        if (eras.isEmpty &&
            families.isEmpty &&
            people.isEmpty &&
            landmarks.isEmpty) {
          return Center(
            child: Text(
              'لا توجد نتائج مطابقة لـ "$_searchQuery"',
              style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            if (eras.isNotEmpty) ...[
              SearchGroupHeader(title: 'الحقب التاريخية (${eras.length})', color: color),
              ...eras.map((e) {
                return SimpleResultTile(
                  title: e.title,
                  subtitle: e.years,
                  icon: Icons.history_edu_rounded,
                  color: color,
                  onTap: () => showAboutDetailSheet(
                    context: context,
                    title: e.title,
                    subtitle: e.years,
                    body: e.narrative,
                    images: e.imageUrl.isNotEmpty
                        ? [e.imageUrl]
                        : const [],
                    accentColor: color,
                  ),
                );
              }),
            ],
            if (families.isNotEmpty) ...[
              SearchGroupHeader(title: 'عائلات القرية (${families.length})', color: color),
              ...families.map((f) {
                return SimpleResultTile(
                  title: f.name,
                  subtitle: f.category,
                  icon: Icons.family_restroom_rounded,
                  color: color,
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
                );
              }),
            ],
            if (people.isNotEmpty) ...[
              SearchGroupHeader(title: 'الأعلام (${people.length})', color: color),
              ...people.map((p) {
                return SimpleResultTile(
                  title: p.fullName,
                  subtitle: p.field,
                  icon: Icons.person_rounded,
                  color: color,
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
                );
              }),
            ],
            if (landmarks.isNotEmpty) ...[
              SearchGroupHeader(title: 'المعالم (${landmarks.length})', color: color),
              ...landmarks.map((l) {
                return SimpleResultTile(
                  title: l.name,
                  subtitle: l.category,
                  icon: Icons.place_rounded,
                  color: color,
                  onTap: () => showAboutDetailSheet(
                    context: context,
                    title: l.name,
                    subtitle: l.location,
                    body: l.description.isNotEmpty
                        ? l.description
                        : l.story,
                    images: [
                      ...l.currentImages,
                      ...l.historicalImages,
                    ],
                    accentColor: color,
                  ),
                );
              }),
            ],
          ],
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }

  Stream<List<dynamic>> _combinedSearchStream() {
    return StreamZip([
      _contentService.watchEras(),
      _extService.watchFamilies(),
      _extService.watchNotablePeople(),
      _extService.watchLandmarks(),
    ]).map((list) => list as List<dynamic>);
  }

  /// إصلاح الخطأ الحرج: حفظ صورة الغلاف مع الاحتفاظ بكل الحقول الأخرى
  Future<void> _updateVillageCover(VillageInfo? current) async {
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
    await _infoService.saveInfo(updated);
    if (mounted) {
      AppHelpers.showToast('تم تحديث صورة القرية بنجاح ✅');
    }
  }

  Future<void> _openAdminHubSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'إدارة محتوى «تعرف على القرية» ⚙️',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('تحديث صورة القرية الرئيسية'),
                onTap: () {
                  Navigator.pop(ctx);
                  _updateVillageCover(null);
                },
              ),
              ListTile(
                leading: const Icon(Icons.fact_check_outlined),
                title: const Text('مراجعة طلبات توثيق الأهالي'),
                onTap: () {
                  Navigator.pop(ctx);
                  _tabController.animateTo(4);
                },
              ),
              ListTile(
                leading: const Icon(Icons.add_photo_alternate_outlined),
                title: const Text('إضافة صورة لأرشيف القرية'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openAddArchivePhotoDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddArchivePhotoDialog() async {
    final titleCtrl = TextEditingController();
    final yearCtrl = TextEditingController();
    var imageUrl = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('إضافة صورة لأرشيف القرية'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final u = await pickAndUploadImage(ctx, current: imageUrl);
                  if (u != null && u.isNotEmpty) setDlg(() => imageUrl = u);
                },
                icon: const Icon(Icons.add_a_photo_rounded),
                label: Text(imageUrl.isNotEmpty
                    ? 'تم اختيار الصورة ✅'
                    : 'اختيار صورة'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                    labelText: 'عنوان الصورة *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: yearCtrl,
                decoration: const InputDecoration(
                    labelText: 'السنة (اختياري)',
                    border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty && imageUrl.isNotEmpty) {
      await _contentService.saveArchivePhoto(
        VillageArchivePhoto(
          title: titleCtrl.text.trim(),
          year: yearCtrl.text.trim(),
          imageUrl: imageUrl,
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) AppHelpers.showToast('تمت إضافة الصورة للأرشيف ✅');
    }
    titleCtrl.dispose();
    yearCtrl.dispose();
  }
}
