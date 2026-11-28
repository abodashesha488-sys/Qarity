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
    const yellowBg = Color(0xFFFFEB3B);
    const yellowBg2 = Color(0xFFFDE047);
    const blueInk = Color(0xFF0D47A1);
    const blueAccent = Color(0xFF1565C0);

    final now = DateTime.now();
    final timeStr =
        '${now.hour % 12 == 0 ? 12 : now.hour % 12}:${now.minute.toString().padLeft(2, '0')} ${now.hour >= 12 ? 'م' : 'ص'}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 3, 14, 6),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        elevation: 3,
        shadowColor: blueInk.withValues(alpha: 0.22),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showAlertDialog(context, alert),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64, maxHeight: 68),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [yellowBg, yellowBg2],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: blueAccent.withValues(alpha: 0.55),
                width: 1.5,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // شريط علوي أنيق: شارة الخبر العاجل + الوقت + تلميح التفاصيل
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: blueInk,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.campaign_rounded,
                            size: 12,
                            color: yellowBg,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'خبر عاجل للقرية',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      timeStr,
                      style: TextStyle(
                        color: blueInk.withValues(alpha: 0.8),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'التفاصيل',
                          style: TextStyle(
                            color: blueAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.touch_app_rounded,
                          size: 13,
                          color: blueAccent,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // شريط الأخبار المتحرك باستمرار من اليسار لليمين باللون الأزرق
                Expanded(
                  child: _LeftToRightNewsTicker(
                    text: alert.message,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: blueInk,
                      height: 1.25,
                      fontFamily: 'Cairo',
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

/// شريط أخبار أفقي متحرك باستمرار من اليسار لليمين لعرض الخبر العاجل.
class _LeftToRightNewsTicker extends StatefulWidget {
  const _LeftToRightNewsTicker({
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  State<_LeftToRightNewsTicker> createState() => _LeftToRightNewsTickerState();
}

class _LeftToRightNewsTickerState extends State<_LeftToRightNewsTicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  Duration _durationFor(String text) {
    final ms = (text.length * 130 + 4800).clamp(6000, 22000);
    return Duration(milliseconds: ms);
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _durationFor(widget.text),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant _LeftToRightNewsTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _controller.duration = _durationFor(widget.text);
      _controller
        ..reset()
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.maxWidth;
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          maxLines: 1,
          textDirection: TextDirection.rtl,
        )..layout();
        final textWidth = painter.width;

        return ClipRect(
          child: Directionality(
            // تثبيت نظام الإحداثيات من اليسار لليمين لضمان حركة الشريط يسار -> يمين
            textDirection: TextDirection.ltr,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final t = _controller.value;
                final dx = -textWidth + t * (boxWidth + textWidth);
                return Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Positioned(
                      left: dx,
                      child: child!,
                    ),
                  ],
                );
              },
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  widget.text,
                  maxLines: 1,
                  softWrap: false,
                  style: widget.style,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
