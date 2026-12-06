import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/helpers.dart';
import '../../models/data_models.dart';
import '../../models/village_content_models.dart';
import '../../routes/app_routes.dart';
import '../../services/remote_push_service.dart';
import '../../services/share_service.dart';
import '../../services/user_service.dart';
import '../../services/village_content_service.dart';
import '../../services/village_extended_service.dart';
import '../../services/village_info_service.dart';
import '../../widgets/full_fit_image.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/qurity_app_bar.dart';
import 'village_content_admin.dart';

Color get kVillageAboutColor => AppColors.primary;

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
  late final VillageContentService? _contentService = _initContentService();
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

  // فلاتر فرعية داخل التبويبات
  int _historyFilter = 0; // 0: الحقب والعمد، 1: تطور القرية، 2: قبل وبعد، 3: التعليم والزراعة
  int _peopleFilter = 0; // 0: العائلات، 1: الشخصيات البارزة، 2: سجل الوفاء
  int _archiveFilter = 0; // 0: المعالم، 1: الأرشيف والصور، 2: ذكريات القرية

  // حقول التوثيق (التبويب 5)
  String _contribType = 'photo';
  final TextEditingController _contribTitleCtrl = TextEditingController();
  final TextEditingController _contribDescCtrl = TextEditingController();
  String _contribImageUrl = '';
  bool _uploadingContribImage = false;
  bool _submittingContrib = false;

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

  VillageContentService? _initContentService() {
    if (widget.contentService != null) return widget.contentService;
    try {
      if (Firebase.apps.isNotEmpty) return VillageContentService();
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
    _contribTitleCtrl.dispose();
    _contribDescCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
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
      body: StreamBuilder<VillageInfo?>(
        stream: _infoService.getInfoStream(),
        builder: (context, infoSnap) {
          final info = infoSnap.data;
          return Column(
            children: [
              _buildHeroHeader(theme, color, info),
              _buildSearchBar(theme, color),
              if (_searchQuery.isNotEmpty)
                Expanded(child: _buildInstantSearchResults(theme, color))
              else ...[
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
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
                      _buildOverviewTab(theme, color, info),
                      _buildHistoryTab(theme, color),
                      _buildPeopleTab(theme, color),
                      _buildArchiveTab(theme, color),
                      _buildContributeTab(theme, color),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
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
                      _HeroActionChip(
                        icon: Icons.map_rounded,
                        label: 'خريطة القرية',
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.pushNamed(context, AppRoutes.villageMap);
                        },
                      ),
                      _HeroActionChip(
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

  // ═══════════════════════════════════════════════════════════════
  // البحث الفوري الموحّد داخل القرية
  // ═══════════════════════════════════════════════════════════════

  Widget _buildInstantSearchResults(ThemeData theme, Color color) {
    final q = _searchQuery.toLowerCase();
    return StreamBuilder<List<HistoryEra>>(
      stream: _contentService?.watchEras() ?? Stream.value(const []),
      builder: (context, eraSnap) {
        return StreamBuilder<List<VillageFamily>>(
          stream: _extService.watchFamilies(),
          builder: (context, famSnap) {
            return StreamBuilder<List<VillageNotablePerson>>(
              stream: _extService.watchNotablePeople(),
              builder: (context, peopleSnap) {
                return StreamBuilder<List<VillageLandmark>>(
                  stream: _extService.watchLandmarks(),
                  builder: (context, landSnap) {
                    final eras = (eraSnap.data ?? const [])
                        .where((e) =>
                            e.title.toLowerCase().contains(q) ||
                            e.narrative.toLowerCase().contains(q))
                        .toList();
                    final families = (famSnap.data ?? const [])
                        .where((f) =>
                            f.name.toLowerCase().contains(q) ||
                            f.originHistory.toLowerCase().contains(q) ||
                            f.description.toLowerCase().contains(q))
                        .toList();
                    final people = (peopleSnap.data ?? const [])
                        .where((p) =>
                            p.approvalStatus == 'approved' &&
                            (p.fullName.toLowerCase().contains(q) ||
                                p.field.toLowerCase().contains(q)))
                        .toList();
                    final landmarks = (landSnap.data ?? const [])
                        .where((l) =>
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
                          _SearchGroupHeader('الحقب التاريخية (${eras.length})', color),
                          ...eras.map((e) => _SimpleResultTile(
                                title: e.title,
                                subtitle: e.years,
                                icon: Icons.history_edu_rounded,
                                color: color,
                                onTap: () => _showDetailSheet(
                                  title: e.title,
                                  subtitle: e.years,
                                  body: e.narrative,
                                  images: e.imageUrl.isNotEmpty
                                      ? [e.imageUrl]
                                      : const [],
                                ),
                              )),
                        ],
                        if (families.isNotEmpty) ...[
                          _SearchGroupHeader('عائلات القرية (${families.length})', color),
                          ...families.map((f) => _SimpleResultTile(
                                title: f.name,
                                subtitle: f.category,
                                icon: Icons.family_restroom_rounded,
                                color: color,
                                onTap: () => _showDetailSheet(
                                  title: f.name,
                                  subtitle: f.category,
                                  body: f.originHistory.isNotEmpty
                                      ? f.originHistory
                                      : f.description,
                                  images: f.imageUrls,
                                ),
                              )),
                        ],
                        if (people.isNotEmpty) ...[
                          _SearchGroupHeader('الأعلام (${people.length})', color),
                          ...people.map((p) => _SimpleResultTile(
                                title: p.fullName,
                                subtitle: p.field,
                                icon: Icons.person_rounded,
                                color: color,
                                onTap: () => _showDetailSheet(
                                  title: p.fullName,
                                  subtitle: p.field,
                                  body: p.biography,
                                  images: [
                                    if (p.photoUrl.isNotEmpty) p.photoUrl,
                                    ...p.images,
                                  ],
                                ),
                              )),
                        ],
                        if (landmarks.isNotEmpty) ...[
                          _SearchGroupHeader('المعالم (${landmarks.length})', color),
                          ...landmarks.map((l) => _SimpleResultTile(
                                title: l.name,
                                subtitle: l.category,
                                icon: Icons.place_rounded,
                                color: color,
                                onTap: () => _showDetailSheet(
                                  title: l.name,
                                  subtitle: l.location,
                                  body: l.description,
                                  images: [
                                    ...l.currentImages,
                                    ...l.historicalImages,
                                  ],
                                ),
                              )),
                        ],
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: بطاقة القرية (النظرة الشاملة)
  // ═══════════════════════════════════════════════════════════════

  Widget _buildOverviewTab(
      ThemeData theme, Color color, VillageInfo? info) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // شريط الإحصائيات الحية
        StreamBuilder<List<VillageFamily>>(
          stream: _extService.watchFamilies(),
          builder: (context, famSnap) {
            return StreamBuilder<List<VillageLandmark>>(
              stream: _extService.watchLandmarks(),
              builder: (context, landSnap) {
                return StreamBuilder<List<VillageNotablePerson>>(
                  stream: _extService.watchNotablePeople(),
                  builder: (context, pplSnap) {
                    return StreamBuilder<List<VillageArchivePhoto>>(
                      stream: _contentService?.watchArchivePhotos() ??
                          Stream.value(const []),
                      builder: (context, photoSnap) {
                        final fCount = famSnap.data?.length ?? 0;
                        final lCount = landSnap.data?.length ?? 0;
                        final pCount = (pplSnap.data ?? const [])
                            .where((p) => p.approvalStatus == 'approved')
                            .length;
                        final phCount = photoSnap.data?.length ?? 0;

                        return Row(
                          children: [
                            _StatPill(
                                label: 'عائلة',
                                count: fCount,
                                color: color,
                                onTap: () => _tabController.animateTo(2)),
                            const SizedBox(width: 8),
                            _StatPill(
                                label: 'معلم',
                                count: lCount,
                                color: Colors.teal.shade700,
                                onTap: () => _tabController.animateTo(3)),
                            const SizedBox(width: 8),
                            _StatPill(
                                label: 'علم',
                                count: pCount,
                                color: Colors.deepPurple.shade600,
                                onTap: () {
                                  setState(() => _peopleFilter = 1);
                                  _tabController.animateTo(2);
                                }),
                            const SizedBox(width: 8),
                            _StatPill(
                                label: 'صورة',
                                count: phCount,
                                color: Colors.amber.shade800,
                                onTap: () {
                                  setState(() => _archiveFilter = 1);
                                  _tabController.animateTo(3);
                                }),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
        const SizedBox(height: 12),

        if (info != null) ...[
          _SectionCard(
            title: 'عن قرية أبودشيشة',
            icon: Icons.info_outline_rounded,
            color: color,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (info.description.isNotEmpty)
                  Text(info.description,
                      style: const TextStyle(fontSize: 13, height: 1.6)),
                if (info.nameOrigin.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.auto_awesome_rounded,
                            size: 18, color: color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'أصل التسمية: ${info.nameOrigin}',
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
                if (info.location.isNotEmpty)
                  _InfoBullet(
                      icon: Icons.location_on_outlined,
                      label: 'الموقع',
                      value: info.location),
                if (info.nature.isNotEmpty)
                  _InfoBullet(
                      icon: Icons.landscape_outlined,
                      label: 'طبيعة القرية',
                      value: info.nature),
                if (info.famousFor.isNotEmpty)
                  _InfoBullet(
                      icon: Icons.star_outline_rounded,
                      label: 'تشتهر بـ',
                      value: info.famousFor),
                if (info.population.isNotEmpty)
                  _InfoBullet(
                      icon: Icons.people_outline_rounded,
                      label: 'التعداد التقريبي',
                      value: info.population),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // شريط أبرز المعالم (تمرير أفقي)
        StreamBuilder<List<VillageLandmark>>(
          stream: _extService.watchLandmarks(),
          builder: (context, snap) {
            final list = snap.data ?? const <VillageLandmark>[];
            if (list.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RowHeader(
                  title: 'أبرز معالم القرية',
                  actionLabel: 'عرض الكل',
                  color: color,
                  onAction: () {
                    setState(() => _archiveFilter = 0);
                    _tabController.animateTo(3);
                  },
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
                      return _HorizontalFeatureCard(
                        title: l.name,
                        subtitle: l.category,
                        imageUrl: img,
                        color: color,
                        icon: Icons.place_rounded,
                        onTap: () => _showDetailSheet(
                          title: l.name,
                          subtitle: l.location,
                          body: l.description.isNotEmpty
                              ? l.description
                              : l.story,
                          images: [...l.currentImages, ...l.historicalImages],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],
            );
          },
        ),

        // أحدث الإنجازات
        StreamBuilder<List<VillageAchievement>>(
          stream: _extService.watchAchievements(),
          builder: (context, snap) {
            final list = (snap.data ?? const <VillageAchievement>[])
                .where((a) => a.approvalStatus == 'approved')
                .toList();
            if (list.isEmpty) return const SizedBox.shrink();
            return _SectionCard(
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
                                context, a.image,
                                title: a.title),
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
                    onTap: () => _showDetailSheet(
                      title: a.title,
                      subtitle: a.date,
                      body: a.description,
                      images: a.image.isNotEmpty ? [a.image] : const [],
                    ),
                  );
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: التاريخ والتطور
  // ═══════════════════════════════════════════════════════════════

  Widget _buildHistoryTab(ThemeData theme, Color color) {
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
                    label: Text(item.$2, style: const TextStyle(fontSize: 12)),
                    selected: _historyFilter == item.$1,
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) =>
                        setState(() => _historyFilter = item.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_historyFilter == 0)
          StreamBuilder<List<HistoryEra>>(
            stream: _contentService?.watchEras() ?? Stream.value(const []),
            builder: (context, snap) {
              final eras = snap.data ?? const <HistoryEra>[];
              if (eras.isEmpty) {
                return const _EmptyStateCard(
                  icon: Icons.history_edu_rounded,
                  message: 'لا توجد حقب تاريخية مسجلة بعد.',
                );
              }
              return Column(
                children: eras.map((e) {
                  return _MediaTimelineCard(
                    title: e.title,
                    badge: e.years,
                    body: e.narrative,
                    imageUrl: e.imageUrl,
                    color: color,
                    onImageTap: e.imageUrl.isNotEmpty
                        ? () => AppImageViewer.showSingle(context, e.imageUrl,
                            title: e.title)
                        : null,
                  );
                }).toList(),
              );
            },
          )
        else if (_historyFilter == 1)
          StreamBuilder<List<VillageDevelopmentTimeline>>(
            stream: _extService.watchDevelopmentTimeline(),
            builder: (context, snap) {
              final items = snap.data ?? const <VillageDevelopmentTimeline>[];
              if (items.isEmpty) {
                return const _EmptyStateCard(
                  icon: Icons.timeline_rounded,
                  message: 'لا توجد محطات تطور مسجلة بعد.',
                );
              }
              return Column(
                children: items.map((d) {
                  final img =
                      d.afterImage.isNotEmpty ? d.afterImage : d.beforeImage;
                  return _MediaTimelineCard(
                    title: d.title,
                    badge: d.date,
                    body: d.description,
                    imageUrl: img,
                    color: color,
                    onImageTap: img.isNotEmpty
                        ? () => AppImageViewer.showSingle(context, img,
                            title: d.title)
                        : null,
                  );
                }).toList(),
              );
            },
          )
        else if (_historyFilter == 2)
          StreamBuilder<List<VillageBeforeAfter>>(
            stream: _extService.watchBeforeAfter(),
            builder: (context, snap) {
              final items = snap.data ?? const <VillageBeforeAfter>[];
              if (items.isEmpty) {
                return const _EmptyStateCard(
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
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: color.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.location,
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 14)),
                        if (b.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(b.description,
                              style: const TextStyle(fontSize: 12.5)),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _ComparePhotoBox(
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
                              child: _ComparePhotoBox(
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
          )
        else
          StreamBuilder<List<VillageEducationHistory>>(
            stream: _extService.watchEducationHistory(),
            builder: (context, eduSnap) {
              return StreamBuilder<List<VillageAgricultureHistory>>(
                stream: _extService.watchAgricultureHistory(),
                builder: (context, agriSnap) {
                  final edus = eduSnap.data ?? const <VillageEducationHistory>[];
                  final agris =
                      agriSnap.data ?? const <VillageAgricultureHistory>[];
                  if (edus.isEmpty && agris.isEmpty) {
                    return const _EmptyStateCard(
                      icon: Icons.school_outlined,
                      message: 'لا توجد سجلات لتاريخ التعليم والزراعة بعد.',
                    );
                  }
                  return Column(
                    children: [
                      ...edus.map((e) {
                        final img = e.historicalPhotos.isNotEmpty
                            ? e.historicalPhotos.first
                            : '';
                        return _MediaTimelineCard(
                          title: e.oldSchools.isNotEmpty
                              ? e.oldSchools.join(' • ')
                              : 'تاريخ التعليم بالقرية',
                          badge: 'التعليم',
                          body: e.historyOfEducation,
                          imageUrl: img,
                          color: Colors.blue.shade700,
                          onImageTap: img.isNotEmpty
                              ? () => AppImageViewer.show(context,
                                  urls: e.historicalPhotos, title: 'التعليم')
                              : null,
                        );
                      }),
                      ...agris.map((a) {
                        final img = a.images.isNotEmpty ? a.images.first : '';
                        return _MediaTimelineCard(
                          title: a.crop,
                          badge: 'الزراعة • ${a.agriculturalArea}',
                          body: a.traditionalFarming.isNotEmpty
                              ? a.traditionalFarming
                              : a.farmerStory,
                          imageUrl: img,
                          color: Colors.green.shade700,
                          onImageTap: img.isNotEmpty
                              ? () => AppImageViewer.show(context,
                                  urls: a.images, title: a.crop)
                              : null,
                        );
                      }),
                    ],
                  );
                },
              );
            },
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 3: الأعلام والعائلات
  // ═══════════════════════════════════════════════════════════════

  Widget _buildPeopleTab(ThemeData theme, Color color) {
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
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) =>
                        setState(() => _peopleFilter = item.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_peopleFilter == 0)
          StreamBuilder<List<VillageFamily>>(
            stream: _extService.watchFamilies(),
            builder: (context, snap) {
              final list = snap.data ?? const <VillageFamily>[];
              if (list.isEmpty) {
                return const _EmptyStateCard(
                  icon: Icons.family_restroom_rounded,
                  message: 'لا توجد عائلات مسجلة بعد.',
                );
              }
              return Column(
                children: list.map((f) {
                  final cover =
                      f.imageUrls.isNotEmpty ? f.imageUrls.first : '';
                  return _PersonOrFamilyCard(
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
                    onTap: () => _showDetailSheet(
                      title: f.name,
                      subtitle: f.category,
                      body: f.originHistory.isNotEmpty
                          ? f.originHistory
                          : f.description,
                      images: f.imageUrls,
                    ),
                  );
                }).toList(),
              );
            },
          )
        else if (_peopleFilter == 1)
          StreamBuilder<List<VillageNotablePerson>>(
            stream: _extService.watchNotablePeople(),
            builder: (context, snap) {
              final list = (snap.data ?? const <VillageNotablePerson>[])
                  .where((p) => p.approvalStatus == 'approved')
                  .toList();
              if (list.isEmpty) {
                return const _EmptyStateCard(
                  icon: Icons.stars_rounded,
                  message: 'لا توجد شخصيات بارزة مسجلة بعد.',
                );
              }
              return Column(
                children: list.map((p) {
                  return _PersonOrFamilyCard(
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
                    onTap: () => _showDetailSheet(
                      title: p.fullName,
                      subtitle: p.field,
                      body: p.biography,
                      images: [
                        if (p.photoUrl.isNotEmpty) p.photoUrl,
                        ...p.images,
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          )
        else
          StreamBuilder<List<VillageMemorialPerson>>(
            stream: _extService.watchMemorialPeople(),
            builder: (context, snap) {
              final list = snap.data ?? const <VillageMemorialPerson>[];
              if (list.isEmpty) {
                return const _EmptyStateCard(
                  icon: Icons.favorite_border_rounded,
                  message: 'لا توجد سجلات في سجل الوفاء بعد.',
                );
              }
              return Column(
                children: list.map((m) {
                  final yr = m.dateOfDeath != null
                      ? ' • ${m.dateOfDeath!.year}'
                      : '';
                  return _PersonOrFamilyCard(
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
                    onTap: () => _showDetailSheet(
                      title: m.fullName,
                      subtitle: m.field,
                      body: m.biography,
                      images: [
                        if (m.photoUrl.isNotEmpty) m.photoUrl,
                        ...m.images,
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 4: المعالم والأرشيف
  // ═══════════════════════════════════════════════════════════════

  Widget _buildArchiveTab(ThemeData theme, Color color) {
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
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) =>
                        setState(() => _archiveFilter = item.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_archiveFilter == 0)
          StreamBuilder<List<VillageLandmark>>(
            stream: _extService.watchLandmarks(),
            builder: (context, snap) {
              final list = snap.data ?? const <VillageLandmark>[];
              if (list.isEmpty) {
                return const _EmptyStateCard(
                  icon: Icons.place_outlined,
                  message: 'لا توجد معالم مسجلة حالياً.',
                );
              }
              return Column(
                children: list.map((l) {
                  final imgs = [...l.currentImages, ...l.historicalImages];
                  final cover = imgs.isNotEmpty ? imgs.first : '';
                  return _MediaTimelineCard(
                    title: l.name,
                    badge: l.category,
                    body: l.description.isNotEmpty ? l.description : l.story,
                    imageUrl: cover,
                    color: color,
                    onImageTap: imgs.isNotEmpty
                        ? () => AppImageViewer.show(context,
                            urls: imgs, title: l.name)
                        : null,
                  );
                }).toList(),
              );
            },
          )
        else if (_archiveFilter == 1)
          StreamBuilder<List<VillageArchivePhoto>>(
            stream:
                _contentService?.watchArchivePhotos() ?? Stream.value(const []),
            builder: (context, snap) {
              final photos = snap.data ?? const <VillageArchivePhoto>[];
              if (photos.isEmpty) {
                return const _EmptyStateCard(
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
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: color.withValues(alpha: 0.22)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: p.imageUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: p.imageUrl,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  )
                                : Icon(Icons.photo_outlined,
                                    size: 40,
                                    color: color.withValues(alpha: 0.4)),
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
          )
        else
          StreamBuilder<List<VillageArchiveItem>>(
            stream: _extService.watchApprovedArchiveItems(),
            builder: (context, snap) {
              final items = snap.data ?? const <VillageArchiveItem>[];
              if (items.isEmpty) {
                return const _EmptyStateCard(
                  icon: Icons.folder_open_rounded,
                  message: 'لا توجد وثائق أو تسجيلات معتمدة بعد.',
                );
              }
              return Column(
                children: items.map((a) {
                  return _MediaTimelineCard(
                    title: a.title,
                    badge: a.category,
                    body: a.description,
                    imageUrl: a.imageUrl,
                    color: color,
                    onImageTap: a.imageUrl.isNotEmpty
                        ? () => AppImageViewer.showSingle(context, a.imageUrl,
                            title: a.title)
                        : null,
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 5: شارك في التوثيق (مع نشر تلقائي داخل الصفحة عند اعتماد الأدمن)
  // ═══════════════════════════════════════════════════════════════

  Widget _buildContributeTab(ThemeData theme, Color color) {
    final uid = _currentUid;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        _SectionCard(
          title: 'ساهم في توثيق تاريخ القرية ✍️',
          icon: Icons.history_edu_rounded,
          color: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'أرسل صورة قديمة، معلومة تاريخية، معلم، أو سيرة أحد أعلام القرية — وتُضاف مباشرة إلى موقعها في الصفحة فور موافقة الأدمن العام أو أدمن التراث.',
                style: TextStyle(fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: const [
                  ('photo', 'صورة قديمة'),
                  ('info', 'معلومة تاريخية'),
                  ('landmark', 'معلم بالقرية'),
                  ('figure', 'شخصية بارزة'),
                  ('achievement', 'إنجاز'),
                  ('document', 'وثيقة'),
                ].map((t) {
                  return ChoiceChip(
                    label: Text(t.$2, style: const TextStyle(fontSize: 11.5)),
                    selected: _contribType == t.$1,
                    selectedColor: color.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _contribType = t.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _uploadingContribImage
                    ? null
                    : () async {
                        setState(() => _uploadingContribImage = true);
                        try {
                          final url = await pickAndUploadImage(context,
                              current: _contribImageUrl);
                          if (url != null && url.isNotEmpty && mounted) {
                            setState(() => _contribImageUrl = url);
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _uploadingContribImage = false);
                          }
                        }
                      },
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: Text(_uploadingContribImage
                    ? 'جاري رفع الصورة...'
                    : (_contribImageUrl.isNotEmpty
                        ? 'تم اختيار الصورة ✅'
                        : 'إرفاق صورة (اختياري)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _contribTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'العنوان *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _contribDescCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'التفاصيل والقصة *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: _submittingContrib ? null : _submitContribution,
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(_submittingContrib
                    ? 'جاري الإرسال...'
                    : 'إرسال للمراجعة والاعتماد'),
              ),
            ],
          ),
        ),

        if (_isAdmin) ...[
          const SizedBox(height: 14),
          StreamBuilder<List<VillageContribution>>(
            stream: _extService.watchPendingContributions(),
            builder: (context, snap) {
              final pending = snap.data ?? const <VillageContribution>[];
              return _SectionCard(
                title: 'طلبات التوثيق بانتظار الاعتماد (${pending.length})',
                icon: Icons.verified_user_outlined,
                color: Colors.teal.shade700,
                child: pending.isEmpty
                    ? const Text('لا توجد مساهمات بانتظار المراجعة حالياً.',
                        style: TextStyle(fontSize: 12))
                    : Column(
                        children: pending.map((c) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.teal.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.teal.withValues(alpha: 0.25)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(c.title,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 13)),
                                    ),
                                    Text(c.type,
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.teal.shade700)),
                                  ],
                                ),
                                Text('من: ${c.userName}',
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.grey)),
                                if (c.description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(c.description,
                                      style: const TextStyle(fontSize: 12)),
                                ],
                                if (c.imageUrl.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  GestureDetector(
                                    onTap: () => AppImageViewer.showSingle(
                                        context, c.imageUrl,
                                        title: c.title),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: CachedNetworkImage(
                                        imageUrl: c.imageUrl,
                                        height: 110,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                            backgroundColor:
                                                Colors.green.shade700),
                                        onPressed: () async {
                                          await _extService.approveContribution(
                                              c.id, uid ?? 'admin');
                                          if (mounted) {
                                            AppHelpers.showToast(
                                                'تم اعتماد المشاركة ونشرها في موقعها بالصفحة ✅');
                                          }
                                        },
                                        icon: const Icon(Icons.check_rounded,
                                            size: 16),
                                        label: const Text('اعتماد ونشر'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.red),
                                      onPressed: () =>
                                          _extService.rejectContribution(
                                              c.id, uid ?? 'admin'),
                                      icon: const Icon(Icons.close_rounded,
                                          size: 16),
                                      label: const Text('رفض'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              );
            },
          ),
        ],

        if (uid != null) ...[
          const SizedBox(height: 14),
          StreamBuilder<List<VillageContribution>>(
            stream: _extService.watchContributions(),
            builder: (context, snap) {
              final mine = (snap.data ?? const <VillageContribution>[])
                  .where((c) => c.userId == uid)
                  .toList();
              if (mine.isEmpty) return const SizedBox.shrink();
              return _SectionCard(
                title: 'مساهماتي السابقة (${mine.length})',
                icon: Icons.history_rounded,
                color: color,
                child: Column(
                  children: mine.map((c) {
                    final statusLabel = c.approvalStatus == 'approved'
                        ? 'تم الاعتماد والنشر ✅'
                        : (c.approvalStatus == 'rejected'
                            ? 'مرفوضة ❌'
                            : 'قيد المراجعة ⏳');
                    final statusColor = c.approvalStatus == 'approved'
                        ? Colors.green.shade700
                        : (c.approvalStatus == 'rejected'
                            ? Colors.red
                            : Colors.orange.shade800);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(c.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13)),
                      subtitle: Text(statusLabel,
                          style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5)),
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Future<void> _submitContribution() async {
    final title = _contribTitleCtrl.text.trim();
    final desc = _contribDescCtrl.text.trim();
    if (title.isEmpty || desc.isEmpty) {
      AppHelpers.showToast('يرجى كتابة العنوان والتفاصيل');
      return;
    }
    final uid = _currentUid;
    if (uid == null) {
      AppHelpers.showToast('يرجى تسجيل الدخول أولاً للمشاركة في التوثيق');
      return;
    }
    setState(() => _submittingContrib = true);
    try {
      UserModel? profile;
      try {
        profile = await UserService().getCurrentUser();
      } catch (_) {}
      await _extService.saveContribution(
        VillageContribution(
          userId: uid,
          userName: (profile?.name.trim().isNotEmpty == true)
              ? profile!.name.trim()
              : 'أحد أهالي القرية',
          type: _contribType,
          title: title,
          description: desc,
          imageUrl: _contribImageUrl,
          createdAt: DateTime.now(),
        ),
      );
      _contribTitleCtrl.clear();
      _contribDescCtrl.clear();
      if (mounted) {
        setState(() => _contribImageUrl = '');
        AppHelpers.showToast(
            'تم إرسال مشاركتك بنجاح وستُنشر فور اعتماد الإدارة ✅');
      }
      RemotePushService.notifyAdmins('village_contributions');
    } finally {
      if (mounted) setState(() => _submittingContrib = false);
    }
  }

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
      await _contentService?.saveArchivePhoto(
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

  Future<void> _showDetailSheet({
    required String title,
    String subtitle = '',
    String body = '',
    List<String> images = const [],
  }) async {
    final cleanImages = images.where((u) => u.trim().isNotEmpty).toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16.5, fontWeight: FontWeight.w900)),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: kVillageAboutColor)),
              ],
              if (cleanImages.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 180,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: cleanImages.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) => GestureDetector(
                      onTap: () => AppImageViewer.show(
                        ctx,
                        urls: cleanImages,
                        initialIndex: idx,
                        title: title,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: CachedNetworkImage(
                          imageUrl: cleanImages[idx],
                          width: 240,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (body.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(body, style: const TextStyle(fontSize: 13, height: 1.6)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// الودجات الفرعية المنظمة
// ═══════════════════════════════════════════════════════════════

class _HeroActionChip extends StatelessWidget {
  const _HeroActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.count,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w900, color: color),
              ),
              Text(label,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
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
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w900, color: color),
                ),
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

class _InfoBullet extends StatelessWidget {
  const _InfoBullet({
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
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          const SizedBox(width: 6),
          Text('$label: ',
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

class _RowHeader extends StatelessWidget {
  const _RowHeader({
    required this.title,
    required this.actionLabel,
    required this.color,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final Color color;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title,
              style:
                  const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900)),
        ),
        TextButton(
          onPressed: onAction,
          child: Text(actionLabel,
              style: TextStyle(color: color, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _HorizontalFeatureCard extends StatelessWidget {
  const _HorizontalFeatureCard({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        width: 175,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 100,
              width: double.infinity,
              child: imageUrl.isNotEmpty
                  ? CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.cover)
                  : ColoredBox(
                      color: color.withValues(alpha: 0.1),
                      child: Icon(icon, size: 36, color: color),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 12.5),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: color),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaTimelineCard extends StatelessWidget {
  const _MediaTimelineCard({
    required this.title,
    required this.badge,
    required this.body,
    required this.imageUrl,
    required this.color,
    this.onImageTap,
  });

  final String title;
  final String badge;
  final String body;
  final String imageUrl;
  final Color color;
  final VoidCallback? onImageTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (imageUrl.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) => FullFitImage(
                imageUrl: imageUrl,
                width: constraints.maxWidth,
                radius: 0,
                onTap: onImageTap,
                fallback: const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (badge.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(badge,
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: color)),
                  ),
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 14)),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(body,
                      style: const TextStyle(fontSize: 12.5, height: 1.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparePhotoBox extends StatelessWidget {
  const _ComparePhotoBox({
    required this.label,
    required this.url,
    this.onTap,
  });

  final String label;
  final String url;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: url.isNotEmpty
                ? LayoutBuilder(
                    builder: (context, constraints) => FullFitImage(
                      imageUrl: url,
                      width: constraints.maxWidth,
                      onTap: onTap,
                      fallback: const SizedBox.shrink(),
                    ),
                  )
                : Container(
                    height: 110,
                    color: Colors.grey.withValues(alpha: 0.12),
                    child: const Icon(Icons.photo_outlined, color: Colors.grey),
                  ),
          ),
          const SizedBox(height: 4),
          Text(label,
              style:
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _PersonOrFamilyCard extends StatelessWidget {
  const _PersonOrFamilyCard({
    required this.name,
    required this.subtitle,
    required this.description,
    required this.imageUrl,
    required this.color,
    required this.icon,
    required this.onTap,
    this.onImageTap,
  });

  final String name;
  final String subtitle;
  final String description;
  final String imageUrl;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onImageTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: onImageTap,
              child: CircleAvatar(
                radius: 26,
                backgroundColor: color.withValues(alpha: 0.12),
                backgroundImage: imageUrl.isNotEmpty
                    ? CachedNetworkImageProvider(imageUrl)
                    : null,
                child: imageUrl.isEmpty
                    ? Icon(icon, color: color, size: 26)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 14)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

class _SearchGroupHeader extends StatelessWidget {
  const _SearchGroupHeader(this.title, this.color);
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text(
        title,
        style:
            TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color),
      ),
    );
  }
}

class _SimpleResultTile extends StatelessWidget {
  const _SimpleResultTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        subtitle: subtitle.isNotEmpty
            ? Text(subtitle, style: const TextStyle(fontSize: 11.5))
            : null,
        onTap: onTap,
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({required this.icon, required this.message});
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
          Icon(icon, size: 42, color: Colors.grey),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
