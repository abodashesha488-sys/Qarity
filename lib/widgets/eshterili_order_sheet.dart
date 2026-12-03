import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/utils/app_image_cache.dart';
import '../core/utils/contact_links.dart';
import '../core/utils/launch_link.dart';
import '../core/utils/phone_validator.dart';
import '../features/village/village_content_admin.dart';
import '../models/agent_application_model.dart';
import '../models/eshterili_model.dart';
import '../services/eshterili_service.dart';
import '../services/quick_service_status_service.dart';
import '../services/user_service.dart';
import 'agent_application_sheet.dart';
import 'commercial_receipt_dialog.dart';
import 'order_progress_stepper.dart';
import 'quick_service_features_grid.dart';
import 'service_maintenance_gate.dart';
import 'service_step_header.dart';

/// 🛵 نافذة خدمة «إشتريلي» للمستخدم
///
/// مصممة ببساطة وسلاسة لتناسب كافة ثقافات ومستويات المستخدمين:
/// 1. الشاشة الرئيسية: نبذة تعريفية منسقة وشرح للخدمة + زر "طلب شراء جديد" + زر "متابعة طلباتي".
/// 2. شاشة إدخال الطلب: نموذج مبسط يقتصر على البنود والكمية، الاسم ورقم الهاتف والعنوان فقط.
/// 3. شاشة متابعة الطلبات: كروت عمليات موجزة تعرض (حالة العملية - تاريخ العملية - رقم العملية - مبلغ العملية)
///    وعند النقر على الكارت تُفتح التفاصيل الكاملة والفاتورة وكود الاستلام.
class EshteriliOrderSheet extends StatefulWidget {
  const EshteriliOrderSheet({
    super.key,
    this.initialView = 0,
    this.service,
    this.userService,
    this.statusService,
    this.currentUserId,
    this.initialExpandIntro = false,
  });

  /// 0: شاشة التفاصيل والنبذة التعريفية (الافتراضية)
  /// 1: استمارة طلب شراء جديد المبسطة
  /// 2: متابعة طلباتي (قائمة كروت العمليات)
  final int initialView;

  /// خدمة إشتريلي (تسمح بالحقن للاختبارات)
  final EshteriliService? service;

  /// خدمة المستخدم (تسمح بالحقن للاختبارات)
  final UserService? userService;

  /// خدمة حالة التشغيل (تسمح بالحقن للاختبارات)
  final QuickServiceStatusService? statusService;

  /// معرّف المستخدم الحالي (تسمح بالحقن للاختبارات)
  final String? currentUserId;

  /// حالة فتح كارت النبذة التعريفية افتراضياً (افتراضياً مطوي لتوفير المساحة)
  final bool initialExpandIntro;

  @override
  State<EshteriliOrderSheet> createState() => _EshteriliOrderSheetState();
}

class _EshteriliOrderSheetState extends State<EshteriliOrderSheet> {
  late final EshteriliService _service;
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  ScaffoldMessengerState get _messenger =>
      _messengerKey.currentState ?? ScaffoldMessenger.of(context);

  late int
      _currentView; // 0: نبذة وأزرار رئيسية, 1: طلب جديد مبسط, 2: متابعة طلباتي
  late bool _isIntroExpanded;
  final TextEditingController _itemsCtrl = TextEditingController();
  final TextEditingController _itemNameCtrl = TextEditingController();
  final TextEditingController _itemQtyCtrl = TextEditingController(text: '1');
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();

  String? _selectedCategory;
  final List<EshteriliOrderItem> _orderItems = [];
  String _selectedDestination = 'داخل قرية أبودشيشة';
  static const Map<String, double> _destinationFees = {
    'داخل قرية أبودشيشة': 10.0,
    'القرى المجاورة': 20.0,
    'بلقاس أو المدينة': 30.0,
  };

  String? _uploadedImageUrl;
  bool _isSubmitting = false;
  String? _submitError;
  int _formStep = 0;

  String get _currentUid {
    if (widget.currentUserId != null && widget.currentUserId!.isNotEmpty) {
      return widget.currentUserId!;
    }
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? EshteriliService();
    _currentView = widget.initialView;
    _isIntroExpanded = widget.initialExpandIntro;
    _initUserData();
  }

  Future<void> _initUserData() async {
    try {
      final userSvc = widget.userService ?? UserService();
      final user = await userSvc.getCurrentUser();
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
    _itemsCtrl.dispose();
    _itemNameCtrl.dispose();
    _itemQtyCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final h =
        (dt.hour % 12 == 0 ? 12 : dt.hour % 12).toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'م' : 'ص';
    return '$d/$m/$y • $h:$min $period';
  }

  void _reorderPrevious(EshteriliOrder order) {
    setState(() {
      _itemsCtrl.text = order.itemsDescription;
      if (order.deliveryAddress.isNotEmpty) {
        _addressCtrl.text = order.deliveryAddress;
      }
      _currentView = 1;
    });

    _messenger.showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF2563EB),
        content: Text(
          'تم نسخ طلبك السابق إلى استمارة الشراء بنجاح 📝',
          style: TextStyle(fontFamily: 'Cairo'),
        ),
      ),
    );
  }

  void _addStructuredItem() {
    final category = _selectedCategory;
    if (category == null || category.isEmpty) {
      _messenger.showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار فئة الطلب أولاً',
              style: TextStyle(fontFamily: 'Cairo')),
        ),
      );
      return;
    }
    final name = _itemNameCtrl.text.trim();
    if (name.isEmpty) {
      _messenger.showSnackBar(
        const SnackBar(
          content: Text('يرجى كتابة المطلوب قبل الإضافة',
              style: TextStyle(fontFamily: 'Cairo')),
        ),
      );
      return;
    }
    final qty =
        _itemQtyCtrl.text.trim().isEmpty ? '1' : _itemQtyCtrl.text.trim();
    setState(() {
      _orderItems.add(
        EshteriliOrderItem(category: category, name: name, quantity: qty),
      );
      _itemNameCtrl.clear();
      _itemQtyCtrl.text = '1';
    });
  }

  Future<void> _submitOrder() async {
    setState(() => _submitError = null);
    final uid = _currentUid;
    if (uid.isEmpty) {
      const msg = 'يرجى تسجيل الدخول أولاً لإرسال الطلب';
      setState(() => _submitError = msg);
      _messenger.showSnackBar(
        const SnackBar(content: Text(msg, style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final freeText = _itemsCtrl.text.trim();
    final hasImage = _uploadedImageUrl != null && _uploadedImageUrl!.isNotEmpty;
    if (_orderItems.isEmpty && freeText.isEmpty && !hasImage) {
      const msg = 'يرجى إضافة بند واحد على الأقل أو إرفاق صورة الروشتة/الورقة';
      setState(() => _submitError = msg);
      _messenger.showSnackBar(
        const SnackBar(content: Text(msg, style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      const msg = 'يرجى إدخال اسم صاحب الطلب';
      setState(() => _submitError = msg);
      _messenger.showSnackBar(
        const SnackBar(content: Text(msg, style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty || !PhoneValidator.isValidEgyptianPhone(phone)) {
      const msg =
          'يرجى إدخال رقم محمول مصري صحيح (11 رقماً يبدأ بـ 010 أو 011 أو 012 أو 015)';
      setState(() => _submitError = msg);
      _messenger.showSnackBar(
        const SnackBar(content: Text(msg, style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final address = _addressCtrl.text.trim();
    if (address.isEmpty) {
      const msg = 'يرجى كتابة عنوان أو مكان التوصيل بالقرية';
      setState(() => _submitError = msg);
      _messenger.showSnackBar(
        const SnackBar(content: Text(msg, style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final combinedDescription = _orderItems.isNotEmpty
        ? [
            EshteriliService.formatItemsDescription(_orderItems),
            if (freeText.isNotEmpty) freeText,
          ].join('\n')
        : (freeText.isNotEmpty ? freeText : 'طلب شراء مرفق بالصورة 📸');

    setState(() => _isSubmitting = true);
    try {
      final orderId = await _service.createOrder(
        userId: uid,
        userName: name,
        userPhone: PhoneValidator.normalize(phone) ?? phone,
        items: List<EshteriliOrderItem>.from(_orderItems),
        itemsDescription: combinedDescription,
        estimatedBudget: 0.0,
        storeOrArea: _selectedDestination,
        deliveryAddress: address,
        imageUrl: _uploadedImageUrl ?? '',
        imageUrls: _uploadedImageUrl != null ? [_uploadedImageUrl!] : const [],
      );

      _itemsCtrl.clear();
      _itemNameCtrl.clear();
      _itemQtyCtrl.text = '1';
      _orderItems.clear();
      _uploadedImageUrl = null;

      // قراءة رقم الطلب وكود التسليم لعرضهما للعميل فوراً
      String createdOrderNumber = '';
      String createdClaimCode = '';
      try {
        final createdSnap = await _service
            .watchMyOrders(uid)
            .first
            .timeout(const Duration(seconds: 2));
        final created = createdSnap.where((o) => o.id == orderId).firstOrNull;
        if (created != null) {
          createdOrderNumber = created.orderNumber;
          createdClaimCode = created.claimCode;
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _currentView = 2;
        });

        if (createdOrderNumber.isNotEmpty && createdClaimCode.isNotEmpty) {
          await _showOrderCreatedConfirmation(
            orderNumber: createdOrderNumber,
            claimCode: createdClaimCode,
          );
        } else {
          _messenger.showSnackBar(
            const SnackBar(
              backgroundColor: Color(0xFF16A34A),
              content: Text(
                'تم إرسال طلبك للإدارة بنجاح لتوجيهه لأقرب مندوب متفرغ 🛵',
                style: TextStyle(fontFamily: 'Cairo'),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final errMsg = 'تعذر إرسال الطلب: $e';
        setState(() {
          _isSubmitting = false;
          _submitError = errMsg;
        });
        _messenger.showSnackBar(
          SnackBar(
            content: Text(errMsg, style: const TextStyle(fontFamily: 'Cairo')),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = _currentUid;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              // مقبض السحب العلوي
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),

              // المحتوى التفاعلي حسب الشاشة الحالية
              Expanded(
                child: ServiceMaintenanceGate(
                  serviceKey: QuickServiceKeys.eshterili,
                  serviceTitle: 'خدمة «إشتريلي» 🛒',
                  statusService: widget.statusService,
                  accentColor: const Color(0xFF2563EB),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _buildCurrentViewContent(theme, uid),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentViewContent(ThemeData theme, String uid) {
    switch (_currentView) {
      case 1:
        return _buildNewOrderView(theme);
      case 2:
        return _buildMyOrdersView(theme, uid);
      case 0:
      default:
        return _buildLandingView(theme, uid);
    }
  }

  // ───────────────────────── 1. الشاشة الافتتاحية: نبذة وشرح + زران ─────────────────────────
  Widget _buildLandingView(ThemeData theme, String uid) {
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        // ترويسة الشاشة
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.delivery_dining_rounded,
                  color: Color(0xFF2563EB),
                  size: 24,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'خدمة إشتريلي (مندوب القرية) 🛵',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                      ),
                    ),
                    Text(
                      'اطلب أي حاجة من أي مكان والدفع عند الاستلام',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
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
                // كارت النبذة التعريفية والشرح المنسق والحديث (قابل للطي لتوفير المساحة)
                Material(
                  color: Colors.transparent,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        colors: isDark
                            ? [
                                const Color(0xFF1E3A8A),
                                const Color(0xFF0F172A),
                              ]
                            : [
                                const Color(0xFFEFF6FF),
                                const Color(0xFFDBEAFE),
                              ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      border: Border.all(
                        color: const Color(0xFF2563EB)
                            .withValues(alpha: isDark ? 0.4 : 0.6),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2563EB)
                              .withValues(alpha: isDark ? 0.2 : 0.1),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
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
                            // الرأس الدائم مع زر التبديل القابل للطي
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF2563EB),
                                        Color(0xFF1D4ED8)
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF2563EB)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.delivery_dining_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'مندوب قرية أبودشيشة للشراء والتوصيل',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        'مشوارك الفوري الآن — أي غرض أو روشتة في أي وقت',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF2563EB),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // كبسولة إشارة الفتح والطي
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2563EB)
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFF2563EB)
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _isIntroExpanded ? 'طي' : 'تفاصيل',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF2563EB),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        _isIntroExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 16,
                                        color: const Color(0xFF2563EB),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // المحتوى القابل للطي
                            AnimatedCrossFade(
                              firstChild: const SizedBox(
                                  width: double.infinity, height: 0),
                              secondChild: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 10),
                                  Divider(
                                    color: const Color(0xFF2563EB)
                                        .withValues(alpha: 0.25),
                                    height: 1,
                                  ),
                                  const SizedBox(height: 10),

                                  // الفقرة التعريفية المنسقة بخط واضح يناسب كافة الأعمار
                                  Text(
                                    'خدمة مجتمعية مخصصة لأهالي قرية أبودشيشة لشراء احتياجاتك من القرية أو المراكز المجاورة (بلقاس، المعصرة، الستاموني) وتوصيلها لباب منزلك مع فاتورة المحل الورقية الأصلية والدفع عند الاستلام.',
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.65,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? Colors.grey.shade200
                                          : const Color(0xFF1E3A8A),
                                    ),
                                  ),

                                  const SizedBox(height: 12),

                                  // رقائق المزايا
                                  const QuickServiceFeaturesGrid(
                                    items: [
                                      QuickServiceFeatureItem(
                                        icon: Icons.bolt_rounded,
                                        title: 'توصيل فوري',
                                        subtitle: 'تنفيذ مباشر دون انتظار تسعير',
                                        color: Color(0xFF2563EB),
                                      ),
                                      QuickServiceFeatureItem(
                                        icon: Icons.receipt_long_rounded,
                                        title: 'فاتورة المحل الأصلية',
                                        subtitle: 'مطابقة الأسعار الفعلية بشفافية',
                                        color: Color(0xFF16A34A),
                                      ),
                                      QuickServiceFeatureItem(
                                        icon: Icons.home_rounded,
                                        title: 'لباب منزلك',
                                        subtitle: 'معاينة ودفع عند الاستلام',
                                        color: Color(0xFFD97706),
                                      ),
                                      QuickServiceFeatureItem(
                                        icon: Icons.vpn_key_rounded,
                                        title: 'كود تسليم آمن',
                                        subtitle: 'حماية وأمان كامل لطلبك',
                                        color: Color(0xFF7C3AED),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              crossFadeState: _isIntroExpanded
                                  ? CrossFadeState.showSecond
                                  : CrossFadeState.showFirst,
                              duration: const Duration(milliseconds: 280),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // 1. زر طلب شراء جديد
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 2,
                  ),
                  onPressed: () => setState(() => _currentView = 1),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_shopping_cart_rounded, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'طلب شراء جديد ➕',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 2. زر متابعة طلباتي
                StreamBuilder<List<EshteriliOrder>>(
                  stream: uid.isNotEmpty
                      ? _service.watchMyOrders(uid)
                      : const Stream.empty(),
                  builder: (context, snap) {
                    final ordersCount = snap.data?.length ?? 0;
                    final activeCount = snap.data
                            ?.where(
                                (o) => o.status == EshteriliStatus.inProgress)
                            .length ??
                        0;

                    return OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2563EB),
                        side: const BorderSide(
                            color: Color(0xFF2563EB), width: 1.5),
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => setState(() => _currentView = 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.receipt_long_rounded, size: 22),
                          const SizedBox(width: 8),
                          Text(
                            activeCount > 0
                                ? 'متابعة طلباتي ($activeCount جاري 🛵)'
                                : (ordersCount > 0
                                    ? 'متابعة طلباتي ($ordersCount)'
                                    : 'متابعة طلباتي 📦'),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 10),

                // 3. زر التقدم للعمل كمندوب في إشتريلي
                SizedBox(
                  height: 46,
                  child: TextButton.icon(
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => AgentApplicationSheet(
                          currentUserId: _currentUid,
                          initialRole: AgentJobRole.courier,
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF1D4ED8),
                      backgroundColor:
                          const Color(0xFF2563EB).withValues(alpha: 0.08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.badge_rounded, size: 19),
                    label: const Text(
                      'تقدم للعمل كمندوب «إشتريلي» 🛵',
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

  // ───────────────────────── 2. استمارة طلب شراء جديد المبسطة ─────────────────────────
  Widget _buildNewOrderView(ThemeData theme) {
    return Column(
      children: [
        // ترويسة الشاشة مع زر رجوع
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'رجوع للرئيسية',
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => setState(() => _currentView = 0),
              ),
              const Expanded(
                child: Text(
                  'طلب شراء جديد 📝',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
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
                  title: 'خطوات طلب «إشتريلي» (${_formStep + 1} من 3)',
                  accentColor: const Color(0xFF2563EB),
                  activeStep: _formStep,
                  steps: const [
                    'طلباتك',
                    'بيانات التوصيل',
                    'المراجعة والإرسال',
                  ],
                ),
                const SizedBox(height: 12),

                if (_formStep == 0) ...[
                // 1. كارت اختيار الفئة وإضافة البنود بشكل منسق
                StreamBuilder<List<EshteriliCategory>>(
                  stream: _service.watchCategories(),
                  builder: (context, catSnap) {
                    final cats =
                        catSnap.data ?? EshteriliService.defaultCategories;
                    final validNames = cats.map((c) => c.name).toList();
                    final currentCat = (_selectedCategory != null &&
                            validNames.contains(_selectedCategory))
                        ? _selectedCategory
                        : null;

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.add_shopping_cart_rounded,
                                  size: 19, color: Color(0xFF2563EB)),
                              SizedBox(width: 8),
                              Text(
                                '1. أضف طلباتك للقائمة',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: currentCat,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'اختر فئة الطلب *',
                              labelStyle: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.bold),
                              prefixIcon: const Icon(Icons.category_rounded,
                                  color: Color(0xFF2563EB)),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            hint: const Text(
                                'اضغط لاختيار الفئة (أدوية، بقالة...)',
                                style: TextStyle(fontSize: 13)),
                            items: validNames
                                .map((name) => DropdownMenuItem<String>(
                                      value: name,
                                      child: Text(name,
                                          style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600)),
                                    ))
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedCategory = val),
                          ),
                          if (currentCat != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextField(
                                    controller: _itemNameCtrl,
                                    style: const TextStyle(fontSize: 14),
                                    decoration: InputDecoration(
                                      labelText: 'المطلوب في ($currentCat) *',
                                      hintText: 'اكتب اسم الصنف...',
                                      labelStyle: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold),
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: _itemQtyCtrl,
                                    style: const TextStyle(fontSize: 14),
                                    decoration: InputDecoration(
                                      labelText: 'الكمية *',
                                      hintText: '2 كيلو / علبة',
                                      labelStyle: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold),
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _addStructuredItem,
                              icon: const Icon(Icons.add_circle_outline_rounded),
                              label: const Text(
                                'إضافة البند للفاتورة ➕',
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),

                if (_orderItems.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  // كارت الفاتورة المنسقة لبنود العميل المضافة
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.32),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF2563EB).withValues(alpha: 0.08),
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(15)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.receipt_long_rounded,
                                  size: 18, color: Color(0xFF1D4ED8)),
                              const SizedBox(width: 8),
                              Text(
                                'فاتورة طلباتك (${_orderItems.length} بند)',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(14, 10, 14, 4),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text('الصنف / الفئة',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey)),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('الكمية',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey)),
                              ),
                              SizedBox(width: 34),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        for (int i = 0; i < _orderItems.length; i++) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _orderItems[i].name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        _orderItems[i].category,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color:
                                              theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2563EB)
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _orderItems[i].quantity,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF1D4ED8),
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'حذف البند',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      setState(() => _orderItems.removeAt(i)),
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      color: Colors.red, size: 19),
                                ),
                              ],
                            ),
                          ),
                          if (i < _orderItems.length - 1)
                            const Divider(height: 1, indent: 14, endIndent: 14),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // ملاحظات إضافية اختيارية
                TextField(
                  controller: _itemsCtrl,
                  minLines: 1,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'ملاحظات إضافية أو طلب مكتوب (اختياري)',
                    hintText: 'أي تفاصيل إضافية للمندوب...',
                    labelStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                    hintStyle:
                        const TextStyle(fontSize: 12, color: Colors.grey),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),

                const SizedBox(height: 8),

                // زر بسيط وإضافي لتصوير ورقة أو روشتة
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    final url = await pickAndUploadImage(context,
                        current: _uploadedImageUrl);
                    if (url != null && mounted) {
                      setState(() => _uploadedImageUrl = url);
                    }
                  },
                  icon: Icon(
                    _uploadedImageUrl != null
                        ? Icons.check_circle_rounded
                        : Icons.camera_alt_outlined,
                    size: 18,
                    color: _uploadedImageUrl != null
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF2563EB),
                  ),
                  label: Text(
                    _uploadedImageUrl != null
                        ? 'تم إرفاق صورة الطلب / الروشتة (تغيير الصورة)'
                        : '📸 أو صوّر ورقة الطلبات / الروشتة (اختياري)',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _uploadedImageUrl != null
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF2563EB),
                    ),
                  ),
                ),

                if (_uploadedImageUrl != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AppImageCache.image(
                          url: _uploadedImageUrl!,
                          width: 50,
                          height: 50,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'الصورة مرفقة ومجهزة لتسليمها للمندوب ✅',
                          style: TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF16A34A),
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        tooltip: 'حذف الصورة',
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.red, size: 20),
                        onPressed: () =>
                            setState(() => _uploadedImageUrl = null),
                      ),
                    ],
                  ),
                ],

                ] else if (_formStep == 1) ...[

                // 2. حقل الاسم (مملوء تلقائياً وقابل للتعديل)
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'اسم صاحب الطلب *',
                    labelStyle: const TextStyle(fontSize: 13),
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),

                const SizedBox(height: 12),

                // 3. حقل رقم التليفون (مملوء تلقائياً وقابل للتعديل)
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'رقم الهاتف للتواصل *',
                    labelStyle: const TextStyle(fontSize: 13),
                    prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),

                const SizedBox(height: 12),

                // 4. حقل عنوان ومكان التوصيل وتحديد الوجهة (تظهر رسوم التوصيل بعد اكتمال الطلب وتحديد الوجهة)
                DropdownButtonFormField<String>(
                  initialValue: _selectedDestination,
                  decoration: InputDecoration(
                    labelText: 'وجهة الشراء والتوصيل *',
                    labelStyle: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.bold),
                    prefixIcon: const Icon(Icons.map_outlined, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _destinationFees.keys
                      .map((d) => DropdownMenuItem<String>(
                            value: d,
                            child: Text(d,
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w600)),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedDestination = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _addressCtrl,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'عنوان أو مكان التوصيل بالقرية *',
                    hintText:
                        'مثال: بجوار المسجد الكبير، منزل فلان، شارع كذا...',
                    labelStyle: const TextStyle(fontSize: 13.5),
                    hintStyle:
                        const TextStyle(fontSize: 12, color: Colors.grey),
                    prefixIcon:
                        const Icon(Icons.location_on_outlined, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),

                ] else ...[
                  // الخطوة 3: مراجعة ملخص الطلب والتوصيل قبل الإرسال
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.fact_check_rounded,
                                color: Color(0xFF2563EB), size: 20),
                            SizedBox(width: 8),
                            Text(
                              'مراجعة تفاصيل طلبك',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        if (_orderItems.isNotEmpty) ...[
                          Text(
                            'البنود المضافة (${_orderItems.length}):',
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          ..._orderItems.map((it) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• [${it.category}] ${it.name} (${it.quantity})',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              )),
                        ],
                        if (_itemsCtrl.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'ملاحظات: ${_itemsCtrl.text.trim()}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                        ],
                        if (_uploadedImageUrl != null &&
                            _uploadedImageUrl!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          const Text(
                            '📸 مرفق صورة للطلب / الروشتة',
                            style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF16A34A),
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                        const Divider(height: 16),
                        Text('العميل: ${_nameCtrl.text.trim()}',
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text('الهاتف: ${_phoneCtrl.text.trim()}',
                            style: const TextStyle(fontSize: 12.5)),
                        const SizedBox(height: 3),
                        Text(
                            'التوصيل: $_selectedDestination — ${_addressCtrl.text.trim()}',
                            style: const TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.local_shipping_rounded,
                            color: Color(0xFF16A34A), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'رسوم التوصيل التقديرية لوجهة ($_selectedDestination): ${(_destinationFees[_selectedDestination] ?? 10).toStringAsFixed(0)} ج.م · والدفع بالفاتورة عند الاستلام.',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                ServiceStepNavBar(
                  currentStep: _formStep,
                  totalSteps: 3,
                  accentColor: const Color(0xFF2563EB),
                  submitLabel: 'إرسال الطلب للمندوب الآن 🛵',
                  submitIcon: Icons.send_rounded,
                  isSubmitting: _isSubmitting,
                  errorMessage: _submitError,
                  onBack: () => setState(() {
                    _submitError = null;
                    _formStep = (_formStep - 1).clamp(0, 2);
                  }),
                  onNext: () {
                    if (_formStep == 0) {
                      final hasContent = _orderItems.isNotEmpty ||
                          _itemsCtrl.text.trim().isNotEmpty ||
                          (_uploadedImageUrl != null &&
                              _uploadedImageUrl!.isNotEmpty);
                      if (!hasContent) {
                        setState(() => _submitError =
                            'يرجى إضافة صنف واحد على الأقل أو كتابة الطلب أو تصوير الورقة قبل الانتقال');
                        return;
                      }
                    } else if (_formStep == 1) {
                      if (_nameCtrl.text.trim().isEmpty ||
                          _phoneCtrl.text.trim().isEmpty ||
                          _addressCtrl.text.trim().isEmpty) {
                        setState(() => _submitError =
                            'يرجى إدخال الاسم ورقم الهاتف وعنوان التوصيل قبل المتابعة');
                        return;
                      }
                    }
                    setState(() {
                      _submitError = null;
                      _formStep = (_formStep + 1).clamp(0, 2);
                    });
                  },
                  onSubmit: _submitOrder,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── 3. شاشة متابعة طلباتي (كروت العمليات الموجزة) ─────────────────────────
  Widget _buildMyOrdersView(ThemeData theme, String uid) {
    if (uid.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline_rounded,
                size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('يرجى تسجيل الدخول أولاً لمتابعة طلباتك',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () => setState(() => _currentView = 0),
              child: const Text('رجوع للرئيسية',
                  style: TextStyle(fontFamily: 'Cairo')),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // ترويسة شاشة متابعة طلباتي مع زر رجوع وزر طلب جديد
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'رجوع للرئيسية',
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => setState(() => _currentView = 0),
              ),
              const Expanded(
                child: Text(
                  'متابعة طلباتي 📦',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _currentView = 1),
                icon: const Icon(Icons.add, size: 16),
                label: const Text(
                  'طلب جديد',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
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
          child: StreamBuilder<List<EshteriliOrder>>(
            stream: _service.watchMyOrders(uid),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final orders = snapshot.data ?? [];
              if (orders.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.receipt_long_outlined,
                            size: 54, color: Colors.grey),
                        const SizedBox(height: 12),
                        const Text(
                          'ليس لديك أي طلبات سابقة في إشتريلي',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'اطلب أي مشتريات وسيقوم مندوب القرية بتلبيتها فوراً.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => setState(() => _currentView = 1),
                          icon: const Icon(Icons.add_shopping_cart_rounded,
                              size: 18),
                          label: const Text('أرسل أول طلب الآن 🛵',
                              style: TextStyle(fontFamily: 'Cairo')),
                        ),
                      ],
                    ),
                  ),
                );
              }

              // قائمة كروت العمليات الموجزة
              return ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: orders.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  return _buildOrderSummaryCard(theme, orders[index]);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  /// كارت العملية الموجز والمرتب:
  /// يحتوي فقط على: (حالة العملية - تاريخ العملية - رقم العملية - مبلغ العملية)
  Widget _buildOrderSummaryCard(ThemeData theme, EshteriliOrder order) {
    final isCompleted = order.status == EshteriliStatus.completed;
    final isCancelled = order.status == EshteriliStatus.cancelled;
    final isInProgress = order.status == EshteriliStatus.inProgress;

    final Color statusColor = isCompleted
        ? const Color(0xFF16A34A)
        : (isCancelled ? Colors.red : const Color(0xFF2563EB));

    final String statusLabel = isCompleted
        ? 'تم التسليم بنجاح ✅'
        : (isCancelled ? 'ملغي ❌' : 'جاري الشراء والتوصيل 🛵');

    final String priceText = order.totalAmount > 0
        ? '${order.totalAmount.toStringAsFixed(0)} ج'
        : 'حسب فاتورة المحل 🧾';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      elevation: isInProgress ? 2 : 1,
      child: InkWell(
        onTap: () => _showOrderDetailSheet(context, theme, order),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: statusColor.withValues(alpha: isInProgress ? 0.6 : 0.3),
              width: isInProgress ? 1.5 : 1.0,
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. رقم العملية وحالة العملية
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tag_rounded, size: 16, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        order.orderNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // 2. تاريخ العملية ومبلغ العملية
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined,
                          size: 14, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(
                        _formatDate(order.createdAt),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Icon(Icons.payments_outlined,
                          size: 15, color: Color(0xFF16A34A)),
                      const SizedBox(width: 4),
                      Text(
                        priceText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: order.totalAmount > 0
                              ? const Color(0xFF16A34A)
                              : Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),

              // 3. تلميح النقر للتفاصيل
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.itemsDescription,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => _reorderPrevious(order),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF2563EB).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.replay_rounded,
                                  size: 13, color: Color(0xFF2563EB)),
                              SizedBox(width: 3),
                              Text(
                                'إعادة الطلب 🔄',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Row(
                        children: [
                          Text(
                            'تفاصيل العملية 👈',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                          Icon(Icons.chevron_left_rounded,
                              size: 16, color: Color(0xFF2563EB)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────── 4. شيت تفاصيل العملية بالكامل ─────────────────────────
  void _showOrderDetailSheet(
      BuildContext context, ThemeData theme, EshteriliOrder order) {
    final isCompleted = order.status == EshteriliStatus.completed;
    final isCancelled = order.status == EshteriliStatus.cancelled;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded,
                        color: Color(0xFF2563EB), size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تفاصيل العملية (${order.orderNumber})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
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
                      // مؤشر التتبع المباشر
                      if (!isCancelled) ...[
                        _buildLiveOrderStepper(order),
                        const SizedBox(height: 16),
                      ],

                      // كارت تفاصيل البنود والكميات
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: Colors.grey.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.shopping_bag_outlined,
                                    size: 16, color: Color(0xFF2563EB)),
                                SizedBox(width: 6),
                                Text(
                                  'الطلبات والكميات المطلوبة:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              order.itemsDescription,
                              style: const TextStyle(fontSize: 13, height: 1.4),
                            ),
                            if (order.deliveryAddress.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.location_on_outlined,
                                      size: 14, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      'التوصيل إلى: ${order.deliveryAddress}',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.grey),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),

                      // الصورة المرفوعة من العميل إن وجدت
                      if (order.imageUrl.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => _showImageZoomDialog(context,
                              order.imageUrl, 'صورة الطلب / الروشتة 📸'),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.grey.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.grey.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: AppImageCache.image(
                                    url: order.imageUrl,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'معاينة صورة الطلب أو الروشتة المرفقة 📸',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const Icon(Icons.zoom_in_rounded,
                                    size: 20, color: Color(0xFF2563EB)),
                              ],
                            ),
                          ),
                        ),
                      ],

                      // فاتورة المحل الأصلية المرفقة من المندوب
                      if (order.receiptImageUrl.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => _showImageZoomDialog(context,
                              order.receiptImageUrl, 'فاتورة المحل الأصلية 🧾'),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB)
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: const Color(0xFF2563EB)
                                      .withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: AppImageCache.image(
                                    url: order.receiptImageUrl,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'فاتورة المحل الورقية الأصلية 🧾',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5,
                                          color: Color(0xFF1D4ED8),
                                        ),
                                      ),
                                      Text(
                                        'انقر لمعاينة صورة فاتورة المشتريات ومطابقة الأسعار',
                                        style: TextStyle(
                                            fontSize: 10, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.zoom_in_rounded,
                                    size: 22, color: Color(0xFF2563EB)),
                              ],
                            ),
                          ),
                        ),
                      ],

                      // كود الاستلام السري
                      if (!isCancelled) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: const Color(0xFFD97706)
                                    .withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.vpn_key_rounded,
                                  color: Color(0xFFD97706), size: 24),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'كود استلامك للمندوب عند التوصيل:',
                                      style: TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF92400E)),
                                    ),
                                    Text(
                                      order.claimCode,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 4,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isCompleted)
                                const Chip(
                                  label: Text('مُستلم ✅',
                                      style: TextStyle(
                                          fontSize: 10, color: Colors.green)),
                                  backgroundColor: Color(0xFFDCFCE7),
                                ),
                            ],
                          ),
                        ),
                      ],

                      // بيانات المندوب إن وُجد
                      if (order.assignedAgentPhone.isNotEmpty &&
                          !isCompleted &&
                          !isCancelled) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF16A34A).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: const Color(0xFF16A34A)
                                    .withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 18,
                                backgroundColor: Color(0xFF16A34A),
                                child: Icon(Icons.delivery_dining_rounded,
                                    color: Colors.white, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'المندوب: ${order.assignedAgentName.isNotEmpty ? order.assignedAgentName : 'مندوب القرية'}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5),
                                    ),
                                    Text(order.assignedAgentPhone,
                                        style: const TextStyle(
                                            fontSize: 10.5,
                                            color: Colors.grey)),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'اتصال هاتفي',
                                icon: const Icon(Icons.phone_in_talk_rounded,
                                    color: Color(0xFF16A34A), size: 20),
                                onPressed: () =>
                                    launchPhoneCall(order.assignedAgentPhone),
                              ),
                              IconButton(
                                tooltip: 'واتساب',
                                icon: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: Color(0xFF16A34A),
                                    size: 20),
                                onPressed: () {
                                  final waUrl = egyptianWhatsAppUrl(
                                      order.assignedAgentPhone);
                                  if (waUrl != null) launchWhatsAppUrl(waUrl);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],

                      // الحساب المالي
                      const SizedBox(height: 12),
                      if (order.isPriced) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('قيمة المشتريات الفعلية:',
                                      style: TextStyle(fontSize: 11.5)),
                                  Text('${order.itemCost.toStringAsFixed(0)} ج',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('أجرة التوصيل:',
                                      style: TextStyle(fontSize: 11.5)),
                                  Text(
                                      '${(order.deliveryFee + order.serviceFee).toStringAsFixed(0)} ج',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold)),
                                ],
                              ),
                              const Divider(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('الإجمالي عند الاستلام:',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold)),
                                  Text(
                                    '${order.totalAmount.toStringAsFixed(0)} ج',
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF16A34A)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.info_outline,
                                  size: 16, color: Colors.blue),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'الدفع كاش عند الاستلام والمعاينة حسب فاتورة المحل الورقية + رسوم التوصيل 🧾',
                                  style: TextStyle(
                                      fontSize: 11, color: Colors.blue),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),

                      // زر إعادة طلب نفس الاحتياجات بنقرة واحدة
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _reorderPrevious(order);
                        },
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: const Text(
                          'إعادة طلب نفس الاحتياجات بنقرة واحدة 🔄',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // زر محادثة واتساب المباشرة
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          final phone = order.assignedAgentPhone.isNotEmpty
                              ? order.assignedAgentPhone
                              : '01032231330';
                          final text =
                              'السلام عليكم، بخصوص طلبي في خدمة إشتريلي رقم (${order.orderNumber})...';
                          final wa = egyptianWhatsAppUrl(phone);
                          if (wa != null) {
                            launchWhatsAppUrl(
                                '$wa?text=${Uri.encodeComponent(text)}');
                          }
                        },
                        icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                        label: Text(
                          order.assignedAgentPhone.isNotEmpty
                              ? 'محادثة المندوب (${order.assignedAgentName.isNotEmpty ? order.assignedAgentName : 'مندوب القرية'}) واتساب 💬'
                              : 'واتساب الإدارة للشكاوى والتعديلات (01032231330) 💬',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF16A34A),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          final wa = egyptianWhatsAppUrl('01032231330');
                          if (wa != null) {
                            final text =
                                'السلام عليكم، لدي شكوى أو تعديل على طلب إشتريلي رقم (${order.orderNumber})';
                            launchWhatsAppUrl(
                                '$wa?text=${Uri.encodeComponent(text)}');
                          }
                        },
                        icon: const Icon(Icons.support_agent_rounded, size: 18),
                        label: const Text(
                          'شكوى أو تعديل — واتساب الإدارة (01032231330)',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // زر طباعة ومشاركة الفاتورة
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () =>
                            CommercialReceiptDialog.showEshteriliReceipt(
                          context,
                          order: order,
                        ),
                        icon: const Icon(Icons.print_rounded,
                            size: 18, color: Color(0xFF2563EB)),
                        label: const Text(
                          'طباعة ومشاركة فاتورة الطلب 🖨️',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),

                      if (!order.status.isTerminal &&
                          order.status != EshteriliStatus.cancelRequested) ...[
                        const SizedBox(height: 6),
                        Center(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                                foregroundColor: Colors.red),
                            icon: const Icon(Icons.cancel_outlined, size: 16),
                            label: Text(
                              order.status == EshteriliStatus.inProgress
                                  ? 'طلب إلغاء (بعد التحرك)'
                                  : 'إلغاء الطلب',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _confirmCancelOrder(order);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLiveOrderStepper(EshteriliOrder order) {
    final step = order.status == EshteriliStatus.completed ? 3 : 2;
    return OrderProgressStepper(
      nodeRadius: 12,
      dividerWidth: 24,
      fontSize: 9.5,
      steps: [
        const OrderProgressStep(label: 'استلام الطلب 📝', isDone: true),
        OrderProgressStep(label: 'جاري الشراء والتوصيل 🛵', isDone: step >= 2),
        OrderProgressStep(label: 'تم التسليم ✅', isDone: step >= 3),
      ],
    );
  }

  Future<void> _showOrderCreatedConfirmation({
    required String orderNumber,
    required String claimCode,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded,
                color: Color(0xFF16A34A), size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'تم إرسال طلبك بنجاح!',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'رقم الطلب: $orderNumber',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    'كود التسليم السري (احتفظ به)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    claimCode,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'أعطِ هذا الكود للمندوب فقط عند استلام طلبك والتأكد منه. الكود لا يظهر في الفاتورة المطبوعة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('حسناً، متابعة الطلب'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmCancelOrder(EshteriliOrder order) async {
    // إذا كان الطلب قد تم توجيهه لمندوب بالفعل (inProgress)، يُمنع الإلغاء الصامت المجاني
    if (order.status == EshteriliStatus.inProgress) {
      final reasonCtrl = TextEditingController();
      final sendLate = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('طلب إلغاء بعد تحرك المندوب',
              style: TextStyle(fontFamily: 'Cairo')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'تم توجيه طلبك بالفعل للمندوب. في حال الإلغاء بعد التحرك أو عند الوصول قد تُحتسب رسوم مشوار التوصيل.',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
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
                child: const Text('تراجع')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إرسال طلب الإلغاء'),
            ),
          ],
        ),
      );
      if (sendLate == true && mounted) {
        final reason = reasonCtrl.text.trim().isEmpty
            ? 'طلب إلغاء من العميل بعد التحرك'
            : reasonCtrl.text.trim();
        await _service.requestLateCancel(order.id, reason: reason);
        if (mounted) {
          _messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'تم إرسال طلب الإلغاء للإدارة والمندوب للمراجعة',
                style: TextStyle(fontFamily: 'Cairo'),
              ),
            ),
          );
        }
      }
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إلغاء طلب الشراء',
            style: TextStyle(fontFamily: 'Cairo')),
        content: const Text('هل أنت متأكد من رغبتك في إلغاء هذا الطلب؟',
            style: TextStyle(fontFamily: 'Cairo')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('تراجع')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد الإلغاء',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      await _service.cancelOrder(order.id);
      if (mounted) {
        _messenger.showSnackBar(
          const SnackBar(
              content: Text('تم إلغاء الطلب بنجاح',
                  style: TextStyle(fontFamily: 'Cairo'))),
        );
      }
    }
  }

  void _showImageZoomDialog(
      BuildContext context, String imageUrl, String title) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13)),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(16)),
              child: InteractiveViewer(
                child: AppImageCache.image(
                  url: imageUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
