import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_colors.dart';
import '../features/market/available_group_deals_screen.dart';
import '../models/village_alert.dart';
import '../services/alert_service.dart';
import '../services/alert_sound_service.dart';
import 'eshterili_order_sheet.dart';
import 'etsawaqli_market_sheet.dart';
import 'wassalni_ride_sheet.dart';

/// كارت الخدمات السريع في الشاشة الرئيسية بحجم مضغوط مماثل لكارت «حكمة اليوم».
/// يعرض أزرار الخدمات الأربع فقط بشكل عصري وأنيق دون شرح مطوّل:
/// (صفقة اليوم · إشتريلي · إتسوقلي · وصّلني)
class GroupDealHomeCard extends StatefulWidget {
  const GroupDealHomeCard({super.key});

  @override
  State<GroupDealHomeCard> createState() => _GroupDealHomeCardState();
}

class _GroupDealHomeCardState extends State<GroupDealHomeCard> {
  AlertService? _alerts;

  Timer? _breakingExpiryTimer;
  StreamSubscription<VillageAlert?>? _breakingSubscription;
  VillageAlert? _breaking;

  @override
  void initState() {
    super.initState();
    try {
      _alerts = AlertService();
      _breakingSubscription =
          _alerts!.watchLiveBreaking().listen(_onBreakingChanged);
    } catch (_) {
      // في بيئات الاختبار قبل تهيئة Firebase نكتفي بعرض أزرار الخدمات.
    }
  }

  @override
  void dispose() {
    _breakingExpiryTimer?.cancel();
    _breakingSubscription?.cancel();
    super.dispose();
  }

  void _onBreakingChanged(VillageAlert? breaking) {
    if (!mounted) return;
    _breakingExpiryTimer?.cancel();
    _breakingExpiryTimer = null;
    _breaking = breaking;

    if (breaking != null && breaking.mode == VillageAlertMode.sound) {
      final stamp = breaking.updatedAt?.millisecondsSinceEpoch ?? 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(AlertSound.ringOnce('alert_ring_breaking_$stamp'));
        }
      });
    }

    final expiresAt = breaking?.expiresAt;
    if (expiresAt != null) {
      final delay = expiresAt.difference(DateTime.now());
      if (delay > Duration.zero) {
        _breakingExpiryTimer = Timer(delay, () {
          if (!mounted) return;
          setState(() => _breaking = null);
        });
      }
    }
    setState(() {});
  }

  void _openDeals() {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AvailableGroupDealsScreen(),
      ),
    );
  }

  void _openSheet(Widget sheet) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => sheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_breaking != null) {
      return _buildBreakingBanner(context, _breaking!);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 3, 14, 6),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64, maxHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFF18202C), Color(0xFF111720)]
                : const [Colors.white, Color(0xFFF8FAFC)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : AppColors.primary.withValues(alpha: 0.22),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            _CompactServiceButton(
              title: 'صفقة اليوم',
              icon: Icons.local_fire_department_rounded,
              color: const Color(0xFFD97706),
              isDark: isDark,
              onTap: _openDeals,
            ),
            const SizedBox(width: 6),
            _CompactServiceButton(
              title: 'إشتريلي',
              icon: Icons.delivery_dining_rounded,
              color: const Color(0xFF2563EB),
              isDark: isDark,
              onTap: () => _openSheet(const EshteriliOrderSheet()),
            ),
            const SizedBox(width: 6),
            _CompactServiceButton(
              title: 'إتسوقلي',
              icon: Icons.shopping_basket_rounded,
              color: const Color(0xFF16A34A),
              isDark: isDark,
              onTap: () => _openSheet(const EtsawaqliMarketSheet()),
            ),
            const SizedBox(width: 6),
            _CompactServiceButton(
              title: 'وصّلني',
              icon: Icons.local_taxi_rounded,
              color: const Color(0xFF7C3AED),
              isDark: isDark,
              onTap: () => _openSheet(const WassalniRideSheet()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreakingBanner(BuildContext context, VillageAlert alert) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgColors = isDark
        ? const [Color(0xFF451A03), Color(0xFF78350F)]
        : const [Color(0xFFFFFBEB), Color(0xFFFEF3C7)];

    final borderColor =
        isDark ? const Color(0xFFF59E0B) : const Color(0xFFEAB308);
    final headerTextColor =
        isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E);
    final messageTextColor =
        isDark ? const Color(0xFFFEF9C3) : const Color(0xFF78350F);
    final hintTextColor =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

    final now = DateTime.now();
    final timeStr =
        '${now.hour % 12 == 0 ? 12 : now.hour % 12}:${now.minute.toString().padLeft(2, '0')} ${now.hour >= 12 ? 'م' : 'ص'}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 3, 14, 6),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        elevation: 2.5,
        shadowColor: borderColor.withValues(alpha: 0.25),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showAlertDialog(context, alert),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64, maxHeight: 68),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: bgColors,
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: 1.5,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFDC2626).withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'تنبيه عاجل',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'إدارة القرية • $timeStr',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: headerTextColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        alert.message,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: messageTextColor,
                          height: 1.25,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_left_rounded,
                  size: 20,
                  color: hintTextColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAlertDialog(BuildContext context, VillageAlert alert) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded,
                color: Color(0xFFDC2626), size: 24),
            SizedBox(width: 8),
            Text(
              'تنبيه عاجل من إدارة القرية',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontFamily: 'Cairo',
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            alert.message,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFamily: 'Cairo',
              height: 1.6,
            ),
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'حسناً، فهمت',
              style: TextStyle(fontFamily: 'Cairo'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactServiceButton extends StatelessWidget {
  const _CompactServiceButton({
    required this.title,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final ink = AppColors.readableInk(color, brightness);

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: isDark ? 0.24 : 0.13),
                  color.withValues(alpha: isDark ? 0.12 : 0.05),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: color.withValues(alpha: isDark ? 0.45 : 0.30),
                width: 1.1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 19, color: ink),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: TextStyle(
                      color: ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
