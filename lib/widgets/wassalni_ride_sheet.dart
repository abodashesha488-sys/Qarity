import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/utils/contact_links.dart';
import '../core/utils/launch_link.dart';
import '../core/utils/phone_validator.dart';
import '../models/wassalni_model.dart';
import '../services/quick_service_status_service.dart';
import '../services/user_service.dart';
import '../services/wassalni_service.dart';
import 'agent_application_sheet.dart';
import 'order_progress_stepper.dart';
import 'quick_service_features_grid.dart';
import 'service_maintenance_gate.dart';
import 'service_step_header.dart';

const Color _kWassalniAccent = Color(0xFF7C3AED);
const Color _kWassalniDark = Color(0xFF5B21B6);

/// 🚖 نافذة خدمة «وصّلني» الحديثة للمستخدم
///
/// مخصصة لطلب سيارة ملاكي خاصة أو توك توك للمشاوير والتوصيل:
/// 1. الشاشة الرئيسية: نبذة عصرية قابلة للطي + أزرار "اطلب رحلة الآن" و"متابعة رحلاتي".
/// 2. شاشة حجز الرحلة: اختيار المركبة (توك توك / سيارة خاصة)، نقاط الانطلاق والوصول السريعة،
///    الموعد، الذهاب والعودة، مع جدول وضوح التكلفة قبل الحجز.
/// 3. شاشة متابعة الرحلات: كروت ملخصة + شاشة تفاصيل بتتبع حي وتواصل مباشر مع السائق.
class WassalniRideSheet extends StatefulWidget {
  const WassalniRideSheet({
    super.key,
    this.initialView = 0,
    this.service,
    this.userService,
    this.statusService,
    this.currentUserId,
    this.initialExpandIntro = false,
  });

  final int initialView; // 0: الرئيسية, 1: طلب رحلة, 2: متابعة رحلاتي
  final WassalniService? service;
  final UserService? userService;
  final QuickServiceStatusService? statusService;
  final String? currentUserId;
  final bool initialExpandIntro;

  @override
  State<WassalniRideSheet> createState() => _WassalniRideSheetState();
}

class _WassalniRideSheetState extends State<WassalniRideSheet> {
  late final WassalniService _service = widget.service ?? WassalniService();
  late final UserService _userService = widget.userService ?? UserService();
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  late int _currentView = widget.initialView;
  late bool _isIntroExpanded = widget.initialExpandIntro;
  bool _isSubmitting = false;
  String? _submitError;
  int _formStep = 0;

  WassalniVehicleType _vehicleType = WassalniVehicleType.tuktuk;
  bool _isRoundTrip = false;
  bool _isImmediate = true;
  int _passengersCount = 1;
  String _tripPurpose = WassalniService.tripPurposeOptions.first;
  DateTime? _scheduledDate;
  TimeOfDay? _scheduledTime;

  final TextEditingController _pickupCtrl = TextEditingController();
  final TextEditingController _dropoffCtrl = TextEditingController();
  final TextEditingController _scheduleCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final user = await _userService.getCurrentUser();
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
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    _scheduleCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _resolveUserId() {
    if (widget.currentUserId != null) return widget.currentUserId!;
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  void _showMsg(String msg, {bool isError = false}) {
    if (!mounted) return;
    if (isError) {
      setState(() => _submitError = msg);
    }
    (_messengerKey.currentState ?? ScaffoldMessenger.of(context)).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : _kWassalniAccent,
      ),
    );
  }

  Future<void> _submitRide() async {
    final uid = _resolveUserId();
    if (uid.isEmpty) {
      _showMsg('يرجى تسجيل الدخول أولاً لطلب رحلة «وصّلني»', isError: true);
      return;
    }

    final pickup = _pickupCtrl.text.trim();
    final dropoff = _dropoffCtrl.text.trim();
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();

    if (pickup.isEmpty || dropoff.isEmpty) {
      _showMsg('يرجى تحديد مكان الانطلاق والوجهة المطلوبة', isError: true);
      return;
    }
    if (name.isEmpty) {
      _showMsg('يرجى إدخال الاسم', isError: true);
      return;
    }
    final phoneError = PhoneValidator.validate(phone);
    if (phoneError != null) {
      _showMsg(phoneError, isError: true);
      return;
    }

    if (!_isImmediate && _scheduleCtrl.text.trim().isEmpty) {
      _showMsg('يرجى تحديد تاريخ وساعة الرحلة المطلوبة', isError: true);
      return;
    }

    final scheduleText =
        _isImmediate ? 'الآن فوراً' : _scheduleCtrl.text.trim();
    DateTime? scheduledAt;
    if (!_isImmediate && _scheduledDate != null && _scheduledTime != null) {
      scheduledAt = DateTime(
        _scheduledDate!.year,
        _scheduledDate!.month,
        _scheduledDate!.day,
        _scheduledTime!.hour,
        _scheduledTime!.minute,
      );
    }

    setState(() => _isSubmitting = true);
    try {
      await _service.createRide(
        userId: uid,
        userName: name,
        userPhone: PhoneValidator.normalize(phone) ?? phone,
        vehicleType: _vehicleType,
        pickupLocation: pickup,
        dropoffLocation: dropoff,
        isRoundTrip: _isRoundTrip,
        tripPurpose: _tripPurpose,
        scheduledTimeText: scheduleText,
        scheduledAt: scheduledAt,
        passengersCount: _passengersCount,
        notes: _notesCtrl.text.trim(),
      );

      if (mounted) {
        HapticFeedback.mediumImpact();
        _pickupCtrl.clear();
        _dropoffCtrl.clear();
        _scheduleCtrl.clear();
        _notesCtrl.clear();
        setState(() {
          _isSubmitting = false;
          _submitError = null;
          _formStep = 0;
          _scheduledDate = null;
          _scheduledTime = null;
          _isImmediate = true;
          _currentView = 2;
        });
        _showMsg(
            'تم إرسال طلب رحلتك بنجاح! كود الأمان السري ظاهر في تفاصيل الرحلة 🚖');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        _showMsg('تعذر إرسال الطلب: $e', isError: true);
      }
    }
  }

  void _rebookRide(WassalniRide ride) {
    setState(() {
      _vehicleType = ride.vehicleType;
      _pickupCtrl.text = ride.pickupLocation;
      _dropoffCtrl.text = ride.dropoffLocation;
      _isRoundTrip = ride.isRoundTrip;
      _tripPurpose =
          WassalniService.tripPurposeOptions.contains(ride.tripPurpose)
              ? ride.tripPurpose
              : WassalniService.tripPurposeOptions.first;
      _passengersCount = ride.passengersCount;
      _notesCtrl.text = ride.notes;
      if (ride.userName.isNotEmpty) _nameCtrl.text = ride.userName;
      if (ride.userPhone.isNotEmpty) _phoneCtrl.text = ride.userPhone;
      _currentView = 1;
    });
    _showMsg('تم تعبئة بيانات الرحلة السابقة — راجعها واضغط تأكيد 🔄');
  }

  String _formatScheduleText(DateTime date, TimeOfDay time) {
    const weekdays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    final dayName = weekdays[(date.weekday - 1).clamp(0, 6)];
    final dateStr =
        '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
    final hour12 = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minuteStr = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'صباحاً' : 'مساءً';
    return '$dayName $dateStr · ${hour12.toString().padLeft(2, '0')}:$minuteStr $period';
  }

  Future<void> _pickScheduleDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
      helpText: 'اختر تاريخ الرحلة',
      confirmText: 'تأكيد',
      cancelText: 'إلغاء',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _scheduledDate = picked;
      _scheduledTime ??= TimeOfDay(hour: (now.hour + 1) % 24, minute: 0);
      _scheduleCtrl.text = _formatScheduleText(_scheduledDate!, _scheduledTime!);
    });
  }

  Future<void> _pickScheduleTime() async {
    final now = DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime:
          _scheduledTime ?? TimeOfDay(hour: (now.hour + 1) % 24, minute: 0),
      helpText: 'اختر ساعة التحرك',
      confirmText: 'تأكيد',
      cancelText: 'إلغاء',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _scheduledDate ??= now;
      _scheduledTime = picked;
      _scheduleCtrl.text = _formatScheduleText(_scheduledDate!, _scheduledTime!);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = _resolveUserId();
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: isDark ? const Color(0xFF141821) : const Color(0xFFF8FAFC),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.89,
        child: ScaffoldMessenger(
          key: _messengerKey,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Column(
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 10, bottom: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                Expanded(
                  child: ServiceMaintenanceGate(
                    serviceKey: QuickServiceKeys.wassalni,
                    serviceTitle: 'خدمة «وصّلني» 🚖',
                    statusService: widget.statusService,
                    accentColor: _kWassalniAccent,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _buildCurrentView(theme, uid),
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

  Widget _buildCurrentView(ThemeData theme, String uid) {
    switch (_currentView) {
      case 1:
        return _buildNewRideView(theme);
      case 2:
        return _buildMyRidesView(theme, uid);
      default:
        return _buildLandingView(theme, uid);
    }
  }

  // ───────────────────────── 1. الشاشة الرئيسية ─────────────────────────
  Widget _buildLandingView(ThemeData theme, String uid) {
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kWassalniAccent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.local_taxi_rounded,
                    color: _kWassalniAccent, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'خدمة «وصّلني» 🚖',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16.5,
                      ),
                    ),
                    Text(
                      'سيارة ملاكي خاصة أو توك توك تحت طلبك في أي وقت',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // كارت تعريفي قابل للطي
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      colors: isDark
                          ? const [Color(0xFF2E1065), Color(0xFF170B3B)]
                          : const [Color(0xFFF5F3FF), Color(0xFFEDE9FE)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    border: Border.all(
                      color: _kWassalniAccent.withValues(
                          alpha: isDark ? 0.45 : 0.55),
                      width: 1.4,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () =>
                        setState(() => _isIntroExpanded = !_isIntroExpanded),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [_kWassalniAccent, _kWassalniDark],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.local_taxi_rounded,
                                    color: Colors.white, size: 22),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'مشاوير القرية والمدن المجاورة بأمان',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      'توك توك سريع 🛺 · سيارة ملاكي مريحة 🚗',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: _kWassalniAccent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color:
                                      _kWassalniAccent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _isIntroExpanded ? 'طي' : 'تفاصيل',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        color: _kWassalniAccent,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      _isIntroExpanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: _kWassalniAccent,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          AnimatedCrossFade(
                            firstChild: const SizedBox(
                                width: double.infinity, height: 0),
                            secondChild: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 10),
                                Divider(
                                  color:
                                      _kWassalniAccent.withValues(alpha: 0.25),
                                  height: 1,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'احجز سيارة ملاكي خاصة أو توك توك في ثوانٍ مع متابعة فورية لحالة الرحلة وبيانات السائق:',
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.65,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.grey.shade200
                                        : _kWassalniDark,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const QuickServiceFeaturesGrid(
                                  items: [
                                    QuickServiceFeatureItem(
                                      icon: Icons.electric_rickshaw_rounded,
                                      title: 'توك توك فوري',
                                      subtitle: 'سريع للمشاوير داخل القرية',
                                      color: Color(0xFFD97706),
                                    ),
                                    QuickServiceFeatureItem(
                                      icon: Icons.directions_car_rounded,
                                      title: 'سيارة خاصة',
                                      subtitle: 'مريحة للمشاوير الطويلة والسفر',
                                      color: Color(0xFF2563EB),
                                    ),
                                    QuickServiceFeatureItem(
                                      icon: Icons.verified_user_rounded,
                                      title: 'سائقون موثوقون',
                                      subtitle: 'من أبناء القرية وبأمان تام',
                                      color: Color(0xFF16A34A),
                                    ),
                                    QuickServiceFeatureItem(
                                      icon: Icons.schedule_rounded,
                                      title: 'حجز مرن ودقيق',
                                      subtitle: 'الآن فوراً أو بموعد محدد',
                                      color: _kWassalniAccent,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            crossFadeState: _isIntroExpanded
                                ? CrossFadeState.showSecond
                                : CrossFadeState.showFirst,
                            duration: const Duration(milliseconds: 240),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // اختيار سريع بنوع المركبة ينقل مباشرة لنموذج الحجز
                Row(
                  children: [
                    Expanded(
                      child: _VehicleQuickCard(
                        icon: Icons.electric_rickshaw_rounded,
                        title: 'اطلب توك توك 🛺',
                        subtitle: 'سريع وموفر للمشوار القريب',
                        color: const Color(0xFFD97706),
                        onTap: () => setState(() {
                          _vehicleType = WassalniVehicleType.tuktuk;
                          _currentView = 1;
                        }),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _VehicleQuickCard(
                        icon: Icons.directions_car_rounded,
                        title: 'سيارة خاصة 🚗',
                        subtitle: 'مريحة ومكيفة للمدن والعائلات',
                        color: _kWassalniAccent,
                        onTap: () => setState(() {
                          _vehicleType = WassalniVehicleType.privateCar;
                          _currentView = 1;
                        }),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // الزر الرئيسي: اطلب رحلة الآن
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () => setState(() => _currentView = 1),
                    style: FilledButton.styleFrom(
                      backgroundColor: _kWassalniAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.add_location_alt_rounded, size: 22),
                    label: const Text(
                      'اطلب رحلة جديدة الآن',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // زر متابعة رحلاتي
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _currentView = 2),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kWassalniAccent,
                      side:
                          const BorderSide(color: _kWassalniAccent, width: 1.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.route_rounded, size: 20),
                    label: const Text(
                      'متابعة رحلاتي وسجل التوصيل 📍',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // زر التقدم للعمل كسائق أو مندوب
                SizedBox(
                  height: 46,
                  child: TextButton.icon(
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => AgentApplicationSheet(
                          currentUserId: _resolveUserId(),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: _kWassalniDark,
                      backgroundColor:
                          _kWassalniAccent.withValues(alpha: 0.08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.badge_rounded, size: 19),
                    label: const Text(
                      'تقدم للعمل كسائق «وصّلني» أو مندوب 💼',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── 2. استمارة حجز رحلة ─────────────────────────
  Widget _buildNewRideView(ThemeData theme) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'رجوع',
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => setState(() => _currentView = 0),
              ),
              const Expanded(
                child: Text(
                  'حجز رحلة «وصّلني» 🚖',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ServiceStepHeader(
                  title: 'خطوات حجز رحلة «وصّلني» (${_formStep + 1} من 3)',
                  accentColor: _kWassalniAccent,
                  activeStep: _formStep,
                  steps: const [
                    'المركبة والمسار',
                    'الموعد والركاب',
                    'البيانات والتأكيد',
                  ],
                ),
                const SizedBox(height: 10),
                if (_formStep == 0) ...[
                // بطاقة وضوح التكلفة والضمان
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _kWassalniAccent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: _kWassalniAccent.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.verified_user_rounded,
                              color: _kWassalniAccent, size: 19),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'أمان ووضوح قبل الانطلاق 🛡️',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: _kWassalniDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '• سائقون موثوقون ومعروفون بالقرية · تسعيرة عادلة تُعرض لك مع بيانات السائق قبل التحرك · الدفع نقداً عند الوصول.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // اختيار نوع المركبة
                const Text(
                  'اختر وسيلة التوصيل:',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: WassalniVehicleType.values.map((vt) {
                    final selected = _vehicleType == vt;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                            end: vt == WassalniVehicleType.tuktuk ? 6 : 0,
                            start:
                                vt == WassalniVehicleType.privateCar ? 6 : 0),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setState(() => _vehicleType = vt),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: selected
                                  ? _kWassalniAccent.withValues(alpha: 0.12)
                                  : theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? _kWassalniAccent
                                    : theme.colorScheme.outlineVariant
                                        .withValues(alpha: 0.4),
                                width: selected ? 1.8 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  vt == WassalniVehicleType.privateCar
                                      ? Icons.directions_car_rounded
                                      : Icons.electric_rickshaw_rounded,
                                  color: selected
                                      ? _kWassalniAccent
                                      : theme.colorScheme.onSurfaceVariant,
                                  size: 26,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  vt.labelArabic,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: selected
                                        ? _kWassalniAccent
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  vt.capacityHint,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),

                // نقطة الانطلاق (بدون أماكن استرشادية)
                TextField(
                  controller: _pickupCtrl,
                  decoration: InputDecoration(
                    labelText: 'من أين تتحرك؟ (نقطة الانطلاق) *',
                    hintText: 'اكتب نقطة الانطلاق بالتفصيل',
                    prefixIcon: const Icon(Icons.my_location_rounded,
                        color: Color(0xFF16A34A)),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),

                const SizedBox(height: 12),

                // الوجهة (بدون أماكن استرشادية)
                TextField(
                  controller: _dropoffCtrl,
                  decoration: InputDecoration(
                    labelText: 'إلى أين تتجه؟ (الوجهة المطلوبة) *',
                    hintText: 'اكتب الوجهة المطلوبة بالتفصيل',
                    prefixIcon: const Icon(Icons.location_on_rounded,
                        color: _kWassalniAccent),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),

                const SizedBox(height: 14),

                // نوع الرحلة: ذهاب فقط / ذهاب وعودة
                const Text(
                  'نوع الرحلة *',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _isRoundTrip = false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 10, horizontal: 10),
                          decoration: BoxDecoration(
                            color: !_isRoundTrip
                                ? _kWassalniAccent.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: !_isRoundTrip
                                  ? _kWassalniAccent
                                  : Colors.grey.withValues(alpha: 0.35),
                              width: !_isRoundTrip ? 1.6 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.arrow_back_rounded,
                                  size: 16,
                                  color: !_isRoundTrip
                                      ? _kWassalniAccent
                                      : Colors.grey),
                              const SizedBox(width: 6),
                              Text(
                                'ذهاب فقط',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: !_isRoundTrip
                                      ? _kWassalniAccent
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _isRoundTrip = true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 10, horizontal: 10),
                          decoration: BoxDecoration(
                            color: _isRoundTrip
                                ? _kWassalniAccent.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _isRoundTrip
                                  ? _kWassalniAccent
                                  : Colors.grey.withValues(alpha: 0.35),
                              width: _isRoundTrip ? 1.6 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.sync_rounded,
                                  size: 16,
                                  color: _isRoundTrip
                                      ? _kWassalniAccent
                                      : Colors.grey),
                              const SizedBox(width: 6),
                              Text(
                                'ذهاب وعودة',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: _isRoundTrip
                                      ? _kWassalniAccent
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                ] else if (_formStep == 1) ...[

                // مناسبة / غرض الرحلة
                DropdownButtonFormField<String>(
                  initialValue: _tripPurpose,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'مناسبة / غرض الرحلة *',
                    prefixIcon: const Icon(Icons.event_note_rounded,
                        color: _kWassalniAccent),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: WassalniService.tripPurposeOptions
                      .map((opt) => DropdownMenuItem<String>(
                            value: opt,
                            child: Text(opt,
                                style: const TextStyle(fontSize: 13)),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _tripPurpose = val);
                  },
                ),

                const SizedBox(height: 14),

                // خيارات التوقيت (الآن أو موعد مسبق بدقة الساعة والتاريخ)
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('الآن فوراً ⚡'),
                        selected: _isImmediate,
                        onSelected: (v) => setState(() => _isImmediate = true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('موعد مسبق 🕒'),
                        selected: !_isImmediate,
                        onSelected: (v) {
                          final now = DateTime.now();
                          setState(() {
                            _isImmediate = false;
                            _scheduledDate ??= now;
                            _scheduledTime ??=
                                TimeOfDay(hour: (now.hour + 1) % 24, minute: 0);
                            _scheduleCtrl.text = _formatScheduleText(
                                _scheduledDate!, _scheduledTime!);
                          });
                        },
                      ),
                    ),
                  ],
                ),
                if (!_isImmediate) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _kWassalniAccent.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: _kWassalniAccent.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickScheduleDate,
                                icon: const Icon(Icons.calendar_month_rounded,
                                    size: 18, color: _kWassalniAccent),
                                label: Text(
                                  _scheduledDate == null
                                      ? 'اختر التاريخ'
                                      : '${_scheduledDate!.year}/${_scheduledDate!.month.toString().padLeft(2, '0')}/${_scheduledDate!.day.toString().padLeft(2, '0')}',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickScheduleTime,
                                icon: const Icon(Icons.access_time_rounded,
                                    size: 18, color: _kWassalniAccent),
                                label: Text(
                                  _scheduledTime == null
                                      ? 'اختر الساعة'
                                      : '${(_scheduledTime!.hourOfPeriod == 0 ? 12 : _scheduledTime!.hourOfPeriod).toString().padLeft(2, '0')}:${_scheduledTime!.minute.toString().padLeft(2, '0')} ${_scheduledTime!.period == DayPeriod.am ? 'ص' : 'م'}',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_scheduleCtrl.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'الموعد المحدد: ${_scheduleCtrl.text}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _kWassalniAccent,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 10),

                // عدد الركاب
                Row(
                  children: [
                    const Icon(Icons.groups_rounded,
                        size: 18, color: _kWassalniAccent),
                    const SizedBox(width: 6),
                    const Text('عدد الركاب:',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _passengersCount > 1
                          ? () => setState(() => _passengersCount--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded,
                          size: 20),
                    ),
                    Text('$_passengersCount',
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _passengersCount < 6
                          ? () => setState(() => _passengersCount++)
                          : null,
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          size: 20),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'ملاحظات إضافية (اختياري)',
                    hintText: 'مثال: يوجد شنط سفر / بجوار محل كذا...',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),

                ] else ...[

                // بيانات التواصل
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: 'الاسم *',
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'رقم الهاتف *',
                          prefixIcon: const Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ملخص الرحلة قبل التأكيد
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _kWassalniAccent.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: _kWassalniAccent.withValues(alpha: 0.28)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.fact_check_rounded,
                              color: _kWassalniAccent, size: 19),
                          SizedBox(width: 8),
                          Text(
                            'ملخص رحلتك',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: _kWassalniDark,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 14),
                      Text(
                        'المركبة: ${_vehicleType.labelArabic} (${_isRoundTrip ? 'ذهاب وعودة' : 'ذهاب فقط'})',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text('من: ${_pickupCtrl.text.trim()}',
                          style: const TextStyle(fontSize: 12.5)),
                      const SizedBox(height: 3),
                      Text('إلى: ${_dropoffCtrl.text.trim()}',
                          style: const TextStyle(fontSize: 12.5)),
                      const SizedBox(height: 3),
                      Text('الغرض: $_tripPurpose · الركاب: $_passengersCount',
                          style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 3),
                      Text(
                        'التوقيت: ${_isImmediate ? 'الآن فوراً ⚡' : _scheduleCtrl.text.trim()}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (_notesCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text('ملاحظات: ${_notesCtrl.text.trim()}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey)),
                      ],
                    ],
                  ),
                ),

                ],

                const SizedBox(height: 18),

                ServiceStepNavBar(
                  currentStep: _formStep,
                  totalSteps: 3,
                  accentColor: _kWassalniAccent,
                  submitLabel: 'تأكيد طلب «وصّلني» 🚖',
                  submitIcon: Icons.check_circle_rounded,
                  isSubmitting: _isSubmitting,
                  errorMessage: _submitError,
                  onBack: () => setState(() {
                    _submitError = null;
                    _formStep = (_formStep - 1).clamp(0, 2);
                  }),
                  onNext: () {
                    if (_formStep == 0) {
                      if (_pickupCtrl.text.trim().isEmpty ||
                          _dropoffCtrl.text.trim().isEmpty) {
                        setState(() => _submitError =
                            'يرجى كتابة نقطة الانطلاق والوجهة المطلوبة قبل الانتقال');
                        return;
                      }
                    } else if (_formStep == 1) {
                      if (!_isImmediate && _scheduleCtrl.text.trim().isEmpty) {
                        setState(() => _submitError =
                            'يرجى تحديد تاريخ وساعة الرحلة المسبقة');
                        return;
                      }
                    }
                    setState(() {
                      _submitError = null;
                      _formStep = (_formStep + 1).clamp(0, 2);
                    });
                  },
                  onSubmit: _submitRide,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── 3. متابعة رحلاتي ─────────────────────────
  Widget _buildMyRidesView(ThemeData theme, String uid) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'رجوع',
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => setState(() => _currentView = 0),
              ),
              const Expanded(
                child: Text(
                  'رحلاتي في «وصّلني» 📍',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _currentView = 1),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('رحلة جديدة'),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: uid.isEmpty
              ? const Center(
                  child: Text('يرجى تسجيل الدخول لمتابعة رحلاتك'),
                )
              : StreamBuilder<List<WassalniRide>>(
                  stream: _service.watchMyRides(uid),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final rides = snapshot.data ?? [];
                    if (rides.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.local_taxi_outlined,
                                  size: 56,
                                  color:
                                      _kWassalniAccent.withValues(alpha: 0.45)),
                              const SizedBox(height: 12),
                              const Text(
                                'لا توجد رحلات مسجلة بعد',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: () =>
                                    setState(() => _currentView = 1),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _kWassalniAccent,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('اطلب أول رحلة الآن'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: rides.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _buildRideCard(theme, rides[index]),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRideCard(ThemeData theme, WassalniRide ride) {
    final isCancelled = ride.status == WassalniStatus.cancelled;
    final isCompleted = ride.status == WassalniStatus.completed;
    final statusColor = isCancelled
        ? Colors.red
        : isCompleted
            ? const Color(0xFF16A34A)
            : _kWassalniAccent;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withValues(alpha: 0.28)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showRideDetail(ride),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ride.status.labelArabic,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    ride.rideNumber,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${ride.vehicleType.labelArabic} · ${ride.tripTypeLabel} · ${ride.pickupLocation} ← ${ride.dropoffLocation}',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              if (ride.tripPurpose.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'الغرض: ${ride.tripPurpose}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _kWassalniAccent,
                  ),
                ),
              ],
              if (!ride.status.isTerminal && ride.claimCode.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _kWassalniAccent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: _kWassalniAccent.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.vpn_key_rounded,
                          size: 16, color: _kWassalniAccent),
                      const SizedBox(width: 6),
                      Text(
                        'كود تأكيد الوصول السري: ${ride.claimCode}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: _kWassalniAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    'الموعد: ${ride.scheduledTimeText}',
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (ride.effectiveFare > 0)
                    Text(
                      '${ride.effectiveFare.toStringAsFixed(0)} ج.م',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF16A34A),
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
              if (!isCancelled) ...[
                const SizedBox(height: 10),
                OrderProgressStepper(
                  activeColor: statusColor,
                  nodeRadius: 10,
                  dividerWidth: 14,
                  fontSize: 8.5,
                  steps: [
                    const OrderProgressStep(label: 'الطلب', isDone: true),
                    OrderProgressStep(
                      label: 'السائق',
                      isDone:
                          ride.status.index >= WassalniStatus.accepted.index,
                    ),
                    OrderProgressStep(
                      label: 'التحرك',
                      isDone: ride.status.index >= WassalniStatus.onTrip.index,
                    ),
                    OrderProgressStep(
                      label: 'الوصول',
                      isDone: ride.status == WassalniStatus.completed,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showRideDetail(WassalniRide ride) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'تفاصيل الرحلة ${ride.rideNumber}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 16),
                ),
                const SizedBox(height: 10),
                Text('المركبة: ${ride.vehicleType.labelArabic}'),
                Text('نوع الرحلة: ${ride.tripTypeLabel}'),
                if (ride.tripPurpose.isNotEmpty)
                  Text('مناسبة / غرض الرحلة: ${ride.tripPurpose}'),
                Text('الانطلاق: ${ride.pickupLocation}'),
                Text('الوجهة: ${ride.dropoffLocation}'),
                Text('الموعد: ${ride.scheduledTimeText}'),
                if (ride.effectiveFare > 0)
                  Text(
                    'الأجرة المتفق عليها: ${ride.effectiveFare.toStringAsFixed(0)} ج.م',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: Color(0xFF16A34A)),
                  ),
                if (!ride.status.isTerminal && ride.claimCode.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _kWassalniAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: _kWassalniAccent.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'كود تأكيد الوصول السري (يُسلَّم للسائق عند الوصول فقط)',
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ride.claimCode,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 6,
                            color: _kWassalniAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (ride.driverName.isNotEmpty) ...[
                  const Divider(height: 20),
                  Text(
                    'السائق المخصص: ${ride.driverName}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (ride.vehicleInfo.isNotEmpty)
                    Text('المركبة: ${ride.vehicleInfo}'),
                  if (ride.driverPhone.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => launchContactUrl(
                              Uri(scheme: 'tel', path: ride.driverPhone)
                                  .toString(),
                              unavailable: 'لا يمكن الاتصال على هذا الجهاز.',
                              failed: 'تعذّر بدء المكالمة.',
                            ),
                            icon: const Icon(Icons.call_rounded, size: 18),
                            label: const Text('اتصال بالسائق'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF128C7E),
                            ),
                            onPressed: () {
                              final wa = egyptianWhatsAppUrl(ride.driverPhone);
                              if (wa != null) {
                                launchContactUrl(
                                  wa,
                                  unavailable:
                                      'واتساب غير متاح على هذا الجهاز.',
                                  failed: 'تعذّر فتح واتساب.',
                                );
                              }
                            },
                            icon: const Icon(Icons.chat_rounded, size: 18),
                            label: const Text('واتساب'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    final wa = egyptianWhatsAppUrl('01032231330');
                    if (wa != null) {
                      launchContactUrl(
                        wa,
                        unavailable: 'واتساب غير متاح على هذا الجهاز.',
                        failed: 'تعذّر فتح واتساب.',
                      );
                    }
                  },
                  icon: const Icon(Icons.support_agent_rounded,
                      color: Color(0xFF128C7E)),
                  label: const Text('شكوى أو تعديل · واتساب الإدارة 01032231330'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _rebookRide(ride);
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('إعادة نفس الرحلة 🔄'),
                      ),
                    ),
                    if (ride.status == WassalniStatus.searching) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                              foregroundColor: Colors.red),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _service.cancelRide(ride.id);
                          },
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('إلغاء الطلب'),
                        ),
                      ),
                    ] else if (ride.status == WassalniStatus.accepted ||
                        ride.status == WassalniStatus.arrived ||
                        ride.status == WassalniStatus.onTrip) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                              foregroundColor: Colors.orange.shade800),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _promptLateCancel(ride);
                          },
                          icon: const Icon(Icons.warning_amber_rounded),
                          label: const Text('طلب إلغاء'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _promptLateCancel(WassalniRide ride) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('طلب إلغاء رحلة جارية ⚠️'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'تم تخصيص سائق بالفعل لرحلتك. سيتم إشعار الإدارة والسائق لمتابعة الإلغاء:',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'سبب الإلغاء *',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال طلب الإلغاء'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.requestLateCancel(
        ride.id,
        reason: reasonCtrl.text.trim().isEmpty
            ? 'طلب العميل إلغاء الرحلة'
            : reasonCtrl.text.trim(),
      );
      _showMsg('تم إرسال طلب الإلغاء للإدارة والسائق');
    }
  }
}

class _VehicleQuickCard extends StatelessWidget {
  const _VehicleQuickCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 12.5,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
