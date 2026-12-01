import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/phone_validator.dart';
import '../../models/pitch_booking_model.dart';
import '../../services/pitch_booking_service.dart';
import '../../services/share_service.dart';
import '../../services/user_service.dart';
import '../../widgets/qurity_app_bar.dart';
import '../../widgets/service_step_header.dart';

const Color _kYouthPrimary = Color(0xFF15803D);
const Color _kYouthDark = Color(0xFF14532D);

/// شاشة مركز شباب قرية أبودشيشة المتكاملة مع نظام حجز ملعب كرة القدم الذري.
class YouthCenterScreen extends StatefulWidget {
  const YouthCenterScreen({
    super.key,
    this.bookingService,
    this.userService,
    this.currentUserId,
    this.isAdminOverride,
    this.nowOverride,
  });

  final PitchBookingService? bookingService;
  final UserService? userService;
  final String? currentUserId;
  final bool? isAdminOverride;
  final DateTime? nowOverride;

  @override
  State<YouthCenterScreen> createState() => _YouthCenterScreenState();
}

class _YouthCenterScreenState extends State<YouthCenterScreen>
    with SingleTickerProviderStateMixin {
  late final PitchBookingService _bookingService =
      widget.bookingService ?? PitchBookingService();
  late final UserService? _userService = widget.userService ??
      (Firebase.apps.isNotEmpty ? UserService() : null);
  late final TabController _tabController =
      TabController(length: 3, vsync: this);

  late DateTime _selectedDate = _todayDate();
  bool _isAdmin = false;

  DateTime get _now => widget.nowOverride ?? DateTime.now();

  DateTime _todayDate() {
    final n = _now;
    return DateTime(n.year, n.month, n.day);
  }

  String _resolveUserId() {
    if (widget.currentUserId != null) return widget.currentUserId!;
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  void initState() {
    super.initState();
    _checkAdminRole();
  }

  Future<void> _checkAdminRole() async {
    if (widget.isAdminOverride != null) {
      setState(() => _isAdmin = widget.isAdminOverride!);
      return;
    }
    try {
      final user = await _userService?.getCurrentUser();
      if (user != null && mounted) {
        final role = user.role;
        setState(() =>
            _isAdmin = role == 'admin' || role == 'assistant_admin');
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
    final uid = _resolveUserId();

    return Scaffold(
      appBar: QurityAppBar(
        title: 'مركز شباب أبودشيشة',
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'إدارة الملعب والحجوزات',
              icon: const Icon(Icons.admin_panel_settings_rounded),
              onPressed: () => _openAdminSheet(context),
            ),
          IconButton(
            tooltip: 'مشاركة',
            icon: const Icon(Icons.share_rounded),
            onPressed: () {
              ShareService.shareContent(
                title: 'مركز شباب قرية أبودشيشة ⚽',
                body:
                    'احجز ملعب كرة القدم الخماسي وتابع الأنشطة والبطولات عبر تطبيق قريتي!',
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<PitchSettings>(
        stream: _bookingService.watchSettings(),
        builder: (context, settingsSnap) {
          final settings = settingsSnap.data ?? const PitchSettings();
          return Column(
            children: [
              _buildHeroBanner(theme, isDark, settings),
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
                    color: _kYouthPrimary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                  tabs: const [
                    Tab(text: 'حجز الملعب ⚽'),
                    Tab(text: 'حجوزاتي 📅'),
                    Tab(text: 'عن المركز 🏛️'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildPitchBookingTab(theme, isDark, settings, uid),
                    _buildMyBookingsTab(theme, uid),
                    _buildAboutCenterTab(theme, isDark, settings),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeroBanner(
      ThemeData theme, bool isDark, PitchSettings settings) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [_kYouthPrimary, _kYouthDark],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: _kYouthPrimary.withValues(alpha: 0.25),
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
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.sports_soccer_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مركز شباب قرية أبودشيشة',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'منشأة شبابية ورياضية حكومية • نظام حجز فوري للملعب',
                      style: TextStyle(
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
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _HeroChip(
                icon: Icons.wb_sunny_outlined,
                label: 'نهاراً ${settings.dayPrice.toStringAsFixed(0)} ج/ساعة',
              ),
              _HeroChip(
                icon: Icons.nightlight_round,
                label:
                    'ليلاً بالإضاءة ${settings.nightPrice.toStringAsFixed(0)} ج/ساعة',
              ),
              const _HeroChip(
                icon: Icons.verified_user_outlined,
                label: 'منع الحجز المزدوج تلقائياً',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPitchBookingTab(
    ThemeData theme,
    bool isDark,
    PitchSettings settings,
    String uid,
  ) {
    final dateKey = PitchBooking.formatDateKey(_selectedDate);
    final today = _todayDate();
    final isToday = _selectedDate.year == today.year &&
        _selectedDate.month == today.month &&
        _selectedDate.day == today.day;

    return StreamBuilder<List<PitchBooking>>(
      stream: _bookingService.watchBookingsForDate(dateKey),
      builder: (context, bookingsSnap) {
        final bookings = bookingsSnap.data ?? const <PitchBooking>[];
        final bookingByHour = <int, PitchBooking>{
          for (final b in bookings) b.hour: b,
        };

        final totalHours = settings.closeHour - settings.openHour;
        int freeCount = 0;
        int bookedCount = 0;
        for (int h = settings.openHour; h < settings.closeHour; h++) {
          final past = isToday && h <= _now.hour;
          final existing = bookingByHour[h];
          if (existing != null) {
            bookedCount++;
          } else if (!past) {
            freeCount++;
          }
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            if (!settings.isBookingEnabled) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: Colors.orange.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pause_circle_filled_rounded,
                        color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        settings.maintenanceNote.trim().isNotEmpty
                            ? settings.maintenanceNote.trim()
                            : 'الحجز متوقف مؤقتاً من إدارة مركز الشباب',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: Colors.deepOrange,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // شريط اختيار اليوم (7 أيام قادمة)
            const Text(
              '1. اختر اليوم:',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 7,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final day = today.add(Duration(days: idx));
                  final selected = day.year == _selectedDate.year &&
                      day.month == _selectedDate.month &&
                      day.day == _selectedDate.day;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _selectedDate = day),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 78,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? _kYouthPrimary
                            : theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? _kYouthPrimary
                              : Colors.grey.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _dayLabel(idx, day.weekday),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? Colors.white
                                  : theme.colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${day.day}/${day.month}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.92)
                                  : _kYouthPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 14),

            // ملخص الحالة والدليل اللوني
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
              ),
              child: Row(
                children: [
                  _LegendDot(
                    color: _kYouthPrimary,
                    label: 'متاح ($freeCount)',
                  ),
                  const SizedBox(width: 12),
                  _LegendDot(
                    color: Colors.red.shade700,
                    label: 'محجوز ($bookedCount)',
                  ),
                  const SizedBox(width: 12),
                  const _LegendDot(
                    color: Color(0xFF2563EB),
                    label: 'حجزك',
                  ),
                  const Spacer(),
                  Text(
                    '$totalHours ساعة',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            const Text(
              '2. اختر الساعة المتاحة للحجز:',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
            const SizedBox(height: 8),

            for (int hour = settings.openHour;
                hour < settings.closeHour;
                hour++) ...[
              _buildSlotCard(
                theme: theme,
                settings: settings,
                dateKey: dateKey,
                hour: hour,
                isPast: isToday && hour <= _now.hour,
                existing: bookingByHour[hour],
                currentUid: uid,
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }

  Widget _buildSlotCard({
    required ThemeData theme,
    required PitchSettings settings,
    required String dateKey,
    required int hour,
    required bool isPast,
    required PitchBooking? existing,
    required String currentUid,
  }) {
    final isMine = existing != null &&
        currentUid.isNotEmpty &&
        existing.userId == currentUid;
    final isBlocked = existing?.status == PitchBookingStatus.blocked;
    final isBooked = existing != null;
    final isAvailable = !isBooked && !isPast && settings.isBookingEnabled;
    final isNight = settings.isNightHour(hour);
    final price = settings.priceForHour(hour);

    Color borderColor;
    Color bgColor;
    Color badgeColor;
    String badgeText;
    IconData leadingIcon;

    if (isMine) {
      borderColor = const Color(0xFF2563EB);
      bgColor = const Color(0xFF2563EB).withValues(alpha: 0.08);
      badgeColor = const Color(0xFF2563EB);
      badgeText = 'حجزك أنت • كود ${existing.bookingCode}';
      leadingIcon = Icons.verified_rounded;
    } else if (isBlocked) {
      borderColor = Colors.orange.withValues(alpha: 0.55);
      bgColor = Colors.orange.withValues(alpha: 0.08);
      badgeColor = Colors.deepOrange;
      badgeText = existing?.teamName.isNotEmpty == true
          ? existing!.teamName
          : 'مغلق للإدارة / بطولة';
      leadingIcon = Icons.lock_clock_rounded;
    } else if (isBooked) {
      borderColor = Colors.red.withValues(alpha: 0.45);
      bgColor = Colors.red.withValues(alpha: 0.06);
      badgeColor = Colors.red.shade700;
      final who = existing.teamName.isNotEmpty
          ? existing.teamName
          : existing.userName;
      badgeText = who.isNotEmpty ? 'محجوز — $who' : 'محجوز';
      leadingIcon = Icons.event_busy_rounded;
    } else if (isPast) {
      borderColor = Colors.grey.withValues(alpha: 0.25);
      bgColor = Colors.grey.withValues(alpha: 0.06);
      badgeColor = Colors.grey;
      badgeText = 'انتهى وقته';
      leadingIcon = Icons.history_rounded;
    } else if (!settings.isBookingEnabled) {
      borderColor = Colors.grey.withValues(alpha: 0.3);
      bgColor = Colors.grey.withValues(alpha: 0.06);
      badgeColor = Colors.grey;
      badgeText = 'الحجز متوقف';
      leadingIcon = Icons.pause_circle_outline_rounded;
    } else {
      borderColor = _kYouthPrimary.withValues(alpha: 0.45);
      bgColor = _kYouthPrimary.withValues(alpha: 0.05);
      badgeColor = _kYouthPrimary;
      badgeText = 'متاح — اضغط للحجز';
      leadingIcon =
          isNight ? Icons.nightlight_round : Icons.wb_sunny_rounded;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('pitch-slot-$hour'),
        borderRadius: BorderRadius.circular(14),
        onTap: isAvailable
            ? () => _openBookingWizard(
                  dateKey: dateKey,
                  hour: hour,
                  price: price,
                  isNight: isNight,
                  settings: settings,
                )
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: isMine ? 1.6 : 1.1),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(leadingIcon, color: badgeColor, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      PitchBooking.formatHourRange(hour),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${isNight ? 'فترة مسائية بالإضاءة' : 'فترة نهارية'} • ${price.toStringAsFixed(0)} ج.م',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openBookingWizard({
    required String dateKey,
    required int hour,
    required double price,
    required bool isNight,
    required PitchSettings settings,
  }) async {
    final created = await showModalBottomSheet<PitchBooking>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PitchBookingWizardSheet(
        bookingService: _bookingService,
        userService: _userService,
        currentUserId: _resolveUserId(),
        dateKey: dateKey,
        hour: hour,
        price: price,
        isNight: isNight,
        pitchName: settings.pitchName,
      ),
    );

    if (created != null && mounted) {
      await _showBookingSuccessDialog(created);
    }
  }

  Future<void> _showBookingSuccessDialog(PitchBooking booking) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: _kYouthPrimary, size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'تم حجز الملعب بنجاح! ⚽',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('رقم الحجز: ${booking.bookingNumber}',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              'الموعد: ${booking.dateKey} • ${PitchBooking.formatHourRange(booking.hour)}',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _kYouthPrimary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: _kYouthPrimary.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  const Text(
                    'كود تأكيد الحجز (يُقدم لمشرف الملعب)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _kYouthDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    booking.bookingCode,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                      color: _kYouthDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
            onPressed: () {
              Navigator.pop(ctx);
              _tabController.animateTo(1);
            },
            child: const Text('عرض في حجوزاتي'),
          ),
        ],
      ),
    );
  }

  Widget _buildMyBookingsTab(ThemeData theme, String uid) {
    if (uid.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'يرجى تسجيل الدخول لعرض حجوزاتك في ملعب مركز الشباب',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
          ),
        ),
      );
    }

    return StreamBuilder<List<PitchBooking>>(
      stream: _bookingService.watchMyBookings(uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting &&
            !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snap.data ?? const <PitchBooking>[];
        if (items.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sports_soccer_outlined,
                    size: 54, color: Colors.grey.withValues(alpha: 0.5)),
                const SizedBox(height: 10),
                const Text(
                  'لا توجد حجوزات ملعب مسجلة لك حتى الآن',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  style:
                      FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                  onPressed: () => _tabController.animateTo(0),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('احجز ساعة الآن'),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final b = items[i];
            final stColor = switch (b.status) {
              PitchBookingStatus.confirmed => _kYouthPrimary,
              PitchBookingStatus.completed => const Color(0xFF2563EB),
              PitchBookingStatus.cancelled => Colors.red,
              PitchBookingStatus.blocked => Colors.orange,
            };

            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: stColor.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: stColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          b.status.labelArabic,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: stColor,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        b.bookingNumber,
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${b.dateKey} • ${PitchBooking.formatHourRange(b.hour)}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                  if (b.teamName.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text('الفريق: ${b.teamName}',
                        style: const TextStyle(fontSize: 12.5)),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        'الرسوم: ${b.price.toStringAsFixed(0)} ج.م',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _kYouthPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (b.bookingCode.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _kYouthPrimary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'كود الحجز: ${b.bookingCode}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: _kYouthDark,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (b.status == PitchBookingStatus.confirmed) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                        ),
                        onPressed: () => _confirmCancelBooking(b),
                        icon: const Icon(Icons.cancel_outlined, size: 17),
                        label: const Text('إلغاء الحجز وإتاحة الموعد'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmCancelBooking(PitchBooking booking) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء حجز الملعب'),
        content: Text(
          'هل تريد إلغاء حجز ${booking.dateKey} (${PitchBooking.formatHourRange(booking.hour)})؟ سيُتاح الموعد فوراً لبقية شباب القرية.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تراجع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _bookingService.cancelBooking(booking.id, reason: 'إلغاء من العميل');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم إلغاء الحجز وإتاحة الساعة للحجز من جديد'),
            backgroundColor: _kYouthPrimary,
          ),
        );
      }
    }
  }

  Widget _buildAboutCenterTab(
      ThemeData theme, bool isDark, PitchSettings settings) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const _InfoSectionCard(
          title: 'نبذة عن مركز شباب قرية أبودشيشة',
          icon: Icons.account_balance_rounded,
          color: _kYouthPrimary,
          child: Text(
            'المؤسسة الشبابية والرياضية الرسمية لقرية أبودشيشة، تهدف إلى رعاية الشباب والنشء رياضياً وثقافياً واجتماعياً، وتوفير بيئة آمنة ومنظمة لممارسة كرة القدم والأنشطة الجماعية والمبادرات المجتمعية.',
            style: TextStyle(fontSize: 13, height: 1.6),
          ),
        ),
        const SizedBox(height: 12),
        const _InfoSectionCard(
          title: 'مرافق النادي والمركز',
          icon: Icons.stadium_rounded,
          color: Color(0xFF0284C7),
          child: Column(
            children: [
              _BulletLine(
                  text: 'ملعب كرة قدم خماسي نجيل صناعي مضاء ليلاً'),
              _BulletLine(
                  text: 'صالة أنشطة ثقافية واجتماعية ومكتبة شبابية'),
              _BulletLine(text: 'مقر للندوات التوعوية وفعاليات القرية'),
              _BulletLine(text: 'أكاديمية تدريب للناشئين والأشبال'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _InfoSectionCard(
          title: 'الأنشطة والبطولات',
          icon: Icons.emoji_events_rounded,
          color: Color(0xFFD97706),
          child: Column(
            children: [
              _BulletLine(
                  text: 'تنظيم الدورات الرمضانية ودوري القرية السنوي'),
              _BulletLine(text: 'المشاركة في دوري مراكز الشباب بالمحافظة'),
              _BulletLine(
                  text: 'مبادرات الخدمة العامة والرحلات الشبابية'),
              _BulletLine(text: 'ندوات دينية وثقافية وصحية لأهالي القرية'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _InfoSectionCard(
          title: 'ضوابط حجز واستخدام الملعب',
          icon: Icons.rule_rounded,
          color: Color(0xFF7C3AED),
          child: Column(
            children: [
              _BulletLine(
                  text: 'الحضور قبل موعد الساعة المحجوزة بـ 10 دقائق على الأقل'),
              _BulletLine(
                  text: 'تقديم كود الحجز المكون من 4 أرقام لمشرف الملعب'),
              _BulletLine(
                  text: 'ارتداء أحذية رياضية مخصصة للنجيل الصناعي فقط'),
              _BulletLine(
                  text: 'في حالة الاعتذار، يرجى إلغاء الحجز مبكراً لإتاحة الفرصة لغيرك'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _InfoSectionCard(
          title: 'الموقع ومواعيد العمل',
          icon: Icons.location_on_rounded,
          color: _kYouthPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('الموقع: قرية أبودشيشة - المنطقة الرياضية',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'ساعات العمل: يومياً من ${settings.openHour}:00 ص حتى 12:00 منتصف الليل',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openAdminSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _YouthCenterAdminSheet(
        bookingService: _bookingService,
        adminUid: _resolveUserId(),
        initialDate: _selectedDate,
      ),
    );
  }

  String _dayLabel(int offset, int weekday) {
    if (offset == 0) return 'اليوم';
    if (offset == 1) return 'غداً';
    const names = {
      DateTime.saturday: 'السبت',
      DateTime.sunday: 'الأحد',
      DateTime.monday: 'الإثنين',
      DateTime.tuesday: 'الثلاثاء',
      DateTime.wednesday: 'الأربعاء',
      DateTime.thursday: 'الخميس',
      DateTime.friday: 'الجمعة',
    };
    return names[weekday] ?? '';
  }
}

/// نافذة حجز الساعة بخطوتين متتاليتين مع معالجة التنافس الذري.
class _PitchBookingWizardSheet extends StatefulWidget {
  const _PitchBookingWizardSheet({
    required this.bookingService,
    required this.userService,
    required this.currentUserId,
    required this.dateKey,
    required this.hour,
    required this.price,
    required this.isNight,
    required this.pitchName,
  });

  final PitchBookingService bookingService;
  final UserService? userService;
  final String currentUserId;
  final String dateKey;
  final int hour;
  final double price;
  final bool isNight;
  final String pitchName;

  @override
  State<_PitchBookingWizardSheet> createState() =>
      _PitchBookingWizardSheetState();
}

class _PitchBookingWizardSheetState extends State<_PitchBookingWizardSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _teamCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  int _step = 0;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final user = await widget.userService?.getCurrentUser();
      if (user != null && mounted) {
        setState(() {
          if (_nameCtrl.text.isEmpty) _nameCtrl.text = user.name;
          if (_phoneCtrl.text.isEmpty) _phoneCtrl.text = user.phone ?? '';
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _teamCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.currentUserId.isEmpty) {
      setState(() => _error = 'يرجى تسجيل الدخول أولاً لإتمام حجز الملعب');
      return;
    }
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'يرجى كتابة اسم الحاجز / الكابتن');
      return;
    }
    final phoneErr = PhoneValidator.validate(phone);
    if (phoneErr != null) {
      setState(() => _error = phoneErr);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      final booking = await widget.bookingService.bookSlotAtomically(
        dateKey: widget.dateKey,
        hour: widget.hour,
        userId: widget.currentUserId,
        userName: name,
        userPhone: PhoneValidator.normalize(phone) ?? phone,
        teamName: _teamCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        priceOverride: widget.price,
      );
      if (mounted) {
        HapticFeedback.mediumImpact();
        Navigator.pop(context, booking);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.sports_soccer_rounded, color: _kYouthPrimary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'حجز ملعب كرة القدم ⚽',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            ServiceStepHeader(
              title: 'خطوات الحجز (${_step + 1} من 2)',
              accentColor: _kYouthPrimary,
              activeStep: _step,
              steps: const ['تفاصيل الموعد', 'البيانات والتأكيد'],
            ),
            const SizedBox(height: 12),
            if (_step == 0) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _kYouthPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: _kYouthPrimary.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.pitchName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 13.5)),
                    const SizedBox(height: 4),
                    Text(
                      'التاريخ: ${widget.dateKey} • ${PitchBooking.formatHourRange(widget.hour)}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.isNight ? 'فترة مسائية بالإضاءة' : 'فترة نهارية'} — الرسوم: ${widget.price.toStringAsFixed(0)} ج.م (تُدفع بالمركز)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _kYouthDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _teamCtrl,
                decoration: InputDecoration(
                  labelText: 'اسم الفريق أو المجموعة (اختياري)',
                  hintText: 'مثال: فريق الصقور / شباب البحري...',
                  prefixIcon: const Icon(Icons.groups_outlined),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                decoration: InputDecoration(
                  labelText: 'ملاحظات إضافية (اختياري)',
                  prefixIcon: const Icon(Icons.note_alt_outlined),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ] else ...[
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'اسم الكابتن / الحاجز *',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'رقم الهاتف للتواصل *',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '• بالضغط على تأكيد، يتم حجز الساعة حصرياً لك ولا يمكن حجزها لأي شخص آخر في نفس التوقيت.',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
            const SizedBox(height: 14),
            ServiceStepNavBar(
              currentStep: _step,
              totalSteps: 2,
              accentColor: _kYouthPrimary,
              submitLabel: 'تأكيد حجز الملعب ⚽',
              submitIcon: Icons.check_circle_rounded,
              isSubmitting: _isSubmitting,
              errorMessage: _error,
              onBack: () => setState(() {
                _error = null;
                _step = 0;
              }),
              onNext: () => setState(() {
                _error = null;
                _step = 1;
              }),
              onSubmit: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// لوحة إدارة مركز الشباب لحجوزات الملعب والأسعار والإيقاف المؤقت.
class _YouthCenterAdminSheet extends StatefulWidget {
  const _YouthCenterAdminSheet({
    required this.bookingService,
    required this.adminUid,
    required this.initialDate,
  });

  final PitchBookingService bookingService;
  final String adminUid;
  final DateTime initialDate;

  @override
  State<_YouthCenterAdminSheet> createState() => _YouthCenterAdminSheetState();
}

class _YouthCenterAdminSheetState extends State<_YouthCenterAdminSheet> {
  late DateTime _date = widget.initialDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateKey = PitchBooking.formatDateKey(_date);

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (_, scrollCtrl) => DecoratedBox(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: StreamBuilder<PitchSettings>(
          stream: widget.bookingService.watchSettings(),
          builder: (context, settingsSnap) {
            final settings = settingsSnap.data ?? const PitchSettings();
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Row(
                  children: [
                    const Icon(Icons.admin_panel_settings_rounded,
                        color: _kYouthPrimary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'إدارة ملعب مركز الشباب',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تفعيل حجز الملعب للشباب',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(settings.isBookingEnabled
                      ? 'الحجز متاح حالياً'
                      : 'الحجز متوقف مؤقتاً'),
                  value: settings.isBookingEnabled,
                  onChanged: (val) {
                    widget.bookingService.updateSettings(
                      PitchSettings(
                        pitchName: settings.pitchName,
                        openHour: settings.openHour,
                        closeHour: settings.closeHour,
                        nightStartHour: settings.nightStartHour,
                        dayPrice: settings.dayPrice,
                        nightPrice: settings.nightPrice,
                        isBookingEnabled: val,
                        maintenanceNote: settings.maintenanceNote,
                      ),
                    );
                  },
                ),
                const Divider(),
                Row(
                  children: [
                    Text(
                      'حجوزات يوم: $dateKey',
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime.now()
                              .subtract(const Duration(days: 30)),
                          lastDate:
                              DateTime.now().add(const Duration(days: 60)),
                        );
                        if (picked != null && mounted) {
                          setState(() => _date = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_month_rounded, size: 18),
                      label: const Text('تغيير اليوم'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<PitchBooking>>(
                  stream: widget.bookingService.watchBookingsForDate(dateKey),
                  builder: (context, snap) {
                    final bookings = snap.data ?? const <PitchBooking>[];
                    if (bookings.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'لا توجد حجوزات نشطة في هذا اليوم',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      );
                    }
                    return Column(
                      children: bookings.map((b) {
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              '${PitchBooking.formatHourRange(b.hour)} • ${b.userName}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              'كود: ${b.bookingCode} • ${b.userPhone.isEmpty ? "حجز إداري" : b.userPhone}'
                              '${b.teamName.isNotEmpty ? " • ${b.teamName}" : ""}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (b.status == PitchBookingStatus.confirmed)
                                  IconButton(
                                    tooltip: 'تأكيد إتمام اللعب',
                                    icon: const Icon(Icons.check_circle_outline,
                                        color: _kYouthPrimary),
                                    onPressed: () => widget.bookingService
                                        .adminMarkCompleted(b.id),
                                  ),
                                IconButton(
                                  tooltip: 'إلغاء الحجز',
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.red),
                                  onPressed: () => widget.bookingService
                                      .cancelBooking(b.id,
                                          reason: 'إلغاء من الإدارة'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});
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

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _InfoSectionCard extends StatelessWidget {
  const _InfoSectionCard({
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
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          child,
        ],
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(Icons.check_circle_rounded,
                size: 14, color: _kYouthPrimary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
