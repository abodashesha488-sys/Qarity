import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/utils/app_image_cache.dart';
import '../../core/utils/relative_time.dart';
import '../../models/data_models.dart';
import '../../routes/app_routes.dart';
import '../../services/cache_service.dart';
import '../../services/image_upload_service.dart';
import '../../services/news_service.dart';
import '../../services/share_service.dart';
import '../../widgets/common_appbar_actions.dart';
import '../../widgets/header_action_buttons.dart';
import '../../widgets/offline_stream_builder.dart';
import '../../widgets/qurity_app_bar.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key, this.newsService});

  final NewsService? newsService;

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen>
    with AutomaticKeepAliveClientMixin {
  late final NewsService _newsService = widget.newsService ?? NewsService();
  final TextEditingController _searchController = TextEditingController();

  String _selectedCategory = 'الكل';
  String _selectedSort = 'الأحدث';
  String _searchQuery = '';
  bool _loading = true;
  final ScrollController _newsScrollController = ScrollController();
  Set<String> _seenNewsIds = <String>{};
  int _pendingNewNews = 0;

  static const List<String> _categories = [
    'الكل',
    'عام',
    'ثقافة',
    'رياضة',
    'مجتمع',
    'تعليم',
    'اقتصاد',
  ];
  static const List<String> _sortOptions = [
    'الأحدث',
    'الأقدم',
    'الأكثر تفاعلاً'
  ];

  static const Map<String, IconData> _categoryIcons = {
    'الكل': Icons.apps_rounded,
    'عام': Icons.public_rounded,
    'ثقافة': Icons.menu_book_rounded,
    'رياضة': Icons.sports_soccer_rounded,
    'مجتمع': Icons.groups_rounded,
    'تعليم': Icons.school_rounded,
    'اقتصاد': Icons.trending_up_rounded,
  };

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(
          () => _searchQuery = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _newsScrollController.dispose();
    super.dispose();
  }

  List<NewsItem> _sortedByDate(List<NewsItem> all) {
    final list = List<NewsItem>.of(all);
    list.sort((a, b) => (b.createdAt ?? DateTime(1970))
        .compareTo(a.createdAt ?? DateTime(1970)));
    return list;
  }

  List<NewsItem> _filter(List<NewsItem> all) {
    var list = all;
    if (_selectedCategory != 'الكل') {
      list = list.where((n) => n.category == _selectedCategory).toList();
    }
    if (_searchQuery.isNotEmpty) {
      list = list
          .where((n) =>
              n.title.toLowerCase().contains(_searchQuery) ||
              n.subtitle.toLowerCase().contains(_searchQuery) ||
              n.category.toLowerCase().contains(_searchQuery))
          .toList();
    }
    list.sort((a, b) {
      if (_selectedSort == 'الأقدم') {
        return (a.createdAt ?? DateTime(1970))
            .compareTo(b.createdAt ?? DateTime(1970));
      }
      if (_selectedSort == 'الأكثر تفاعلاً') {
        final aScore = a.views + a.likes * 3 + a.comments * 2;
        final bScore = b.views + b.likes * 3 + b.comments * 2;
        return bScore.compareTo(aScore);
      }
      return (b.createdAt ?? DateTime(1970))
          .compareTo(a.createdAt ?? DateTime(1970));
    });
    return list;
  }

  void _trackIncomingNews(List<NewsItem> all) {
    final ids = all.map((item) => item.id).where((id) => id.isNotEmpty).toSet();
    if (_seenNewsIds.isEmpty) {
      _seenNewsIds = ids;
      return;
    }
    final newCount = ids.difference(_seenNewsIds).length;
    _seenNewsIds = ids;
    if (newCount == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_newsScrollController.hasClients &&
          _newsScrollController.offset > 100) {
        setState(() => _pendingNewNews += newCount);
      }
    });
  }

  Future<void> _showNewNews() async {
    setState(() => _pendingNewNews = 0);
    if (_newsScrollController.hasClients) {
      await _newsScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  List<NewsItem> _trending(List<NewsItem> all) {
    final list = List<NewsItem>.of(all);
    list.sort(
        (a, b) => (b.views + b.likes * 3).compareTo(a.views + a.likes * 3));
    return list.take(8).toList();
  }

  void _clearSearch() {
    _searchController.clear();
    if (mounted) setState(() => _searchQuery = '');
  }

  void _open(NewsItem item) =>
      Navigator.pushNamed(context, AppRoutes.newsView, arguments: item);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: OfflineStreamBuilder<List<NewsItem>>(
        stream: _newsService.getNewsStream(),
        onlineBuilder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && _loading) {
            return const _NewsSkeleton();
          }
          if (snapshot.hasError) {
            return _ErrorState(onRetry: () => setState(() {}));
          }
          final all = _sortedByDate(snapshot.data ?? const []);
          _trackIncomingNews(all);
          _loading = false;
          return _buildContent(theme, all);
        },
        cacheBuilder: (context) => FutureBuilder(
          future: CacheService.getNews(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const _NewsSkeleton();
            final all = (snapshot.data ?? [])
                .map((j) => NewsItem.fromJson(
                      j,
                      (j['_cacheId'] ?? j['id'] ?? '').toString(),
                    ))
                .where((item) => item.id.isNotEmpty)
                .toList();
            return Scaffold(
              body: ColoredBox(
                color: theme.colorScheme.surface,
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 16),
                      color: theme.colorScheme.errorContainer
                          .withValues(alpha: 0.3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.wifi_off_rounded,
                              size: 16,
                              color: Theme.of(context).colorScheme.error),
                          const SizedBox(width: 8),
                          const Text('وضع غير متصل',
                              style:
                                  TextStyle(color: Colors.grey, fontSize: 12)),
                        ],
                      ),
                    ),
                    Expanded(child: _buildContent(theme, _sortedByDate(all))),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(ThemeData theme, List<NewsItem> all) {
    final filtered = _filter(all);
    final showHero = _selectedCategory == 'الكل' && _searchQuery.isEmpty;
    final featured = showHero && all.isNotEmpty ? all.first : null;
    final trending = showHero ? _trending(all) : <NewsItem>[];
    final rest = filtered;

    final categoryCounts = <String, int>{};
    for (final n in all) {
      if (n.category.isNotEmpty) {
        categoryCounts[n.category] = (categoryCounts[n.category] ?? 0) + 1;
      }
    }

    return Stack(
      children: [
        CustomScrollView(
          controller: _newsScrollController,
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildAppBar(theme),
            SliverToBoxAdapter(
                child: _buildCategoryChips(theme, categoryCounts)),
            SliverToBoxAdapter(child: _buildSortControls(theme)),
            if (featured != null)
              SliverToBoxAdapter(child: _FeaturedHero(item: featured)),
            if (trending.length > 1)
              SliverToBoxAdapter(child: _buildTrending(theme, trending)),
            SliverToBoxAdapter(
              child: _SectionHeader(
                title: _selectedCategory == 'الكل'
                    ? 'كل الأخبار'
                    : _selectedCategory,
                count: rest.length,
              ),
            ),
            if (rest.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyNews(
                  filtered:
                      _searchQuery.isNotEmpty || _selectedCategory != 'الكل',
                  onClear: () {
                    setState(() => _selectedCategory = 'الكل');
                    _clearSearch();
                  },
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                sliver: SliverList.separated(
                  itemCount: rest.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _NewsCard(
                      item: rest[i], index: i, newsService: _newsService),
                ),
              ),
          ],
        ),
        if (_pendingNewNews > 0)
          Positioned(
            top: 92,
            left: 24,
            right: 24,
            child: Material(
              color: theme.colorScheme.primary,
              elevation: 4,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                onTap: _showNewNews,
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_upward_rounded,
                          size: 18, color: theme.colorScheme.onPrimary),
                      const SizedBox(width: 6),
                      Text(
                        '$_pendingNewNews ${_pendingNewNews == 1 ? 'خبر جديد' : 'أخبار جديدة'}',
                        style: TextStyle(
                          color: theme.colorScheme.onPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSortControls(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in _sortOptions)
                Semantics(
                  button: true,
                  selected: _selectedSort == option,
                  label: 'ترتيب الأخبار: $option',
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedSort = option),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: _selectedSort == option
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        option,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _selectedSort == option
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(ThemeData theme) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: QurityAppBar.headerColorFor(theme.brightness),
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 10,
      title: const Row(
        children: [
          HeaderHomeButton(),
          SizedBox(width: 10),
          Expanded(
            child: Text('أخبار القرية',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      actions: [
        HeaderAddButton(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.newsAdd),
          tooltip: 'إضافة خبر',
        ),
        ...CommonAppBarActions.actions(context),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(74),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: TextField(
            controller: _searchController,
            style: TextStyle(color: theme.colorScheme.onSurface),
            decoration: InputDecoration(
              hintText: 'ابحث في الأخبار...',
              prefixIcon: Icon(Icons.search_rounded,
                  color: theme.colorScheme.onSurfaceVariant),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: _clearSearch,
                    )
                  : null,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(ThemeData theme, Map<String, int> categoryCounts) {
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (context, i) {
          final cat = _categories[i];
          final selected = cat == _selectedCategory;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = cat),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _categoryIcons[cat] ?? Icons.label_outline_rounded,
                    size: 16,
                    color: selected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    cat,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                  if (cat != 'الكل' && (categoryCounts[cat] ?? 0) > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white.withValues(alpha: 0.25)
                            : theme.colorScheme.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${categoryCounts[cat]}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: selected
                              ? Colors.white
                              : theme.colorScheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTrending(ThemeData theme, List<NewsItem> trending) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
              const Text('الأكثر قراءة',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 1.5,
                  color:
                      theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: trending.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final n = trending[i];
              return GestureDetector(
                onTap: () => _open(n),
                child: SizedBox(
                  width: 152,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: _thumb(n),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '#${i + 1}',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(n.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _thumb(NewsItem item) => _NewsThumb(item: item, iconSize: 40);
}

class _FeaturedHero extends StatelessWidget {
  const _FeaturedHero({required this.item});
  final NewsItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () =>
          Navigator.pushNamed(context, AppRoutes.newsView, arguments: item),
      child: Container(
        height: 250,
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _NewsThumb(item: item, iconSize: 60),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.45, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.88),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (item.category.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(item.category,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800)),
                            ),
                          const SizedBox(width: 8),
                          const Icon(Icons.star_rounded,
                              size: 13, color: Color(0xFFFFC107)),
                          const SizedBox(width: 4),
                          const Text('الخبر الرئيسي',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const Spacer(),
                      Text(item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 21,
                              height: 1.25)),
                      const SizedBox(height: 6),
                      if (item.subtitle.isNotEmpty)
                        Text(item.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 13,
                                height: 1.4)),
                      const SizedBox(height: 10),
                      _NewsMeta(item: item, light: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 400.ms);
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 8),
          Text(title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({
    required this.item,
    required this.index,
    required this.newsService,
  });
  final NewsItem item;
  final int index;
  final NewsService newsService;

  String get _readingTime {
    final words = (item.subtitle.isNotEmpty
            ? '${item.title} ${item.subtitle}'
            : item.title)
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    final minutes = (words / 200).ceil();
    return minutes < 1 ? 'دقيقة' : '$minutes دقائق';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasTitle = item.title.trim().isNotEmpty;
    final authorName = item.authorName?.trim();
    final imageUrl = item.imageUrl;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () =>
              Navigator.pushNamed(context, AppRoutes.newsView, arguments: item),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: theme.colorScheme.primaryContainer
                            .withValues(alpha: 0.5),
                        child: (authorName != null && authorName.isNotEmpty)
                            ? Text(
                                authorName.substring(0, 1),
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: theme.colorScheme.primary,
                                ),
                              )
                            : Icon(Icons.person_rounded,
                                size: 22, color: theme.colorScheme.primary),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            (authorName?.isNotEmpty ?? false)
                                ? authorName ?? 'أحد أهالي القرية'
                                : 'أحد أهالي القرية',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.date.isNotEmpty ? item.date : relativeTimeLabelAr(item.createdAt)} · $_readingTime',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'مشاركة الخبر',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      icon: Icon(Icons.share_rounded,
                          size: 18, color: theme.colorScheme.onSurfaceVariant),
                      onPressed: () => ShareService.shareContent(
                        title: item.title,
                        body: item.subtitle,
                        imageUrls: item.imageUrl.isNotEmpty
                            ? [item.imageUrl]
                            : const [],
                      ),
                    ),
                  ],
                ),
                if (item.category.isNotEmpty && item.category != 'عام') ...[
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(alpha: 0.3),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      '# ${item.category}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
                if (hasTitle) ...[
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 15.5,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (item.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    item.subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.6,
                      fontSize: 13.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.9),
                    ),
                    maxLines: hasTitle ? 3 : 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (imageUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 200,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AppImageCache.image(
                        url: imageUrl,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        memCacheWidth: 800,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  child: _NewsMeta(item: item, newsService: newsService),
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate(delay: (index * 40).ms)
        .fade(duration: 300.ms)
        .slideY(begin: 0.06);
  }
}

class _LiveNewsCommentCount extends StatelessWidget {
  const _LiveNewsCommentCount({
    required this.item,
    required this.newsService,
    required this.style,
  });

  final NewsItem item;
  final NewsService newsService;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: newsService.getCommentsStream(item.id),
      builder: (context, snapshot) {
        final count =
            snapshot.hasData ? snapshot.data!.docs.length : item.comments;
        return _NewsMetaChip(
          icon: Icons.mode_comment_outlined,
          label: '$count',
          style: style,
        );
      },
    );
  }
}

class _NewsMetaChip extends StatelessWidget {
  const _NewsMetaChip({
    required this.icon,
    required this.label,
    required this.style,
  });

  final IconData icon;
  final String label;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: style.color),
        const SizedBox(width: 4),
        Text(label, style: style),
      ],
    );
  }
}

class _NewsMeta extends StatelessWidget {
  const _NewsMeta({required this.item, this.light = false, this.newsService});
  final NewsItem item;
  final bool light;
  final NewsService? newsService;

  String get _readingTime {
    final words = (item.subtitle.isNotEmpty
            ? '${item.title} ${item.subtitle}'
            : item.title)
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    final minutes = (words / 200).ceil();
    return minutes < 1 ? 'دقيقة' : '$minutes دقائق';
  }

  @override
  Widget build(BuildContext context) {
    final color =
        light ? Colors.white70 : Theme.of(context).colorScheme.onSurfaceVariant;
    final style =
        TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color);
    final since = relativeTimeLabelAr(item.createdAt);
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _chip(Icons.visibility_rounded, '${item.views}', style),
        _chip(Icons.favorite_rounded, '${item.likes}', style),
        newsService == null
            ? _chip(Icons.mode_comment_outlined, '${item.comments}', style)
            : _LiveNewsCommentCount(
                item: item,
                newsService: newsService!,
                style: style,
              ),
        _chip(Icons.schedule_rounded, _readingTime, style),
        if (since.isNotEmpty) _chip(Icons.access_time_rounded, since, style),
      ],
    );
  }

  Widget _chip(IconData icon, String label, TextStyle style) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: style.color),
          const SizedBox(width: 3),
          Text(label, style: style),
        ],
      );
}

class _EmptyNews extends StatelessWidget {
  const _EmptyNews({required this.filtered, required this.onClear});
  final bool filtered;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(filtered ? Icons.search_off_rounded : Icons.newspaper_rounded,
                size: 64, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(filtered ? 'لا توجد أخبار مطابقة' : 'لا توجد أخبار بعد',
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              filtered
                  ? 'جرّب تغيير الفئة أو كلمة البحث'
                  : 'كن أول من ينشر خبراً عن القرية',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (filtered) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('عرض الكل'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wifi_off_rounded,
                size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text('تعذر تحميل الأخبار',
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewsSkeleton extends StatelessWidget {
  const _NewsSkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.colorScheme.surfaceContainerHighest;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: List.generate(
        5,
        (i) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Shimmer.fromColors(
            baseColor: base,
            highlightColor: theme.colorScheme.surface,
            child: Container(
              height: i == 0 ? 220 : 130,
              decoration: BoxDecoration(
                color: base,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewsThumb extends StatelessWidget {
  const _NewsThumb({required this.item, this.iconSize = 36});

  final NewsItem item;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url =
        item.imageUrls.isNotEmpty ? item.imageUrls.first : item.imageUrl;
    if (url.isEmpty) {
      return ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Center(
          child: Icon(Icons.newspaper_rounded,
              size: iconSize, color: theme.colorScheme.onSurfaceVariant),
        ),
      );
    }
    return CachedNetworkImage(
      cacheManager: AppImageCache.instance,
      cacheKey: AppImageCache.canonicalKey(url),
      imageUrl: ImageUploadService.optimizeUrl(url, width: 800),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      maxWidthDiskCache: 1000,
      maxHeightDiskCache: 1000,
      placeholder: (c, u) => ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      errorWidget: (c, u, e) => ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Icon(Icons.broken_image_rounded,
            size: iconSize, color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}
