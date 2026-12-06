import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/utils/contact_links.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/launch_link.dart';
import '../../core/utils/phone_validator.dart';
import '../../models/data_models.dart';
import '../../models/pitch_booking_model.dart';
import '../../models/youth_center_models.dart';
import '../../services/pitch_booking_service.dart';
import '../../services/share_service.dart';
import '../../services/user_service.dart';
import '../../services/youth_center_service.dart';
import '../../widgets/full_fit_image.dart';
import '../../widgets/qurity_app_bar.dart';
import '../../widgets/service_step_header.dart';
import 'village_content_admin.dart';

const Color _kYouthPrimary = Color(0xFF15803D);
const Color _kYouthDark = Color(0xFF14532D);

/// شاشة مركز شباب قرية أبودشيشة المتكاملة:
/// 1) عن المركز ومجلس الإدارة والتواصل
/// 2) حجز ملعب كرة القدم (تقويم شهري + ساعات متتالية + حجز متعدد الأيام)
/// 3) أرشيف البطولات والإنجازات والفعاليات
/// 4) حجوزاتي
class YouthCenterScreen extends StatefulWidget {
  const YouthCenterScreen({
    super.key,
    this.bookingService,
    this.youthCenterService,
    this.userService,
    this.currentUserId,
    this.isAdminOverride,
    this.nowOverride,
  });

  final PitchBookingService? bookingService;
  final YouthCenterService? youthCenterService;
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
  late final YouthCenterService _youthService =
      widget.youthCenterService ?? YouthCenterService();
  late final UserService? _userService = widget.userService ??
      (Firebase.apps.isNotEmpty ? UserService() : null);
  late final TabController _tabController =
      TabController(length: 4, vsync: this);

  late DateTime _selectedDate = _todayDate();
  late DateTime _focusedMonth = DateTime(_todayDate().year, _todayDate().month);
  final Set<int> _selectedHours = <int>{};

  // وضع الحجز: 0 = يوم وساعات متتالية، 1 = أيام وساعات محددة (متعدد)
  int _bookingMode = 0;
  final Set<String> _multiDateKeys = <String>{};
  final Set<int> _multiHours = <int>{};

  // تصفية الأرشيف + نموذج التواصل مع المجلس
  String _archiveFilter = 'all';
  String _inquiryType = 'استفسار';
  final TextEditingController _inquiryMsgCtrl = TextEditingController();
  bool _sendingInquiry = false;

  bool _isSportsAdmin = false;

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
      setState(() => _isSportsAdmin = widget.isAdminOverride!);
      return;
    }
    try {
      final user = await _userService?.getCurrentUser();
      if (user != null && mounted) {
        setState(() => _isSportsAdmin = user.isSportsAdmin);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inquiryMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _updateCoverPhoto(PitchSettings settings) async {
    final url =
        await pickAndUploadImage(context, current: settings.coverImageUrl);
    if (url == null || url.isEmpty || url == settings.coverImageUrl) return;
    await _bookingService
        .updateSettings(settings.copyWith(coverImageUrl: url));
    if (mounted) {
      AppHelpers.showToast('تم تحديث صورة مركز الشباب بنجاح ✅');
    }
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
          if (_isSportsAdmin)
            IconButton(
              tooltip: 'إدارة المركز والملعب',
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
                    'تعرّف على مجلس الإدارة، وتابع البطولات، واحجز ملعب كرة القدم الخماسي عبر تطبيق قرية أبودشيشة!',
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
                  isScrollable: true,
                  tabAlignment: TabAlignment.center,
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
                    fontSize: 12,
                  ),
                  tabs: const [
                    Tab(text: 'عن المركز'),
                    Tab(text: 'الأرشيف'),
                    Tab(text: 'حجز الملعب'),
                    Tab(text: 'حجوزاتي'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildAboutCenterTab(theme, isDark, settings, uid),
                    _buildArchiveTab(theme, isDark),
                    _buildPitchBookingTab(theme, isDark, settings, uid),
                    _buildMyBookingsTab(theme, uid),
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
    final hasCover = settings.coverImageUrl.isNotEmpty;
    if (hasCover) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: LayoutBuilder(
          builder: (context, constraints) => FullFitImage(
            imageUrl: settings.coverImageUrl,
            width: constraints.maxWidth,
            radius: 18,
            minRatio: 0.8,
            maxRatio: 2.2,
            fallback: const SizedBox.shrink(),
          ),
        ),
      );
    }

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
                      'الملعب الخماسي • البطولات • مجلس الإدارة',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isSportsAdmin)
                IconButton.filledTonal(
                  tooltip: 'إضافة صورة المركز',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.35),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _updateCoverPhoto(settings),
                  icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _HeroChip(
                icon: Icons.wb_sunny_rounded,
                label: 'نهار: ${settings.dayPrice.toInt()} ج/س',
              ),
              _HeroChip(
                icon: Icons.nightlight_round,
                label: 'ليل: ${settings.nightPrice.toInt()} ج/س',
              ),
              _HeroChip(
                icon: Icons.access_time_filled_rounded,
                label:
                    '${_shortHour(settings.openHour)} - ${_shortHour(settings.closeHour)}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 1: عن المركز ومجلس الإدارة والتواصل
  // ═══════════════════════════════════════════════════════════════

  Widget _buildAboutCenterTab(
    ThemeData theme,
    bool isDark,
    PitchSettings settings,
    String uid,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        _InfoSectionCard(
          title: 'عن مركز شباب أبودشيشة',
          icon: Icons.account_balance_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                settings.aboutText,
                style: const TextStyle(fontSize: 13, height: 1.55),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.schedule_rounded,
                      size: 17, color: _kYouthPrimary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      settings.workingHoursText,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                  onPressed: () => _tabController.animateTo(2),
                  icon: const Icon(Icons.calendar_month_rounded, size: 18),
                  label: const Text('انتقل لحجز ملعب كرة القدم ⚽'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _InfoSectionCard(
          title: 'مجلس الإدارة الحالي',
          icon: Icons.groups_rounded,
          trailing: _isSportsAdmin
              ? TextButton.icon(
                  onPressed: () => _openAdminSheet(context),
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: const Text('تعديل'),
                )
              : null,
          child: settings.boardMembers.isEmpty
              ? Text(
                  'لم يتم تسجيل أعضاء مجلس الإدارة بعد. يمكن لأدمن الرياضة إضافتهم من لوحة الإدارة.',
                  style: TextStyle(
                      fontSize: 12.5,
                      color: theme.colorScheme.onSurfaceVariant),
                )
              : Column(
                  children: settings.boardMembers.map((m) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: m.photoUrl.isNotEmpty
                                ? () => _showFullScreenImage(
                                      context,
                                      m.photoUrl,
                                      title: '${m.name} — ${m.roleTitle}',
                                    )
                                : null,
                            child: CircleAvatar(
                              radius: 24,
                              backgroundColor:
                                  _kYouthPrimary.withValues(alpha: 0.12),
                              backgroundImage: m.photoUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(m.photoUrl)
                                  : null,
                              child: m.photoUrl.isEmpty
                                  ? const Icon(Icons.person_rounded,
                                      color: _kYouthPrimary, size: 24)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5),
                                ),
                                if (m.roleTitle.isNotEmpty)
                                  Text(
                                    m.roleTitle,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: _kYouthPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                if (m.phone.isNotEmpty)
                                  Text(
                                    m.phone,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (m.phone.isNotEmpty) ...[
                            IconButton.outlined(
                              tooltip: 'اتصال',
                              onPressed: () => launchContactUrl(
                                'tel:${m.phone}',
                                unavailable: 'لا يوجد تطبيق اتصال متاح',
                                failed: 'تعذر بدء المكالمة',
                              ),
                              icon: const Icon(Icons.call_rounded, size: 17),
                            ),
                            const SizedBox(width: 4),
                            IconButton.filledTonal(
                              tooltip: 'واتساب',
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFFDCFCE7),
                                foregroundColor: const Color(0xFF15803D),
                              ),
                              onPressed: () => _openWhatsApp(m.phone, m.name),
                              icon: const Icon(Icons.chat_rounded, size: 17),
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 12),
        _InfoSectionCard(
          title: 'تواصل مع مجلس الإدارة داخل التطبيق',
          icon: Icons.mark_chat_unread_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                children: ['استفسار', 'مقترح', 'شكوى'].map((t) {
                  return ChoiceChip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    selected: _inquiryType == t,
                    selectedColor: _kYouthPrimary.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _inquiryType = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _inquiryMsgCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'اكتب $_inquiryType موجهاً لمجلس إدارة مركز الشباب...',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                onPressed: _sendingInquiry ? null : () => _submitInquiry(uid),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(_sendingInquiry
                    ? 'جاري الإرسال...'
                    : 'إرسال لمجلس الإدارة'),
              ),
              if (_isSportsAdmin || uid.isNotEmpty) ...[
                const Divider(height: 20),
                Text(
                  _isSportsAdmin
                      ? 'الرسائل والمقترحات الواردة للمجلس'
                      : 'رسائلي وردود مجلس الإدارة',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<YouthCenterInquiryItem>>(
                  stream: _isSportsAdmin
                      ? _youthService.watchAllInquiries()
                      : _youthService.watchMyInquiries(uid),
                  builder: (context, snap) {
                    final list = snap.data ?? const <YouthCenterInquiryItem>[];
                    if (list.isEmpty) {
                      return Text(
                        _isSportsAdmin
                            ? 'لا توجد رسائل واردة للمجلس حالياً.'
                            : 'لم ترسل أي رسالة لمجلس الإدارة بعد.',
                        style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant),
                      );
                    }
                    return Column(
                      children: list.map((inq) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _kYouthPrimary.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: _kYouthPrimary.withValues(alpha: 0.2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _MiniBadge(
                                      label: inq.inquiryType,
                                      color: _kYouthPrimary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      inq.userName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12),
                                    ),
                                  ),
                                  _MiniBadge(
                                    label: inq.isReplied
                                        ? 'تم الرد ✅'
                                        : 'قيد المراجعة',
                                    color: inq.isReplied
                                        ? Colors.green.shade700
                                        : Colors.orange.shade800,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(inq.message,
                                  style: const TextStyle(fontSize: 12.5)),
                              if (inq.reply.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.09),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'رد المجلس: ${inq.reply}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.green.shade800,
                                    ),
                                  ),
                                ),
                              ],
                              if (_isSportsAdmin)
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton.icon(
                                    onPressed: () =>
                                        _openInquiryReplyDialog(inq, uid),
                                    icon: const Icon(Icons.reply_rounded,
                                        size: 16),
                                    label: Text(inq.isReplied
                                        ? 'تعديل الرد'
                                        : 'رد على المرسل'),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openWhatsApp(String phone, String label) async {
    final url = egyptianWhatsAppUrl(phone);
    if (url == null) {
      AppHelpers.showToast('رقم واتساب $label غير صالح');
      return;
    }
    await launchContactUrl(
      url,
      unavailable: 'تعذر فتح تطبيق واتساب',
      failed: 'تعذر بدء محادثة واتساب',
    );
  }

  Future<void> _submitInquiry(String uid) async {
    final msg = _inquiryMsgCtrl.text.trim();
    if (msg.isEmpty) {
      AppHelpers.showToast('يرجى كتابة نص الرسالة أولاً');
      return;
    }
    if (uid.isEmpty) {
      AppHelpers.showToast('يرجى تسجيل الدخول أولاً للتواصل مع المجلس');
      return;
    }
    setState(() => _sendingInquiry = true);
    try {
      UserModel? profile;
      try {
        profile = await _userService?.getUser(uid);
      } catch (_) {}
      await _youthService.submitInquiry(
        YouthCenterInquiryItem(
          userId: uid,
          userName: (profile?.name.trim().isNotEmpty == true)
              ? profile!.name.trim()
              : 'أحد شباب القرية',
          userPhone: profile?.phone ?? '',
          inquiryType: _inquiryType,
          message: msg,
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) {
        _inquiryMsgCtrl.clear();
        AppHelpers.showToast('تم إرسال رسالتك لمجلس الإدارة بنجاح ✅');
      }
    } finally {
      if (mounted) setState(() => _sendingInquiry = false);
    }
  }

  Future<void> _openInquiryReplyDialog(
      YouthCenterInquiryItem inq, String uid) async {
    final ctrl = TextEditingController(text: inq.reply);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('الرد على ${inq.userName}'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'اكتب رد مجلس الإدارة هنا...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('إرسال الرد'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null || result.isEmpty) return;
    await _youthService.replyToInquiry(
      inquiry: inq,
      replyText: result,
      repliedByUid: uid.isNotEmpty ? uid : 'sports_admin',
    );
    if (mounted) {
      AppHelpers.showToast('تم إرسال الرد وإشعار المرسل ✅');
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 2: حجز الملعب (التقويم الشهري + ساعات متتالية + حجز متعدد الأيام)
  // ═══════════════════════════════════════════════════════════════

  Widget _buildPitchBookingTab(
    ThemeData theme,
    bool isDark,
    PitchSettings settings,
    String uid,
  ) {
    final selectedDateKey = PitchBooking.formatDateKey(_selectedDate);

    return StreamBuilder<List<PitchBooking>>(
      stream: _bookingService.watchBookingsForMonth(
          _focusedMonth.year, _focusedMonth.month),
      builder: (context, monthSnap) {
        final monthBookings = monthSnap.data ?? const <PitchBooking>[];
        final countsByDate = <String, int>{};
        for (final b in monthBookings) {
          countsByDate[b.dateKey] = (countsByDate[b.dateKey] ?? 0) + 1;
        }
        final totalHoursPerDay =
            (settings.closeHour - settings.openHour).clamp(1, 24);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            if (_isSportsAdmin)
              StreamBuilder<List<PitchBooking>>(
                stream: _bookingService.watchPendingBookings(),
                builder: (context, pendSnap) {
                  final pending = pendSnap.data ?? const <PitchBooking>[];
                  if (pending.isEmpty) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.amber.shade700),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.pending_actions_rounded,
                                color: Colors.amber.shade800),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'طلبات حجز بانتظار موافقة الإدارة (${pending.length})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...pending.map((pb) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${pb.userName} • ${pb.dateKey} (${PitchBooking.formatHourRange(pb.hour)})',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5),
                                  ),
                                  Text(
                                    'هاتف: ${pb.userPhone}${pb.teamName.isNotEmpty ? " • الفريق: ${pb.teamName}" : ""}',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        color:
                                            theme.colorScheme.onSurfaceVariant),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                              backgroundColor: _kYouthPrimary),
                                          onPressed: () async {
                                            await _bookingService
                                                .adminApproveBooking(pb);
                                            if (mounted) {
                                              AppHelpers.showToast(
                                                  'تم تأكيد الحجز وإشعار الحاجز ✅');
                                            }
                                          },
                                          icon: const Icon(
                                              Icons.check_rounded,
                                              size: 16),
                                          label: const Text('موافقة وتأكيد'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.red),
                                        onPressed: () async {
                                          await _bookingService
                                              .adminRejectBooking(pb);
                                          if (mounted) {
                                            AppHelpers.showToast(
                                                'تم رفض الطلب وتحرير الساعة');
                                          }
                                        },
                                        icon: const Icon(Icons.close_rounded,
                                            size: 16),
                                        label: const Text('رفض'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            )),
                      ],
                    ),
                  );
                },
              ),
            if (!settings.isBookingEnabled)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amber.shade700),
                ),
                child: Row(
                  children: [
                    Icon(Icons.engineering_rounded,
                        color: Colors.amber.shade800),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        settings.maintenanceNote.trim().isNotEmpty
                            ? settings.maintenanceNote
                            : 'حجز الملعب متوقف مؤقتاً للصيانة من إدارة المركز',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),

            // تبديل وضع الحجز
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeTabButton(
                      label: 'يوم وساعات متتالية',
                      icon: Icons.today_rounded,
                      selected: _bookingMode == 0,
                      onTap: () => setState(() => _bookingMode = 0),
                    ),
                  ),
                  Expanded(
                    child: _ModeTabButton(
                      label: 'أيام وساعات محددة 🗓️',
                      icon: Icons.date_range_rounded,
                      selected: _bookingMode == 1,
                      onTap: () => setState(() => _bookingMode = 1),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // التقويم الشهري
            _MonthCalendarCard(
              focusedMonth: _focusedMonth,
              today: _todayDate(),
              selectedDate: _selectedDate,
              multiMode: _bookingMode == 1,
              multiDateKeys: _multiDateKeys,
              countsByDate: countsByDate,
              totalHoursPerDay: totalHoursPerDay,
              maxAdvanceDays: _isSportsAdmin ? 365 : settings.maxAdvanceDays,
              onPrevMonth: () => setState(() {
                _focusedMonth =
                    DateTime(_focusedMonth.year, _focusedMonth.month - 1);
              }),
              onNextMonth: () => setState(() {
                _focusedMonth =
                    DateTime(_focusedMonth.year, _focusedMonth.month + 1);
              }),
              onSelectDay: (day) {
                final key = PitchBooking.formatDateKey(day);
                setState(() {
                  if (_bookingMode == 0) {
                    _selectedDate = day;
                    _selectedHours.clear();
                  } else {
                    if (_multiDateKeys.contains(key)) {
                      _multiDateKeys.remove(key);
                    } else {
                      _multiDateKeys.add(key);
                    }
                  }
                });
              },
            ),
            const SizedBox(height: 12),

            if (_bookingMode == 0)
              _buildSingleDayHoursSection(
                theme: theme,
                isDark: isDark,
                settings: settings,
                selectedDateKey: selectedDateKey,
                uid: uid,
              )
            else
              _buildMultiDayBookingSection(
                theme: theme,
                isDark: isDark,
                settings: settings,
                monthBookings: monthBookings,
                uid: uid,
              ),
          ],
        );
      },
    );
  }

  Widget _buildSingleDayHoursSection({
    required ThemeData theme,
    required bool isDark,
    required PitchSettings settings,
    required String selectedDateKey,
    required String uid,
  }) {
    return StreamBuilder<List<PitchBooking>>(
      stream: _bookingService.watchBookingsForDate(selectedDateKey),
      builder: (context, snap) {
        final bookings = snap.data ?? const <PitchBooking>[];
        final byHour = {for (final b in bookings) b.hour: b};
        final hours = [
          for (int h = settings.openHour; h < settings.closeHour; h++) h,
        ];

        final sortedSelected = _selectedHours.toList()..sort();
        final selectedTotal = sortedSelected.fold<double>(
            0.0, (sum, h) => sum + settings.priceForHour(h));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'ساعات العمل ليوم $selectedDateKey',
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 13.5),
                  ),
                ),
                Text(
                  'متاح: ${hours.where((h) => !byHour.containsKey(h) && !PitchBookingService.isSlotInPast(selectedDateKey, h, _now)).length}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _kYouthPrimary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'اضغط على ساعة أو عدة ساعات متتالية ثم اضغط «متابعة لبيانات الحاجز والتأكيد»:',
              style: TextStyle(
                  fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
            ),
            if (sortedSelected.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kYouthPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: _kYouthPrimary.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.playlist_add_check_rounded,
                            color: _kYouthPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تم تحديد ${sortedSelected.length} ${sortedSelected.length == 1 ? "ساعة" : "ساعات"} • الإجمالي: ${selectedTotal.toInt()} ج.م',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _selectedHours.clear()),
                          child: const Text('مسح'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: _kYouthPrimary),
                      onPressed: () {
                        final slots = sortedSelected
                            .map((h) => (dateKey: selectedDateKey, hour: h))
                            .toList();
                        _openBatchBookingWizard(
                          slots: slots,
                          settings: settings,
                          uid: uid,
                        );
                      },
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: const Text('متابعة لبيانات الحاجز والتأكيد'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: hours.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 92,
              ),
              itemBuilder: (context, idx) {
                final h = hours[idx];
                final booking = byHour[h];
                final isPast =
                    PitchBookingService.isSlotInPast(selectedDateKey, h, _now);
                final isSelected = _selectedHours.contains(h);
                return _PitchSlotCard(
                  hour: h,
                  price: settings.priceForHour(h),
                  isNight: settings.isNightHour(h),
                  booking: booking,
                  isPast: isPast,
                  isSelected: isSelected,
                  isBookingEnabled: settings.isBookingEnabled || _isSportsAdmin,
                  isAdmin: _isSportsAdmin,
                  onTap: () {
                    if (booking != null || isPast) return;
                    if (!settings.isBookingEnabled && !_isSportsAdmin) return;
                    setState(() {
                      if (isSelected) {
                        _selectedHours.remove(h);
                      } else {
                        _selectedHours.add(h);
                      }
                    });
                  },
                  onQuickBook: () {
                    if (booking != null || isPast) return;
                    if (!settings.isBookingEnabled && !_isSportsAdmin) return;
                    _openBatchBookingWizard(
                      slots: [(dateKey: selectedDateKey, hour: h)],
                      settings: settings,
                      uid: uid,
                    );
                  },
                  onAdminTap: () => _openSlotAdminActions(
                    dateKey: selectedDateKey,
                    hour: h,
                    existing: booking,
                    uid: uid,
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildMultiDayBookingSection({
    required ThemeData theme,
    required bool isDark,
    required PitchSettings settings,
    required List<PitchBooking> monthBookings,
    required String uid,
  }) {
    final hours = [
      for (int h = settings.openHour; h < settings.closeHour; h++) h,
    ];
    final sortedDays = _multiDateKeys.toList()..sort();
    final sortedHours = _multiHours.toList()..sort();

    // حساب الساعات المتاحة والمتعارضة
    final bookedMap = <String, PitchBooking>{
      for (final b in monthBookings) '${b.dateKey}_${b.hour}': b,
    };

    final availableSlots = <({String dateKey, int hour})>[];
    final conflictedSlots = <({String dateKey, int hour, String reason})>[];
    for (final d in sortedDays) {
      for (final h in sortedHours) {
        if (PitchBookingService.isSlotInPast(d, h, _now)) {
          conflictedSlots.add((dateKey: d, hour: h, reason: 'منتهي'));
        } else if (bookedMap.containsKey('${d}_$h')) {
          conflictedSlots.add((dateKey: d, hour: h, reason: 'محجوز'));
        } else {
          availableSlots.add((dateKey: d, hour: h));
        }
      }
    }

    final total = availableSlots.fold<double>(
        0.0, (sum, s) => sum + settings.priceForHour(s.hour));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoSectionCard(
          title: 'اختيار سريع لتكرار أسبوعي',
          icon: Icons.repeat_rounded,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final wd in const <(int, String)>[
                (DateTime.saturday, 'كل سبت'),
                (DateTime.sunday, 'كل أحد'),
                (DateTime.monday, 'كل إثنين'),
                (DateTime.tuesday, 'كل ثلاثاء'),
                (DateTime.wednesday, 'كل أربعاء'),
                (DateTime.thursday, 'كل خميس'),
                (DateTime.friday, 'كل جمعة'),
              ])
                ActionChip(
                  label: Text('${wd.$2} (4 أسابيع)',
                      style: const TextStyle(fontSize: 11.5)),
                  onPressed: () {
                    final today = _todayDate();
                    final picked = <String>{};
                    var cursor = today;
                    while (picked.length < 4) {
                      if (cursor.weekday == wd.$1) {
                        picked.add(PitchBooking.formatDateKey(cursor));
                      }
                      cursor = cursor.add(const Duration(days: 1));
                    }
                    setState(() {
                      _multiDateKeys
                        ..clear()
                        ..addAll(picked);
                    });
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _InfoSectionCard(
          title: 'اختر الساعة / الساعات المطلوبة (${_multiHours.length})',
          icon: Icons.schedule_rounded,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: hours.map((h) {
              final active = _multiHours.contains(h);
              return FilterChip(
                label: Text(
                  '${_shortHour(h)} (${settings.priceForHour(h).toInt()}ج)',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: active,
                selectedColor: _kYouthPrimary.withValues(alpha: 0.18),
                onSelected: (v) {
                  setState(() {
                    if (v) {
                      _multiHours.add(h);
                    } else {
                      _multiHours.remove(h);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (sortedDays.isNotEmpty && sortedHours.isNotEmpty)
          _InfoSectionCard(
            title: 'ملخص التوفر للأيام المحددة',
            icon: Icons.fact_check_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'الأيام المختارة: ${sortedDays.length} • المتاح للحجز: ${availableSlots.length} ساعة • التعارضات: ${conflictedSlots.length}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
                if (conflictedSlots.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'مواعيد مستبعدة: ${conflictedSlots.take(4).map((c) => "${c.dateKey} (${_shortHour(c.hour)}: ${c.reason})").join("، ")}',
                    style: TextStyle(fontSize: 11.5, color: Colors.orange.shade800),
                  ),
                ],
                const SizedBox(height: 10),
                if (availableSlots.isNotEmpty)
                  FilledButton.icon(
                    style:
                        FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                    onPressed: () {
                      _openBatchBookingWizard(
                        slots: availableSlots,
                        settings: settings,
                        uid: uid,
                      );
                    },
                    icon: const Icon(Icons.check_circle_outline_rounded,
                        size: 18),
                    label: Text(
                      'تأكيد حجز ${availableSlots.length} ساعة (${total.toInt()} ج.م)',
                    ),
                  )
                else
                  const Text(
                    'جميع الساعات المختارة في هذه الأيام محجوزة أو منتهية.',
                    style: TextStyle(color: Colors.red, fontSize: 12),
                  ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
            ),
            child: const Text(
              'اختر يوماً أو أكثر من التقويم أعلاه (أو استخدم التكرار الأسبوعي) ثم حدد الساعات المطلوبة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5),
            ),
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 3: أرشيف المركز (البطولات والإنجازات والفعاليات)
  // ═══════════════════════════════════════════════════════════════

  Widget _buildArchiveTab(ThemeData theme, bool isDark) {
    return StreamBuilder<List<YouthCenterArchiveItem>>(
      stream: _youthService.watchArchive(),
      builder: (context, snap) {
        final all = snap.data ?? const <YouthCenterArchiveItem>[];
        final filtered = _archiveFilter == 'all'
            ? all
            : all.where((a) => a.category.code == _archiveFilter).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            if (_isSportsAdmin) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                onPressed: () => _openArchiveUploadSheet(context),
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: const Text('إضافة بطولة / إنجاز / فعالية للأرشيف 🏆'),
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
                    selected: _archiveFilter == 'all',
                    selectedColor: _kYouthPrimary.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _archiveFilter = 'all'),
                  ),
                  const SizedBox(width: 6),
                  ...YouthCenterArchiveCategory.values.map((cat) {
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(cat.labelArabic,
                            style: const TextStyle(fontSize: 12)),
                        selected: _archiveFilter == cat.code,
                        selectedColor: _kYouthPrimary.withValues(alpha: 0.16),
                        onSelected: (_) =>
                            setState(() => _archiveFilter = cat.code),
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
                    Icon(Icons.emoji_events_outlined,
                        size: 46, color: _kYouthPrimary.withValues(alpha: 0.5)),
                    const SizedBox(height: 8),
                    const Text(
                      'لا توجد بطولات أو فعاليات مضافة في أرشيف المركز بعد',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              )
            else
              ...filtered.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _YouthArchiveCard(
                      item: item,
                      isAdmin: _isSportsAdmin,
                      onImageTap: item.imageUrl.isNotEmpty
                          ? () => _showFullScreenImage(
                                context,
                                item.imageUrl,
                                title: item.title,
                              )
                          : null,
                      onShare: () {
                        ShareService.shareContent(
                          title: '${item.title} — مركز شباب أبودشيشة',
                          body: item.description,
                          imageUrls: item.imageUrl.isNotEmpty
                              ? [item.imageUrl]
                              : const [],
                        );
                      },
                      onDelete: () => _youthService.deleteArchiveItem(item.id),
                    ),
                  )),
          ],
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TAB 4: حجوزاتي
  // ═══════════════════════════════════════════════════════════════

  Widget _buildMyBookingsTab(ThemeData theme, String uid) {
    if (uid.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'يرجى تسجيل الدخول لمتابعة حجوزاتك في ملعب مركز الشباب',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return StreamBuilder<List<PitchBooking>>(
      stream: _bookingService.watchMyBookings(uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final bookings = snap.data ?? const <PitchBooking>[];
        if (bookings.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sports_soccer_outlined,
                      size: 54, color: _kYouthPrimary.withValues(alpha: 0.45)),
                  const SizedBox(height: 12),
                  const Text(
                    'لا توجد حجوزات ملعب مسجلة باسمك حتى الآن',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: bookings.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final b = bookings[i];
            final isConfirmed = b.status == PitchBookingStatus.confirmed;
            final isPending = b.status == PitchBookingStatus.pending;
            final canCancel = PitchBookingService.canUserCancelSlot(
              b,
              _now,
              isSportsAdmin: _isSportsAdmin,
            );
            return _BookingHistoryCard(
              booking: b,
              canCancel: canCancel,
              onShareInvite: isConfirmed
                  ? () {
                      ShareService.shareContent(
                        title: 'دعوة مباراة كرة قدم — مركز شباب أبودشيشة ⚽',
                        body:
                            'التاريخ: ${b.dateKey}\nالساعة: ${PitchBooking.formatHourRange(b.hour)}\nالفريق: ${b.teamName.isNotEmpty ? b.teamName : b.userName}\nرقم الحجز: ${b.bookingNumber}',
                      );
                    }
                  : null,
              onCancel: (isConfirmed || isPending) && canCancel
                  ? () async {
                      await _bookingService.cancelBooking(
                        b.id,
                        reason: 'إلغاء من الحاجز',
                      );
                      if (mounted) {
                        AppHelpers.showToast(
                            'تم إلغاء الحجز وتحرير الساعة للجميع');
                      }
                    }
                  : null,
            );
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // نافذة الحجز (خطوتين: التفاصيل -> بيانات الحاجز والتأكيد)
  // ═══════════════════════════════════════════════════════════════

  Future<void> _openBatchBookingWizard({
    required List<({String dateKey, int hour})> slots,
    required PitchSettings settings,
    required String uid,
  }) async {
    if (uid.isEmpty) {
      AppHelpers.showToast('يرجى تسجيل الدخول أولاً لإتمام الحجز');
      return;
    }

    UserModel? profile;
    try {
      profile = await _userService?.getUser(uid);
    } catch (_) {}

    if (!mounted) return;
    final created = await showModalBottomSheet<List<PitchBooking>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PitchBatchBookingSheet(
        slots: slots,
        settings: settings,
        userId: uid,
        initialName: profile?.name ?? '',
        initialPhone: profile?.phone ?? '',
        bookingService: _bookingService,
        isSportsAdmin: _isSportsAdmin,
        nowOverride: _now,
      ),
    );

    if (created != null && created.isNotEmpty && mounted) {
      setState(() {
        _selectedHours.clear();
        _multiDateKeys.clear();
        _multiHours.clear();
      });
      await _showBookingSuccessDialog(created);
    }
  }

  Future<void> _showBookingSuccessDialog(List<PitchBooking> bookings) async {
    final first = bookings.first;
    final total = bookings.fold<double>(0.0, (s, b) => s + b.price);
    final isPending = first.status == PitchBookingStatus.pending;
    final summaryText = bookings.length == 1
        ? 'رقم الحجز: ${first.bookingNumber}'
        : 'تم تسجيل ${bookings.length} ساعات (كود: ${first.bookingCode})';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              isPending ? Icons.hourglass_top_rounded : Icons.verified_rounded,
              color: isPending ? Colors.amber.shade800 : _kYouthPrimary,
              size: 28,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isPending
                    ? 'تم إرسال طلب الحجز! ⏳'
                    : 'تم حجز الملعب بنجاح! ⚽',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (isPending ? Colors.amber : _kYouthPrimary)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                isPending
                    ? 'الحالة: بانتظار موافقة إدارة مركز الشباب'
                    : 'الحالة: حجز مؤكد',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: isPending ? Colors.amber.shade900 : _kYouthPrimary,
                ),
              ),
            ),
            Text(summaryText,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('التاريخ: ${first.dateKey}'),
            Text(bookings.length == 1
                ? 'الساعة: ${PitchBooking.formatHourRange(first.hour)}'
                : 'عدد الساعات: ${bookings.length} ساعة'),
            Text('الإجمالي: ${total.toInt()} ج.م'),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _kYouthPrimary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Text('كود تأكيد الحجز للمشرف',
                      style: TextStyle(fontSize: 11.5)),
                  const SizedBox(height: 4),
                  Text(
                    first.bookingCode,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                      color: _kYouthPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              ShareService.shareContent(
                title: 'حجز ملعب مركز شباب أبودشيشة ⚽',
                body: bookings.length == 1
                    ? 'تم حجز الملعب ليوم ${first.dateKey} الساعة ${PitchBooking.formatHourRange(first.hour)}\nرقم الحجز: ${first.bookingNumber}'
                    : 'تم حجز ${bookings.length} ساعات بالملعب بدءاً من ${first.dateKey}\nالإجمالي: ${total.toInt()} ج.م',
              );
            },
            icon: const Icon(Icons.share_rounded, size: 17),
            label: const Text('دعوة الفريق'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('تم'),
          ),
        ],
      ),
    );
  }

  Future<void> _openSlotAdminActions({
    required String dateKey,
    required int hour,
    required PitchBooking? existing,
    required String uid,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'إدارة الساعة ${PitchBooking.formatHourRange(hour)} ($dateKey)',
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
              ),
              const SizedBox(height: 12),
              if (existing == null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.orange.shade700),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _bookingService.adminBlockSlot(
                      dateKey: dateKey,
                      hour: hour,
                      adminUid: uid.isNotEmpty ? uid : 'sports_admin',
                    );
                  },
                  icon: const Icon(Icons.block_rounded),
                  label: const Text('حظر الساعة لبطولة / صيانة'),
                )
              else ...[
                ListTile(
                  title: Text('الحاجز: ${existing.userName}'),
                  subtitle: Text(
                      'هاتف: ${existing.userPhone} • كود: ${existing.bookingCode}'),
                ),
                if (existing.status == PitchBookingStatus.pending) ...[
                  FilledButton.icon(
                    style:
                        FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _bookingService.adminApproveBooking(existing);
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('موافقة وتأكيد الحجز ✅'),
                  ),
                  const SizedBox(height: 8),
                ] else if (existing.status == PitchBookingStatus.confirmed) ...[
                  FilledButton.icon(
                    style:
                        FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _bookingService.adminMarkCompleted(existing.id);
                    },
                    icon: const Icon(Icons.check_circle_rounded),
                    label: const Text('تأكيد إتمام اللعب'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _bookingService.cancelBooking(
                      existing.id,
                      reason: 'إلغاء من إدارة المركز',
                    );
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('إلغاء الحجز وتحرير الساعة'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openArchiveUploadSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _YouthArchiveUploadSheet(youthService: _youthService),
    );
  }

  Future<void> _openAdminSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _YouthCenterAdminSheet(bookingService: _bookingService),
    );
  }

  String _shortHour(int h24) {
    final norm = h24 % 24;
    final p = norm < 12 ? 'ص' : 'م';
    final h12 = norm % 12 == 0 ? 12 : norm % 12;
    return '$h12$p';
  }
}

// ═══════════════════════════════════════════════════════════════
// التقويم الشهري والودجات الفرعية
// ═══════════════════════════════════════════════════════════════

class _MonthCalendarCard extends StatelessWidget {
  const _MonthCalendarCard({
    required this.focusedMonth,
    required this.today,
    required this.selectedDate,
    required this.multiMode,
    required this.multiDateKeys,
    required this.countsByDate,
    required this.totalHoursPerDay,
    required this.maxAdvanceDays,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectDay,
  });

  final DateTime focusedMonth;
  final DateTime today;
  final DateTime selectedDate;
  final bool multiMode;
  final Set<String> multiDateKeys;
  final Map<String, int> countsByDate;
  final int totalHoursPerDay;
  final int maxAdvanceDays;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onSelectDay;

  static const _months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final daysInMonth =
        DateUtils.getDaysInMonth(focusedMonth.year, focusedMonth.month);
    final firstWeekday =
        DateTime(focusedMonth.year, focusedMonth.month).weekday;
    // نبدأ الأسبوع من السبت (Sat=6 -> 0, Sun=7 -> 1, Mon=1 -> 2, ... Fri=5 -> 6)
    final leadingEmpty = (firstWeekday + 1) % 7;
    final maxDate = today.add(Duration(days: maxAdvanceDays));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kYouthPrimary.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: onPrevMonth,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  '${_months[focusedMonth.month - 1]} ${focusedMonth.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 14.5),
                ),
              ),
              IconButton(
                onPressed: onNextMonth,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Row(
            children: [
              _WeekdayHeader('س'),
              _WeekdayHeader('ح'),
              _WeekdayHeader('ن'),
              _WeekdayHeader('ث'),
              _WeekdayHeader('ر'),
              _WeekdayHeader('خ'),
              _WeekdayHeader('ج'),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingEmpty + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemBuilder: (context, idx) {
              if (idx < leadingEmpty) return const SizedBox.shrink();
              final dayNum = idx - leadingEmpty + 1;
              final day =
                  DateTime(focusedMonth.year, focusedMonth.month, dayNum);
              final key = PitchBooking.formatDateKey(day);
              final isPast = day.isBefore(today);
              final isTooFar = day.isAfter(maxDate);
              final disabled = isPast || isTooFar;
              final isToday = DateUtils.isSameDay(day, today);
              final isSelected = multiMode
                  ? multiDateKeys.contains(key)
                  : DateUtils.isSameDay(day, selectedDate);
              final bookedCount = countsByDate[key] ?? 0;
              final isFull = bookedCount >= totalHoursPerDay;

              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: disabled ? null : () => onSelectDay(day),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _kYouthPrimary
                        : (isFull && !disabled
                            ? Colors.red.withValues(alpha: 0.12)
                            : (isToday
                                ? _kYouthPrimary.withValues(alpha: 0.12)
                                : Colors.transparent)),
                    borderRadius: BorderRadius.circular(10),
                    border: isToday && !isSelected
                        ? Border.all(color: _kYouthPrimary, width: 1.4)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              isSelected || isToday ? FontWeight.w900 : FontWeight.w700,
                          color: disabled
                              ? Colors.grey.withValues(alpha: 0.45)
                              : (isSelected
                                  ? Colors.white
                                  : theme.colorScheme.onSurface),
                        ),
                      ),
                      if (bookedCount > 0 && !disabled)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: SizedBox(
                            width: 6,
                            height: 6,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? Colors.white
                                    : (isFull
                                        ? Colors.red
                                        : Colors.amber.shade700),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader(this.label);
  final String label;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? _kYouthPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icon,
                size: 15,
                color: selected
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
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

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.color});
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
            fontSize: 10.5, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}

class _PitchSlotCard extends StatelessWidget {
  const _PitchSlotCard({
    required this.hour,
    required this.price,
    required this.isNight,
    required this.booking,
    required this.isPast,
    required this.isSelected,
    required this.isBookingEnabled,
    required this.isAdmin,
    required this.onTap,
    required this.onQuickBook,
    required this.onAdminTap,
  });

  final int hour;
  final double price;
  final bool isNight;
  final PitchBooking? booking;
  final bool isPast;
  final bool isSelected;
  final bool isBookingEnabled;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onQuickBook;
  final VoidCallback onAdminTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBooked = booking != null;
    final isBlocked = booking?.status == PitchBookingStatus.blocked;
    final isPending = booking?.status == PitchBookingStatus.pending;
    final Color accent = isPast
        ? Colors.grey
        : (isBlocked
            ? Colors.orange.shade700
            : (isPending
                ? Colors.amber.shade800
                : (isBooked
                    ? Colors.red.shade600
                    : _kYouthPrimary)));

    final String statusLabel = isPast
        ? 'منتهية'
        : (isBlocked
            ? 'مغلق للإدارة'
            : (isPending
                ? 'بانتظار الموافقة — ${booking!.teamName.isNotEmpty ? booking!.teamName : booking!.userName}'
                : (isBooked
                    ? 'محجوز — ${booking!.teamName.isNotEmpty ? booking!.teamName : booking!.userName}'
                    : (isSelected ? 'مختارة ✓ (${price.toInt()} ج)' : 'متاح — ${price.toInt()} ج'))));

    return Material(
      key: Key('pitch-slot-$hour'),
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: (!isBooked && !isPast && isBookingEnabled) ? onTap : null,
        onLongPress: isAdmin ? onAdminTap : null,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSelected
                ? _kYouthPrimary.withValues(alpha: 0.14)
                : (isBooked || isPast
                    ? accent.withValues(alpha: 0.08)
                    : theme.colorScheme.surface),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? _kYouthPrimary
                  : accent.withValues(alpha: (isBooked || isPast) ? 0.3 : 0.45),
              width: isSelected ? 2 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isNight ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                    size: 14,
                    color: isPast
                        ? Colors.grey
                        : (isNight ? Colors.indigo : Colors.amber.shade800),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      PitchBooking.formatHourRange(hour),
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 11.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!isBooked && !isPast && isBookingEnabled)
                    InkWell(
                      onTap: onQuickBook,
                      child: const Icon(Icons.flash_on_rounded,
                          size: 16, color: _kYouthPrimary),
                    )
                  else if (isAdmin)
                    InkWell(
                      onTap: onAdminTap,
                      child: const Icon(Icons.more_horiz_rounded, size: 16),
                    ),
                ],
              ),
              Text(
                statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingHistoryCard extends StatelessWidget {
  const _BookingHistoryCard({
    required this.booking,
    required this.canCancel,
    this.onShareInvite,
    this.onCancel,
  });

  final PitchBooking booking;
  final bool canCancel;
  final VoidCallback? onShareInvite;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isConfirmed = booking.status == PitchBookingStatus.confirmed;
    final isPending = booking.status == PitchBookingStatus.pending;
    final color = isConfirmed
        ? _kYouthPrimary
        : (isPending
            ? Colors.amber.shade800
            : (booking.status == PitchBookingStatus.completed
                ? Colors.blue
                : Colors.grey));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${booking.dateKey} • ${PitchBooking.formatHourRange(booking.hour)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 13.5),
                ),
              ),
              _MiniBadge(label: booking.status.labelArabic, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'رقم الحجز: ${booking.bookingNumber}  •  كود التأكيد: ${booking.bookingCode}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          if (booking.groupBookingId.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                'ضمن حجز متعدد (${booking.groupBookingId})',
                style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade600),
              ),
            ),
          if (booking.teamName.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('الفريق: ${booking.teamName}',
                style: const TextStyle(fontSize: 12)),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'القيمة: ${booking.price.toInt()} ج.م',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: color, fontSize: 12),
                ),
              ),
              if (onShareInvite != null)
                TextButton.icon(
                  onPressed: onShareInvite,
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: const Text('دعوة الفريق'),
                ),
              if (onCancel != null)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: onCancel,
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  label: const Text('إلغاء الحجز'),
                )
              else if ((isConfirmed || isPending) && !canCancel)
                const Text(
                  'متبقٍ أقل من ساعتين',
                  style: TextStyle(fontSize: 10.5, color: Colors.grey),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoSectionCard extends StatelessWidget {
  const _InfoSectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kYouthPrimary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _kYouthPrimary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w900),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const Divider(height: 16),
          child,
        ],
      ),
    );
  }
}

class _YouthArchiveCard extends StatelessWidget {
  const _YouthArchiveCard({
    required this.item,
    required this.isAdmin,
    required this.onShare,
    required this.onDelete,
    this.onImageTap,
  });

  final YouthCenterArchiveItem item;
  final bool isAdmin;
  final VoidCallback onShare;
  final VoidCallback onDelete;
  final VoidCallback? onImageTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kYouthPrimary.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.imageUrl.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) => FullFitImage(
                imageUrl: item.imageUrl,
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
                Row(
                  children: [
                    _MiniBadge(
                      label: item.category.labelArabic,
                      color: _kYouthPrimary,
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'مشاركة',
                      icon: const Icon(Icons.share_rounded,
                          size: 18, color: _kYouthPrimary),
                      onPressed: onShare,
                    ),
                    if (isAdmin)
                      IconButton(
                        tooltip: 'حذف',
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.red),
                        onPressed: onDelete,
                      ),
                  ],
                ),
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

// ═══════════════════════════════════════════════════════════════
// نافذة تأكيد الحجز (ساعة واحدة أو ساعات متتالية / أيام متعددة)
// ═══════════════════════════════════════════════════════════════

class _PitchBatchBookingSheet extends StatefulWidget {
  const _PitchBatchBookingSheet({
    required this.slots,
    required this.settings,
    required this.userId,
    required this.initialName,
    required this.initialPhone,
    required this.bookingService,
    required this.isSportsAdmin,
    this.nowOverride,
  });

  final List<({String dateKey, int hour})> slots;
  final PitchSettings settings;
  final String userId;
  final String initialName;
  final String initialPhone;
  final PitchBookingService bookingService;
  final bool isSportsAdmin;
  final DateTime? nowOverride;

  @override
  State<_PitchBatchBookingSheet> createState() =>
      _PitchBatchBookingSheetState();
}

class _PitchBatchBookingSheetState extends State<_PitchBatchBookingSheet> {
  int _step = 0;
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.initialName);
  late final TextEditingController _phoneCtrl =
      TextEditingController(text: widget.initialPhone);
  final TextEditingController _teamCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _teamCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_nameCtrl.text.trim().isEmpty) {
      AppHelpers.showToast('يرجى كتابة اسم الكابتن أو الحاجز');
      return;
    }
    if (!PhoneValidator.isValidEgyptianPhone(_phoneCtrl.text)) {
      AppHelpers.showToast('يرجى إدخال رقم هاتف مصري صحيح');
      return;
    }

    setState(() => _submitting = true);
    try {
      final created = await widget.bookingService.bookSlotsBatch(
        slots: widget.slots,
        userId: widget.userId,
        userName: _nameCtrl.text.trim(),
        userPhone: _phoneCtrl.text.trim(),
        teamName: _teamCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        isSportsAdmin: widget.isSportsAdmin,
        nowOverride: widget.nowOverride,
      );
      if (mounted) Navigator.pop(context, created);
    } on PitchSlotAlreadyBookedException catch (e) {
      AppHelpers.showToast(e.message);
    } on PitchBookingDisabledException catch (e) {
      AppHelpers.showToast(e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.slots.fold<double>(
        0.0, (sum, s) => sum + widget.settings.priceForHour(s.hour));
    final first = widget.slots.first;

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
              'حجز ملعب كرة القدم ⚽',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            ServiceStepHeader(
              steps: const [
                'تفاصيل الموعد والفريق',
                'بيانات الكابتن والتأكيد',
              ],
              activeStep: _step,
              accentColor: _kYouthPrimary,
            ),
            const SizedBox(height: 12),
            if (_step == 0) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _kYouthPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.slots.length == 1
                          ? 'التاريخ: ${first.dateKey}'
                          : 'عدد الساعات المختارة: ${widget.slots.length} ساعة',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      widget.slots.length == 1
                          ? 'الساعة: ${PitchBooking.formatHourRange(first.hour)}'
                          : 'تبدأ من ${first.dateKey} (${PitchBooking.formatHourRange(first.hour)})',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'الإجمالي: ${total.toInt()} ج.م',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: _kYouthPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _teamCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم الفريق أو المجموعة (اختياري)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات إضافية (اختياري)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                onPressed: () => setState(() => _step = 1),
                child: const Text('التالي'),
              ),
            ] else ...[
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم الكابتن / الحاجز *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'رقم الهاتف للتواصل *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _submitting ? null : () => setState(() => _step = 0),
                      child: const Text('السابق'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: _kYouthPrimary),
                      onPressed: _submitting ? null : _confirm,
                      child: Text(
                        _submitting ? 'جاري الحجز...' : 'تأكيد حجز الملعب ⚽',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// نموذج إضافة عنصر لأرشيف مركز الشباب
// ═══════════════════════════════════════════════════════════════

class _YouthArchiveUploadSheet extends StatefulWidget {
  const _YouthArchiveUploadSheet({required this.youthService});
  final YouthCenterService youthService;

  @override
  State<_YouthArchiveUploadSheet> createState() =>
      _YouthArchiveUploadSheetState();
}

class _YouthArchiveUploadSheetState extends State<_YouthArchiveUploadSheet> {
  YouthCenterArchiveCategory _cat = YouthCenterArchiveCategory.championship;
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
    setState(() => _uploading = true);
    try {
      final url = await pickAndUploadImage(context, current: _imageUrl);
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _imageUrl = url);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      AppHelpers.showToast('يرجى كتابة عنوان البطولة أو الفعالية');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.youthService.addArchiveItem(
        YouthCenterArchiveItem(
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          imageUrl: _imageUrl,
          category: _cat,
          eventDate: _dateCtrl.text.trim(),
          createdAt: DateTime.now(),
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
              'إضافة لأرشيف مركز الشباب 🏆',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _uploading ? null : _pickImage,
              icon: const Icon(Icons.add_a_photo_rounded, size: 18),
              label: Text(_uploading
                  ? 'جاري رفع الصورة...'
                  : (_imageUrl.isNotEmpty
                      ? 'تم اختيار الصورة ✅'
                      : 'اختيار صورة البطولة / الفعالية')),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: YouthCenterArchiveCategory.values.map((c) {
                return ChoiceChip(
                  label: Text(c.labelArabic, style: const TextStyle(fontSize: 12)),
                  selected: _cat == c,
                  selectedColor: _kYouthPrimary.withValues(alpha: 0.16),
                  onSelected: (_) => setState(() => _cat = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'العنوان * (مثال: دورة أبودشيشة الرمضانية)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _dateCtrl,
              decoration: const InputDecoration(
                labelText: 'التاريخ (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'التفاصيل',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'جاري الحفظ...' : 'نشر في الأرشيف'),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// لوحة إدارة مركز الشباب والملعب ومجلس الإدارة (لأدمن الرياضة)
// ═══════════════════════════════════════════════════════════════

class _YouthCenterAdminSheet extends StatefulWidget {
  const _YouthCenterAdminSheet({required this.bookingService});
  final PitchBookingService bookingService;

  @override
  State<_YouthCenterAdminSheet> createState() => _YouthCenterAdminSheetState();
}

class _YouthCenterAdminSheetState extends State<_YouthCenterAdminSheet> {
  final TextEditingController _aboutCtrl = TextEditingController();
  final TextEditingController _hoursTextCtrl = TextEditingController();
  final TextEditingController _dayCtrl = TextEditingController();
  final TextEditingController _nightCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _maxBatchCtrl = TextEditingController();
  final TextEditingController _maxDaysCtrl = TextEditingController();
  bool _enabled = true;
  bool _loaded = false;
  bool _saving = false;
  String _coverUrl = '';
  List<BoardMember> _boardMembers = [];

  @override
  void dispose() {
    _aboutCtrl.dispose();
    _hoursTextCtrl.dispose();
    _dayCtrl.dispose();
    _nightCtrl.dispose();
    _noteCtrl.dispose();
    _maxBatchCtrl.dispose();
    _maxDaysCtrl.dispose();
    super.dispose();
  }

  Future<void> _addBoardMemberDialog() async {
    final nameCtrl = TextEditingController();
    final roleCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    var photoUrl = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('إضافة عضو مجلس إدارة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final url =
                        await pickAndUploadImage(ctx, current: photoUrl);
                    if (url != null && url.isNotEmpty) {
                      setDlgState(() => photoUrl = url);
                    }
                  },
                  icon: const Icon(Icons.person_pin_outlined, size: 18),
                  label: Text(
                      photoUrl.isNotEmpty ? 'تم رفع الصورة ✅' : 'صورة العضو'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'الاسم *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: roleCtrl,
                  decoration: const InputDecoration(
                      labelText: 'المنصب (رئيس المجلس / أمين الصندوق...)',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'رقم الهاتف', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('إضافة')),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty && mounted) {
      setState(() {
        _boardMembers.add(BoardMember(
          name: nameCtrl.text.trim(),
          roleTitle: roleCtrl.text.trim(),
          phone: phoneCtrl.text.trim(),
          photoUrl: photoUrl,
        ));
      });
    }
    nameCtrl.dispose();
    roleCtrl.dispose();
    phoneCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PitchSettings>(
      stream: widget.bookingService.watchSettings(),
      builder: (context, snap) {
        final s = snap.data ?? const PitchSettings();
        if (!_loaded && snap.hasData) {
          _aboutCtrl.text = s.aboutText;
          _hoursTextCtrl.text = s.workingHoursText;
          _dayCtrl.text = s.dayPrice.toInt().toString();
          _nightCtrl.text = s.nightPrice.toInt().toString();
          _noteCtrl.text = s.maintenanceNote;
          _maxBatchCtrl.text = s.maxBatchSlots.toString();
          _maxDaysCtrl.text = s.maxAdvanceDays.toString();
          _enabled = s.isBookingEnabled;
          _coverUrl = s.coverImageUrl;
          _boardMembers = List<BoardMember>.from(s.boardMembers);
          _loaded = true;
        }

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
                  'إدارة مركز الشباب والملعب ⚙️',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final url =
                        await pickAndUploadImage(context, current: _coverUrl);
                    if (url != null && url.isNotEmpty && mounted) {
                      setState(() => _coverUrl = url);
                    }
                  },
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: Text(_coverUrl.isNotEmpty
                      ? 'تغيير صورة مركز الشباب ✅'
                      : 'إضافة صورة مركز الشباب'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _aboutCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'نبذة عن المركز',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _hoursTextCtrl,
                  decoration: const InputDecoration(
                    labelText: 'مواعيد العمل النصية',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dayCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'سعر الساعة النهارية (ج.م)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _nightCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'سعر الساعة الليلية (ج.م)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _maxBatchCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'أقصى ساعات بالطلب',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _maxDaysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'أفق الحجز (أيام)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                  title: const Text('تفعيل حجز الملعب للجمهور'),
                ),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'رسالة تنبيه / سبب الإغلاق (اختياري)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'مجلس الإدارة (${_boardMembers.length})',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addBoardMemberDialog,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                      label: const Text('إضافة عضو'),
                    ),
                  ],
                ),
                ..._boardMembers.asMap().entries.map((e) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.value.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12.5)),
                    subtitle: Text(
                      [
                        if (e.value.roleTitle.isNotEmpty) e.value.roleTitle,
                        if (e.value.phone.isNotEmpty) e.value.phone,
                      ].join(' • '),
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.red, size: 18),
                      onPressed: () =>
                          setState(() => _boardMembers.removeAt(e.key)),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                FilledButton(
                  style:
                      FilledButton.styleFrom(backgroundColor: _kYouthPrimary),
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          try {
                            await widget.bookingService.updateSettings(
                              s.copyWith(
                                coverImageUrl: _coverUrl,
                                aboutText: _aboutCtrl.text.trim(),
                                workingHoursText: _hoursTextCtrl.text.trim(),
                                dayPrice: double.tryParse(_dayCtrl.text) ??
                                    s.dayPrice,
                                nightPrice: double.tryParse(_nightCtrl.text) ??
                                    s.nightPrice,
                                maxBatchSlots:
                                    int.tryParse(_maxBatchCtrl.text) ??
                                        s.maxBatchSlots,
                                maxAdvanceDays:
                                    int.tryParse(_maxDaysCtrl.text) ??
                                        s.maxAdvanceDays,
                                isBookingEnabled: _enabled,
                                maintenanceNote: _noteCtrl.text.trim(),
                                boardMembers: _boardMembers,
                              ),
                            );
                            if (context.mounted) Navigator.pop(context);
                          } finally {
                            if (mounted) setState(() => _saving = false);
                          }
                        },
                  child: Text(_saving ? 'جاري الحفظ...' : 'حفظ الإعدادات'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

void _showFullScreenImage(BuildContext context, String imageUrl,
    {String? title}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          InteractiveViewer(
            maxScale: 4.0,
            child: Center(
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                errorWidget: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 48,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  if (title != null && title.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
