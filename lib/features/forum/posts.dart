import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/utils/app_image_cache.dart';
import '../../core/utils/comment_style.dart';
import '../../core/utils/comment_thread_helper.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/role_style.dart';
import '../../core/widgets/shared_cards.dart';
import '../../models/data_models.dart';
import '../../routes/app_routes.dart';
import '../../services/cache_service.dart';
import '../../services/forum_service.dart';
import '../../services/moderation_service.dart';
import '../../services/share_service.dart';
import '../../services/user_service.dart';
import '../../widgets/facebook_comment_tile.dart';
import '../../widgets/offline_stream_builder.dart';
import '../../widgets/qurity_app_bar.dart';

class ForumPostsScreen extends StatefulWidget {
  const ForumPostsScreen({super.key});

  @override
  State<ForumPostsScreen> createState() => _ForumPostsScreenState();
}

class _ForumPostsScreenState extends State<ForumPostsScreen>
    with AutomaticKeepAliveClientMixin {
  final ForumService _forumService = ForumService();
  final UserService _userService = UserService();
  final TextEditingController _searchController = TextEditingController();

  String _selectedFilter = _latestFilter;
  String _topic = 'الكل';
  String _searchQuery = '';
  String _currentUserId = '';
  String _currentUserName = '';
  bool _isAdmin = false;
  bool _isLoadingUser = true;
  final ScrollController _postsScrollController = ScrollController();
  Set<String> _seenPostIds = <String>{};
  int _pendingNewPosts = 0;

  static const String _latestFilter = 'الأحدث';
  static const String _oldestFilter = 'الأقدم';
  static const String _topFilter = 'الأكثر إعجاباً';

  static const List<String> _topics = [
    'الكل',
    'عام',
    'نقاشات',
    'إعلانات القرية',
    'استشارات',
    'شكاوى ومقترحات',
    'طلبات وتواصل',
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initUser();
    _searchController.addListener(_onSearchChanged);
    ModerationService.instance.getBlockedUserIds().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _postsScrollController.dispose();
    super.dispose();
  }

  Future<void> _initUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() => _isLoadingUser = false);
      return;
    }
    try {
      final userModel = await _userService.getUser(user.uid);
      if (!mounted) return;
      setState(() {
        _currentUserId = user.uid;
        _currentUserName = userModel?.name ?? user.displayName ?? 'مستخدم';
        _isAdmin = userModel?.isAdmin ?? false;
        _isLoadingUser = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentUserId = user.uid;
        _currentUserName = user.displayName ?? 'مستخدم';
        _isLoadingUser = false;
      });
    }
  }

  void _onSearchChanged() {
    if (!mounted) return;
    setState(() => _searchQuery = _searchController.text.trim().toLowerCase());
  }

  Future<void> _refresh() async {
    try {
      await _forumService.getLatestPosts(forceRefresh: true);
    } catch (_) {
      // The list is stream driven; a failed cache refresh must not break the UI.
    }
    await _initUser();
    if (mounted) setState(() {});
  }

  List<ForumPost> _applyFilters(List<ForumPost> source) {
    var posts = List<ForumPost>.of(source);
    posts = posts
        .where((p) => !ModerationService.instance.isUserBlockedSync(p.userId))
        .toList();
    if (_topic != 'الكل') {
      posts = posts
          .where((p) => (p.category.isEmpty ? 'عام' : p.category) == _topic)
          .toList();
    }
    posts.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      if (_selectedFilter == _topFilter) {
        final likeCmp = b.likes.compareTo(a.likes);
        if (likeCmp != 0) return likeCmp;
      }
      return _selectedFilter == _oldestFilter
          ? a.createdAt.compareTo(b.createdAt)
          : b.createdAt.compareTo(a.createdAt);
    });
    if (_searchQuery.isEmpty) return posts;
    return posts
        .where((p) =>
            p.userName.toLowerCase().contains(_searchQuery) ||
            p.title.toLowerCase().contains(_searchQuery) ||
            p.content.toLowerCase().contains(_searchQuery))
        .toList();
  }

  void _trackIncomingPosts(List<ForumPost> posts) {
    final ids =
        posts.map((post) => post.id).where((id) => id.isNotEmpty).toSet();
    if (_seenPostIds.isEmpty) {
      _seenPostIds = ids;
      return;
    }
    final newCount = ids.difference(_seenPostIds).length;
    _seenPostIds = ids;
    if (newCount == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final isAwayFromTop = _postsScrollController.hasClients &&
          _postsScrollController.offset > 80;
      if (isAwayFromTop) {
        setState(() => _pendingNewPosts += newCount);
      }
    });
  }

  Future<void> _showNewPosts() async {
    setState(() => _pendingNewPosts = 0);
    if (_postsScrollController.hasClients) {
      await _postsScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: QurityAppBar(
        title: 'مندرة القرية',
        onAdd: () => Navigator.pushNamed(context, AppRoutes.forumCreatePost),
        addTooltip: 'موضوع جديد',
      ),
      body: Column(
        children: [
          _buildFilterHeader(theme),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: _buildContent(theme),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sortPill(ThemeData theme, String value, IconData icon, String short) {
    final selected = _selectedFilter == value;
    return Semantics(
      button: true,
      selected: selected,
      label: 'ترتيب المواضيع: $short',
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? theme.colorScheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 14,
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Text(short,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurface)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'ابحث في المواضيع...',
                    hintStyle: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.6)),
                    prefixIcon: Icon(Icons.search_rounded,
                        color: theme.colorScheme.primary),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear_rounded,
                                color: theme.colorScheme.primary, size: 18),
                            onPressed: _searchController.clear,
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // أزرار الترتيب الحديثة بجانب البحث
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _sortPill(
                        theme, _latestFilter, Icons.schedule_rounded, 'الأحدث'),
                    _sortPill(
                        theme, _oldestFilter, Icons.history_rounded, 'الأقدم'),
                    _sortPill(
                        theme, _topFilter, Icons.favorite_rounded, 'إعجاب'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _topics.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final topic = _topics[index];
                final selected = topic == _topic;
                return ChoiceChip(
                  label: Text(topic),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _topic = topic),
                  selectedColor: theme.colorScheme.secondary,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.4),
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    color:
                        selected ? Colors.white : theme.colorScheme.onSurface,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(ThemeData theme) {
    if (_isLoadingUser) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    return OfflineStreamBuilder<List<ForumPost>>(
      stream: _forumService.getPostsStream(),
      onlineBuilder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (snapshot.hasError && !snapshot.hasData) {
          return _buildErrorState(theme);
        }

        final sourcePosts = snapshot.data ?? const <ForumPost>[];
        _trackIncomingPosts(sourcePosts);
        final posts = _applyFilters(sourcePosts);
        if (posts.isEmpty) {
          final isSearching = _searchQuery.isNotEmpty;
          return _buildStateScroller(
            Column(
              children: [
                EmptyContentState(
                  icon: isSearching
                      ? Icons.search_off_rounded
                      : Icons.forum_rounded,
                  message: isSearching
                      ? 'لا توجد مواضيع مطابقة'
                      : 'لا توجد مواضيع بعد',
                ),
                const SizedBox(height: 8),
                Text(
                  isSearching
                      ? 'جرّب كلمة بحث أخرى'
                      : 'كن أول من يبدأ موضوعاً في مندرة القرية',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          );
        }

        return _buildPostsList(theme, posts);
      },
      cacheBuilder: (context) => FutureBuilder(
        future: CacheService.getForumPosts(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
                child: CircularProgressIndicator(strokeWidth: 2));
          }
          final all = (snapshot.data ?? [])
              .map((j) => ForumPost.fromJson(
                    j,
                    (j['_cacheId'] ?? j['id'] ?? '').toString(),
                  ))
              .where((post) => post.id.isNotEmpty)
              .toList();
          final posts = _applyFilters(all);
          return Scaffold(
            body: ColoredBox(
              color: theme.colorScheme.surface,
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    color:
                        theme.colorScheme.errorContainer.withValues(alpha: 0.3),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.wifi_off, size: 16, color: Colors.grey),
                        SizedBox(width: 8),
                        Text('وضع غير متصل',
                            style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  ),
                  Expanded(
                      child: posts.isEmpty
                          ? _buildStateScroller(const EmptyContentState(
                              icon: Icons.forum_rounded,
                              message: 'لا توجد مواضيع بعد'))
                          : _buildPostsList(theme, posts)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPostsList(ThemeData theme, List<ForumPost> posts) {
    return Stack(
      children: [
        ListView.separated(
          controller: _postsScrollController,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: posts.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) =>
              _buildPostCard(theme, posts[index], index),
        ),
        if (_pendingNewPosts > 0)
          Positioned(
            top: 8,
            left: 24,
            right: 24,
            child: Material(
              color: theme.colorScheme.primary,
              elevation: 4,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                onTap: _showNewPosts,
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
                        '$_pendingNewPosts ${_pendingNewPosts == 1 ? 'منشور جديد' : 'منشورات جديدة'}',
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

  Widget _buildStateScroller(Widget child) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
      children: [child],
    );
  }

  Widget _buildPostCard(ThemeData theme, ForumPost post, int index) {
    final isLiked =
        _currentUserId.isNotEmpty && post.likedBy.contains(_currentUserId);
    final isDark = theme.brightness == Brightness.dark;
    final hasTitle = post.title.trim().isNotEmpty;
    final isContentSame = hasTitle && post.content.trim() == post.title.trim();

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: post.isPinned
              ? const Color(0xFFB8860B).withValues(alpha: 0.6)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
          width: post.isPinned ? 1.5 : 1.0,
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
          onTap: () => Navigator.pushNamed(context, AppRoutes.forumPostDetail,
              arguments: post),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. رأس المنشور: الكاتب والرتبة والوقت والتثبيت
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: post.isPinned
                              ? const Color(0xFFB8860B)
                              : theme.colorScheme.primary
                                  .withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: SizedBox(
                        width: 42,
                        height: 42,
                        child: ClipOval(
                          child: post.userPhotoUrl.isNotEmpty
                              ? AppImageCache.image(
                                  url: post.userPhotoUrl,
                                  width: 42,
                                  height: 42,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => Icon(
                                      Icons.person_rounded,
                                      color: theme.colorScheme.primary,
                                      size: 24),
                                )
                              : Icon(Icons.person_rounded,
                                  color: theme.colorScheme.primary, size: 24),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RoleNameText(
                            name: post.userName.trim().isNotEmpty
                                ? post.userName
                                : 'أحد أهالي القرية',
                            role: post.userRole,
                            sellerType: post.userSellerType,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.schedule_rounded,
                                  size: 11.5,
                                  color: theme.colorScheme.onSurfaceVariant),
                              const SizedBox(width: 4),
                              Text(
                                AppHelpers.formatRelativeDate(post.createdAt),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (post.isPinned)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        margin: const EdgeInsets.only(left: 8),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFFFD54F).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                const Color(0xFFB8860B).withValues(alpha: 0.5),
                            width: 0.8,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.push_pin_rounded,
                                size: 12, color: Color(0xFFB8860B)),
                            SizedBox(width: 4),
                            Text(
                              'مثبّت',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFB8860B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    IconButton(
                      tooltip: 'مشاركة المنشور',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      icon: Icon(Icons.share_rounded,
                          size: 18, color: theme.colorScheme.onSurfaceVariant),
                      onPressed: () => ShareService.shareForumPost(post),
                    ),
                    ModerationService.instance.buildMoreOptionsButton(
                      context: context,
                      targetType: 'forum_post',
                      targetId: post.id,
                      authorId: post.userId,
                      authorName: post.userName,
                      contentSnippet:
                          post.title.isNotEmpty ? post.title : post.content,
                      onBlocked: () => setState(() {}),
                      iconColor: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),

                // 2. تصنيف الموضوع
                if (post.category.isNotEmpty && post.category != 'عام') ...[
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
                      '# ${post.category}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],

                // 3. العنوان والمحتوى (عرض متناسق دون تكرار ودون إخفاء)
                if (hasTitle && !isContentSame) ...[
                  const SizedBox(height: 8),
                  Text(
                    post.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 15.5,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (post.content.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    post.content,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.6,
                      fontSize: 13.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.9),
                    ),
                    maxLines: hasTitle && !isContentSame ? 3 : 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ] else if (hasTitle) ...[
                  const SizedBox(height: 6),
                  Text(
                    post.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.6,
                      fontSize: 13.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.9),
                    ),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                // 4. صورة المنشور (إن وجدت)
                if (post.imageUrl != null && post.imageUrl!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant
                              .withValues(alpha: 0.3),
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: AppImageCache.image(
                        url: post.imageUrl!,
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                        memCacheWidth: 800,
                        placeholder: (context, url) => Container(
                          height: 200,
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: const Center(
                              child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                        errorWidget: (context, url, error) => Container(
                          height: 200,
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.6),
                          child: Center(
                            child: Icon(Icons.broken_image_rounded,
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                // 5. شريط التفاعل السفلي العصري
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
                  child: Row(
                    children: [
                      // زر الإعجاب
                      Semantics(
                        button: true,
                        label: isLiked ? 'إلغاء الإعجاب' : 'الإعجاب بالمنشور',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: _currentUserId.isEmpty
                              ? null
                              : () => _toggleLike(post),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isLiked
                                  ? Colors.red.withValues(alpha: 0.15)
                                  : theme.colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isLiked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 17,
                                  color: isLiked
                                      ? Colors.red
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${post.likes} إعجاب',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: isLiked
                                        ? Colors.red
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // زر التعليقات
                      Semantics(
                        button: true,
                        label: 'فتح التعليقات، ${post.comments} تعليق',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _showComments(post),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 16,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                _LiveCommentCount(
                                  post: post,
                                  forumService: _forumService,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const Spacer(),

                      // عداد المشاهدات
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.remove_red_eye_outlined,
                              size: 15,
                              color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 5),
                          Text(
                            '${post.views} مشاهدة',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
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

  Widget _buildErrorState(ThemeData theme) {
    return _buildStateScroller(
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.errorContainer.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.wifi_off_rounded,
                    size: 40, color: theme.colorScheme.error),
              ),
              const SizedBox(height: 16),
              Text(
                'تعذر تحميل المواضيع',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'تحقق من الاتصال بالإنترنت ثم أعد المحاولة',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleLike(ForumPost post) async {
    if (_currentUserId.isEmpty) return;
    AppHelpers.hapticLight();
    try {
      await _forumService.toggleLike(post.id, _currentUserId);
    } catch (e) {
      if (mounted) {
        AppHelpers.showSnackBar(context, 'تعذر تحديث الإعجاب', isError: true);
      }
    }
  }

  void _showComments(ForumPost post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.96,
        expand: false,
        builder: (_, controller) => CommentsSheet(
          scrollController: controller,
          post: post,
          forumService: _forumService,
          currentUserName: _currentUserName,
          currentUserId: _currentUserId,
          canModerate: _isAdmin,
          canComment: _currentUserId.isNotEmpty,
        ),
      ),
    );
  }
}

class _LiveCommentCount extends StatelessWidget {
  const _LiveCommentCount({
    required this.post,
    required this.forumService,
    required this.style,
  });

  final ForumPost post;
  final ForumService forumService;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: forumService.getCommentsStream(post.id),
      builder: (context, snapshot) {
        final count =
            snapshot.hasData ? snapshot.data!.docs.length : post.comments;
        return Text('$count تعليق', style: style);
      },
    );
  }
}

/// Quick comments sheet used from the posts list.
class CommentsSheet extends StatefulWidget {
  const CommentsSheet({
    super.key,
    required this.post,
    required this.forumService,
    required this.currentUserName,
    this.scrollController,
    this.currentUserId = '',
    this.canModerate = false,
    this.canComment = true,
  });

  final ForumPost post;
  final ForumService forumService;
  final String currentUserName;
  final ScrollController? scrollController;
  final String currentUserId;
  final bool canModerate;
  final bool canComment;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final TextEditingController _commentController = TextEditingController();
  bool _isSending = false;
  String? _replyToCommentId;
  String? _replyToAuthorName;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _addComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || !widget.canComment) return;
    setState(() => _isSending = true);
    try {
      await widget.forumService.addComment(
        widget.post.id,
        widget.currentUserName,
        text,
        parentId: _replyToCommentId,
        replyToUser: _replyToAuthorName,
      );
      _commentController.clear();
      if (_replyToCommentId != null) {
        setState(() {
          _replyToCommentId = null;
          _replyToAuthorName = null;
        });
      }
    } catch (e) {
      if (mounted) {
        AppHelpers.showSnackBar(context, 'تعذر إضافة التعليق', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color:
                    theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                widget.post.title.trim().isNotEmpty
                    ? widget.post.title
                    : widget.post.content,
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Divider(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                height: 1),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: widget.forumService.getCommentsStream(widget.post.id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(
                        child: CircularProgressIndicator(strokeWidth: 2));
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_off_rounded,
                              color: theme.colorScheme.error, size: 28),
                          const SizedBox(height: 8),
                          Text(
                            'تعذر تحميل التعليقات',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: theme.colorScheme.error),
                          ),
                          TextButton.icon(
                            onPressed: () => setState(() {}),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    );
                  }
                  final rawComments = snapshot.data?.docs ?? const [];
                  if (rawComments.isEmpty) {
                    return const EmptyContentState(
                      icon: Icons.chat_bubble_outline_rounded,
                      message: 'لا توجد تعليقات بعد',
                    );
                  }
                  final comments = CommentThreadHelper.orderDocs(rawComments);
                  return ListView.separated(
                    controller: widget.scrollController,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: comments.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final doc = comments[index];
                      final data = doc.data() as Map<String, dynamic>? ??
                          <String, dynamic>{};
                      final photo =
                          (data['userPhotoUrl'] as String? ?? '').trim();
                      final commentText = data['text'] as String? ?? '';
                      final commentAuthor =
                          (data['userId'] as String? ?? '').trim();
                      final createdAt =
                          (data['createdAt'] as Timestamp?)?.toDate();
                      final updatedAt =
                          (data['updatedAt'] as Timestamp?)?.toDate();
                      final likes = (data['likes'] as num?)?.toInt() ?? 0;
                      final likedBy = (data['likedBy'] as List?)
                              ?.map((e) => e.toString())
                              .toList() ??
                          <String>[];
                      final parentId = data['parentId'] as String?;
                      final replyToUser = data['replyToUser'] as String?;

                      return FacebookCommentTile(
                        avatarRadius: CommentStyle.avatarRadius,
                        textStyle: CommentStyle.body(context),
                        commentId: doc.id,
                        authorId: commentAuthor,
                        authorName: data['userName'] as String? ?? 'زائر',
                        authorPhotoUrl: photo,
                        text: commentText,
                        createdAt: createdAt,
                        updatedAt: updatedAt,
                        likes: likes,
                        likedBy: likedBy,
                        parentId: parentId,
                        replyToUser: replyToUser,
                        currentUserId: widget.currentUserId,
                        isAdmin: widget.canModerate,
                        onLike: () => widget.forumService.toggleCommentLike(
                            widget.post.id, doc.id, widget.currentUserId),
                        onReply: () {
                          setState(() {
                            _replyToCommentId = doc.id;
                            _replyToAuthorName =
                                data['userName'] as String? ?? 'مستخدم';
                          });
                        },
                        onEdit: (newText) => widget.forumService
                            .editComment(widget.post.id, doc.id, newText),
                        onDelete: () => widget.forumService
                            .deleteComment(widget.post.id, doc.id),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 12,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyToCommentId != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer
                            .withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.reply_rounded,
                              size: 16, color: theme.colorScheme.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'الرد على ${_replyToAuthorName ?? "تعليق"}',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          InkWell(
                            onTap: () => setState(() {
                              _replyToCommentId = null;
                              _replyToAuthorName = null;
                            }),
                            child: const Icon(Icons.close_rounded, size: 16),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          enabled: widget.canComment && !_isSending,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _addComment(),
                          decoration: InputDecoration(
                            hintText: widget.canComment
                                ? 'أضف تعليقاً...'
                                : 'سجّل الدخول لإضافة تعليق',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            filled: true,
                            fillColor: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.4),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.4),
                                  width: 1.5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton.filled(
                        onPressed: widget.canComment && !_isSending
                            ? _addComment
                            : null,
                        icon: _isSending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.send_rounded, size: 20),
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
}
