import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_design_tokens.dart';
import '../routes/app_routes.dart';
import '../services/notification_inbox_service.dart';

/// شريط التنقل السفلي الدائم والعصري للتطبيق:
/// يضم زر «الرئيسية» ومربع البحث المتقدم «ابحث عن أي شيء داخل القرية»
/// وزر الإشعارات (أيقونة الجرس فقط مع عدّاد غير المقروء).
class HomeFloatingNavBar extends StatelessWidget {
  const HomeFloatingNavBar({
    super.key,
    required this.onHomeTap,
    this.selectedIndex = 0,
    this.onSearchTap,
    this.onNotificationsTap,
  });

  final VoidCallback onHomeTap;
  final int selectedIndex;
  final VoidCallback? onSearchTap;
  final VoidCallback? onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: isDark ? 0.16 : 0.28),
            ),
            boxShadow: AppShadows.floatingBar(isDark),
          ),
          child: Row(
            children: [
              _HomeNavItem(
                selected: selectedIndex == 0,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onHomeTap();
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AdvancedSearchPill(
                  selected: selectedIndex == 2,
                  isDark: isDark,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (onSearchTap != null) {
                      onSearchTap!();
                    } else {
                      Navigator.pushNamed(context, AppRoutes.globalSearch);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              _BellIconNavItem(
                selected: selectedIndex == 1,
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (onNotificationsTap != null) {
                    onNotificationsTap!();
                  } else {
                    Navigator.pushNamed(
                        context, AppRoutes.notificationsInbox);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeNavItem extends StatelessWidget {
  const _HomeNavItem({
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pillColor = selected
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.08);
    final fgColor =
        selected ? Colors.white : Colors.white.withValues(alpha: 0.84);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 66,
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: pillColor,
            borderRadius: BorderRadius.circular(18),
            border: selected
                ? Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 1,
                  )
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.home_rounded, size: 20, color: fgColor),
              const SizedBox(height: 1.5),
              Text(
                'الرئيسية',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdvancedSearchPill extends StatelessWidget {
  const _AdvancedSearchPill({
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fillColor = isDark
        ? Colors.white.withValues(alpha: selected ? 0.22 : 0.14)
        : Colors.white.withValues(alpha: selected ? 1.0 : 0.94);
    final textColor =
        isDark ? Colors.white.withValues(alpha: 0.92) : const Color(0xFF1F2937);
    final iconColor = isDark ? const Color(0xFF4FC3F7) : AppColors.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? const Color(0xFF4FC3F7)
                  : Colors.white.withValues(alpha: isDark ? 0.22 : 0.70),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 19, color: iconColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'ابحث عن أي شيء داخل القرية',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  size: 14,
                  color: iconColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BellIconNavItem extends StatefulWidget {
  const _BellIconNavItem({
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  State<_BellIconNavItem> createState() => _BellIconNavItemState();
}

class _BellIconNavItemState extends State<_BellIconNavItem> {
  late final String _uid;
  late final Stream<int> _unreadStream;

  @override
  void initState() {
    super.initState();
    String uid = '';
    try {
      uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      uid = '';
    }
    _uid = uid;
    if (_uid.isEmpty) {
      _unreadStream = Stream.value(0);
    } else {
      Stream<int> stream;
      try {
        stream = NotificationInboxService.instance.unreadCount(_uid);
      } catch (_) {
        stream = Stream.value(0);
      }
      _unreadStream = stream;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pillColor = widget.selected
        ? Colors.white.withValues(alpha: 0.24)
        : Colors.white.withValues(alpha: 0.12);

    return StreamBuilder<int>(
      stream: _unreadStream,
      initialData: 0,
      builder: (context, snapshot) {
        final unread = snapshot.data ?? 0;
        return Tooltip(
          message: 'الإشعارات',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: widget.onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: widget.selected
                        ? const Color(0xFFFFD700)
                        : const Color(0xFFFFD700).withValues(alpha: 0.45),
                    width: widget.selected ? 1.4 : 1,
                  ),
                ),
                child: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(
                    unread > 99 ? '99+' : '$unread',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  backgroundColor: const Color(0xFFE53935),
                  child: Icon(
                    unread > 0
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    size: 23,
                    color: const Color(0xFFFFD700),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
