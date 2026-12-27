import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/app_image_cache.dart';
import '../../core/utils/comment_style.dart';
import '../../core/utils/comment_thread_helper.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/role_style.dart';
import '../../core/widgets/shared_cards.dart';
import '../../models/data_models.dart';
import '../../services/forum_service.dart';
import '../../services/moderation_service.dart';
import '../../services/share_service.dart';
import '../../services/user_service.dart';
import '../../widgets/facebook_comment_tile.dart';
import '../../widgets/owner_actions.dart';
import '../../widgets/qurity_app_bar.dart';
import 'create_post.dart';

/// Forum post reader. Opened with a [ForumPost] as route argument
/// (see `AppRoutes.forumPostDetail`).
class ForumPostDetailScreen extends StatefulWidget {
  const ForumPostDetailScreen({super.key, this.forumService});

  /// اختياري لحقن Firestore في الاختبارات (الإنتاج يتركه فارغاً).
  final ForumService? forumService;

  @override
  State<ForumPostDetailScreen> createState() => _ForumPostDetailScreenState();
}

class _ForumPostDetailScreenState extends State<ForumPostDetailScreen> {
  late final ForumService _forumService = widget.forumService ?? ForumService();
  // كسول: لا يُنشأ إلا عند الحاجة (الاختبارات بدون Firebase لا تلمسه).
  late final UserService _userService = UserService();
  final TextEditingController _commentController = TextEditingController();

  ForumPost? _post;
  String _currentUserId = '';
  String _currentUserName = '';
  bool _isSendingComment = false;
  bool _viewCounted = false;
  // حذف التعليق: الأدمن/الأدمن المساعد لأي تعليق، وصاحب التعليق لتعليقه.
  bool _canModerate = false;
  String? _replyToCommentId;
  String? _replyToAuthorName;

  /// متغيرات التقسيم للتعليقات
  int _commentPage = 20; // عدد التعليقات المعروضة حالياً
  bool _hasMoreComments = true; // هل هناك تعليقات إضافية يمكن تحميلها
  bool _loadingMoreComments = false; // هل جاري تحميل المزيد

  /// عدد التعليقات الفعلي من الفرع (يُستخدم في شارة الإحصائية بدلاً من
  /// حقل `comments` المكرر الذي قد ينفصل عن الواقع).
  String? _lastPostIdForCount;
  Future<int>? _commentCountFuture;

  Future<int> _fetchCommentCount(String postId) =>
      _forumService.getCommentCount(postId);

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is ForumPost) _post = args;
    if (!_viewCounted && _post != null && _post!.id.isNotEmpty) {
      _viewCounted = true;
      _forumService.incrementViews(_post!.id);
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    // FirebaseAuth قد لا يكون مهيّأً (اختبارات بدون Firebase) — نتجاهله بأمان.
    User? fetched;
    try {
      fetched = FirebaseAuth.instance.currentUser;
    } catch (_) {
      return;
    }
    final user = fetched;
    if (user == null) return;
    try {
      final userModel = await _userService.getUser(user.uid);
      if (!mounted) return;
      setState(() {
        _currentUserId = user.uid;
        _currentUserName = userModel?.name ?? user.displayName ?? 'مستخدم';
        _canModerate = userModel?.isAdmin ?? false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentUserId = user.uid;
        _currentUserName = user.displayName ?? 'مستخدم';
      });
    }
  }

  Future<void> _refresh() async {
    await _loadUser();
    if (mounted) setState(() {});
  }

  Future<void> _toggleLike(ForumPost post) async {
    if (_currentUserId.isEmpty) {
      AppHelpers.showSnackBar(context, 'يجب تسجيل الدخول للإعجاب',
          isError: true);
      return;
    }
    AppHelpers.hapticLight();
    try {
      await _forumService.toggleLike(post.id, _currentUserId);
    } catch (e) {
      if (mounted) {
        AppHelpers.showSnackBar(context, 'تعذر تحديث الإعجاب', isError: true);
      }
    }
  }

  Future<void> _addComment(ForumPost post) async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    if (_currentUserId.isEmpty) {
      AppHelpers.showSnackBar(context, 'يجب تسجيل الدخول لإضافة تعليق',
          isError: true);
      return;
    }
    setState(() => _isSendingComment = true);
    try {
      await _forumService.addComment(
        post.id,
        _currentUserName,
        text,
        parentId: _replyToCommentId,
        replyToUser: _replyToAuthorName,
      );
      _commentController.clear();
      setState(() {
        _replyToCommentId = null;
        _replyToAuthorName = null;
      });
      // تحديث عدد التعليقات الفعلي من الفرع.
      _commentCountFuture = _fetchCommentCount(post.id);
    } catch (e) {
      if (mounted) {
        AppHelpers.showSnackBar(context, 'تعذر إضافة التعليق', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSendingComment = false);
    }
  }

  /// حذف تعليق — للأدمن/الأدمن المساعد فقط، مع تأكيد مسبق.
  Future<void> _deleteComment(
      ForumPost post, String commentId, String text) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف التعليق'),
        content: Text(
          text.isEmpty
              ? 'هل أنت متأكد من حذف هذا التعليق؟'
              : 'هل أنت متأكد من حذف التعليق: "$text"؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            // أرضية الحذف هادئة موثّقة، والبياض يُثبَّت لأن حبر `FilledButton`
            // الافتراضي في الداكن داكن (`onPrimary`) فوقها فلا يُقرأ.
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _forumService.deleteComment(post.id, commentId);
      // تحديث عدد التعليقات الفعلي من الفرع بعد الحذف.
      _commentCountFuture = _fetchCommentCount(post.id);
    } catch (e) {
      if (mounted) {
        AppHelpers.showSnackBar(context, 'تعذر حذف التعليق — تحقق من الصلاحيات',
            isError: true);
      }
    }
  }

  /// تعديل صاحب منشوره: نفس نموذج الإنشاء بـ`existing`، والنجاح يُغلق الصفحة
  /// لأن المنشور عاد إلى طابور المراجعة.
  Future<void> _openEdit(ForumPost post) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => CreatePostScreen(
              existing: post,
              forumService: widget.forumService,
            )));
    if (saved == true && mounted) Navigator.pop(context);
  }

  Future<bool> _deletePost(ForumPost post) async {
    try {
      await _forumService.deletePost(post.id);
      if (mounted) Navigator.pop(context);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// صفا «تعديل/حذف» لصاحب المنشور فقط — الإدارة تعدّل وتحذف من لوحة التحكم،
  /// لأن قواعد البند ٨ تجيز تعديل المالك لسجله العائد إلى المراجعة وحده.
  Widget? _ownerActions(ForumPost post) {
    if (_currentUserId.isEmpty || _currentUserId != post.userId) return null;
    return OwnerActions(
      keyTag: 'forum-detail',
      ownerId: post.userId,
      currentUserId: _currentUserId,
      itemName: post.title,
      editLabel: 'تعديل المنشور',
      deleteLabel: 'حذف المنشور',
      onEdit: () => _openEdit(post),
      onDelete: () => _deletePost(post),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final passedPost = _post;

    return Scaffold(
      appBar: QurityAppBar(
        title: (passedPost != null && passedPost.title.trim().isNotEmpty)
            ? passedPost.title
            : 'تفاصيل الموضوع',
        actions: [
          if (passedPost != null)
            IconButton(
              tooltip: 'مشاركة',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => ShareService.shareForumPost(passedPost),
            ),
          if (passedPost != null)
            ModerationService.instance.buildMoreOptionsButton(
              context: context,
              targetType: 'forum_post',
              targetId: passedPost.id,
              authorId: passedPost.userId,
              authorName: passedPost.userName,
              contentSnippet: passedPost.title.isNotEmpty
                  ? passedPost.title
                  : passedPost.content,
              onBlocked: () => Navigator.pop(context),
            ),
          // جرس الإشعارات يُضاف تلقائياً من QurityAppBar — لا نكرره هنا.
        ],
      ),
      body: passedPost == null
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: EmptyContentState(
                  icon: Icons.forum_rounded, message: 'تعذر تحميل الموضوع'),
            )
          : StreamBuilder<ForumPost?>(
              initialData: passedPost,
              stream: passedPost.id.isEmpty
                  ? const Stream<ForumPost?>.empty()
                  : _forumService.getPostStream(passedPost.id),
              builder: (context, snapshot) {
                final post = snapshot.data ?? passedPost;
                final ownerRow = _ownerActions(post);
                // إعادة جلب العدد الفعلي عند تغيير المنشور.
                if (_lastPostIdForCount != post.id) {
                  _lastPostIdForCount = post.id;
                  _commentCountFuture = _fetchCommentCount(post.id);
                }
                return Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                          children: [
                            _buildPostCard(theme, post),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Container(
                                  width: 4,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'التعليقات',
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildComments(theme, post),
                            if (ownerRow != null) ...[
                              const SizedBox(height: 20),
                              ownerRow,
                            ],
                          ],
                        ),
                      ),
                    ),
                    _buildCommentBar(theme, post),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildPostCard(ThemeData theme, ForumPost post) {
    final isLiked =
        _currentUserId.isNotEmpty && post.likedBy.contains(_currentUserId);
    final hasDetailTitle = post.title.trim().isNotEmpty;
    final isContentSame =
        hasDetailTitle && post.content.trim() == post.title.trim();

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
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor:
                      theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                  backgroundImage: post.userPhotoUrl.isNotEmpty
                      ? AppImageCache.provider(post.userPhotoUrl)
                      : null,
                  child: post.userPhotoUrl.isEmpty
                      ? Icon(Icons.person_rounded,
                          color: theme.colorScheme.primary)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RoleNameText(
                        name: post.userName.trim().isNotEmpty
                            ? post.userName
                            : 'أحد أهالي القرية',
                        role: post.userRole,
                        sellerType: post.userSellerType,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 12,
                              color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(
                            AppHelpers.formatRelativeDate(post.createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                          if (post.isPinned) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFD54F)
                                    .withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFB8860B)
                                      .withValues(alpha: 0.5),
                                  width: 0.8,
                                ),
                              ),
                              child: const Text(
                                'مثبّت',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFB8860B),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (post.isPinned)
                  Icon(Icons.push_pin_rounded,
                      size: 18, color: theme.colorScheme.primary),
              ],
            ),
            const SizedBox(height: 16),
            if (post.category.isNotEmpty && post.category != 'عام')
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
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
                  child: Text(post.category,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: theme.colorScheme.primary)),
                ),
              ),
            if (hasDetailTitle && !isContentSame)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  post.title,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w900, height: 1.3),
                ),
              ),
            if (post.content.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  post.content,
                  style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.7, color: theme.colorScheme.onSurface),
                ),
              )
            else if (hasDetailTitle)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  post.title,
                  style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.7, color: theme.colorScheme.onSurface),
                ),
              ),
            if (post.imageUrl != null && post.imageUrl!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                height: 260,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant
                        .withValues(alpha: 0.35),
                  ),
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                ),
                clipBehavior: Clip.antiAlias,
                child: AppImageCache.image(
                  url: post.imageUrl!,
                  width: double.infinity,
                  height: 260,
                  fit: BoxFit.cover,
                  memCacheWidth: 1000,
                  placeholder: (context, url) => Container(
                    height: 260,
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 260,
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.6),
                    child: Center(
                      child: Icon(Icons.broken_image_rounded,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Divider(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                _StatChip(
                    icon: Icons.visibility_outlined,
                    label: '${post.views} مشاهدة'),
                const SizedBox(width: 8),
                FutureBuilder<int>(
                  future: _commentCountFuture,
                  initialData: post.comments,
                  builder: (context, snap) {
                    final count = snap.data ?? post.comments;
                    return _StatChip(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: '$count تعليق');
                  },
                ),
                const Spacer(),
                InkWell(
                  onTap: () => _toggleLike(post),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isLiked
                          ? theme.colorScheme.primary.withValues(alpha: 0.12)
                          : theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLiked
                              ? Icons.thumb_up_rounded
                              : Icons.thumb_up_alt_outlined,
                          size: 18,
                          color: isLiked
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${post.likes}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isLiked
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComments(ThemeData theme, ForumPost post) {
    if (post.id.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: EmptyContentState(
            icon: Icons.chat_bubble_outline_rounded,
            message: 'لا توجد تعليقات'),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StreamBuilder<QuerySnapshot>(
          stream: _forumService.getCommentsStreamPaginated(post.id,
              limit: _commentPage),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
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
                ),
              );
            }
            final rawComments = snapshot.data?.docs ?? const [];

            if (rawComments.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: EmptyContentState(
                    icon: Icons.chat_bubble_outline_rounded,
                    message: 'لا توجد تعليقات بعد'),
              );
            }
            final comments = CommentThreadHelper.orderDocs(rawComments);
            final visibleComments = comments.take(_commentPage).toList();
            _hasMoreComments = comments.length > visibleComments.length;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: visibleComments.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final doc = visibleComments[index];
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
                      key: ValueKey('forum-comment-delete-${doc.id}'),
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
                      currentUserId: _currentUserId,
                      isAdmin: _canModerate,
                      onLike: () => _forumService.toggleCommentLike(
                          post.id, doc.id, _currentUserId),
                      onReply: () {
                        setState(() {
                          _replyToCommentId = doc.id;
                          _replyToAuthorName =
                              data['userName'] as String? ?? 'مستخدم';
                        });
                      },
                      onEdit: (newText) =>
                          _forumService.editComment(post.id, doc.id, newText),
                      onDelete: () => _deleteComment(post, doc.id, commentText),
                    );
                  },
                ),
                // زر "عرض المزيد" للتعليقات الإضافية
                if (_hasMoreComments && !_loadingMoreComments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _loadMoreComments,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('عرض المزيد من التعليقات'),
                      ),
                    ),
                  ),
                if (_loadingMoreComments)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  /// إظهار دفعة إضافية من التعليقات المرتبة محليًا، دون إعادة طلب أو تكرار.
  Future<void> _loadMoreComments() async {
    if (_loadingMoreComments) return;
    setState(() => _loadingMoreComments = true);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    setState(() {
      _commentPage += 20;
      _loadingMoreComments = false;
    });
  }

  Widget _buildCommentBar(ThemeData theme, ForumPost post) {
    final canComment = _currentUserId.isNotEmpty;
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
            top: BorderSide(
                color:
                    theme.colorScheme.outlineVariant.withValues(alpha: 0.4))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyToCommentId != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color:
                    theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.reply_rounded,
                      size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'الرد على ${_replyToAuthorName ?? 'التعليق'}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary),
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
                  enabled: canComment && !_isSendingComment,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _addComment(post),
                  decoration: InputDecoration(
                    hintText: _replyToCommentId != null
                        ? 'اكتب ردك هنا...'
                        : (canComment
                            ? 'أضف تعليقاً...'
                            : 'سجّل الدخول لإضافة تعليق'),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: canComment && !_isSendingComment
                    ? () => _addComment(post)
                    : null,
                icon: _isSendingComment
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
