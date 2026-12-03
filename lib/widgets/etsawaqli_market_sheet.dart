import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/utils/contact_links.dart';
import '../core/utils/launch_link.dart';
import '../core/utils/phone_validator.dart';
import '../models/agent_application_model.dart';
import '../models/etsawaqli_model.dart';
import '../services/etsawaqli_service.dart';
import '../services/quick_service_status_service.dart';
import '../services/user_service.dart';
import 'agent_application_sheet.dart';
import 'commercial_receipt_dialog.dart';
import 'order_progress_stepper.dart';
import 'quick_service_features_grid.dart';
import 'service_maintenance_gate.dart';
import 'service_step_header.dart';

/// 🧺 نافذة خدمة «إتسوقلي» للمستخدم
///
/// مصممة ببساطة وسلاسة لتناسب كافة ثقافات ومستويات المستخدمين:
/// 1. الشاشة الرئيسية: نبذة تعريفية راقية وشرح للخدمة + زر "قائمة المشتريات" + زر "سجل العمليات".
/// 2. قائمة المشتريات: اختيار السوق والأصناف والكميات مع إمكانية إضافة أصناف خاصة تعامل كالبنود الأصلية، وبيانات التوصيل.
/// 3. سجل العمليات: كروت عمليات ملخصة (حالة العملية - تاريخ العملية - رقم العملية - مبلغ العملية) مع فتح التفاصيل بدون كود تسليم.
class EtsawaqliMarketSheet extends StatefulWidget {
  const EtsawaqliMarketSheet({
    super.key,
    this.initialView = 0,
    this.service,
    this.userService,
    this.statusService,
    this.currentUserId,
    this.initialExpandIntro = false,
  });

  /// 0: شاشة التفاصيل والنبذة التعريفية (الافتراضية)
  /// 1: قائمة المشتريات واختيار السلع
  /// 2: سجل العمليات (كروت العمليات الموجزة)
  final int initialView;

  /// خدمة إتسوقلي (تسمح بالحقن للاختبارات)
  final EtsawaqliService? service;

  /// خدمة المستخدم (تسمح بالحقن للاختبارات)
  final UserService? userService;

  /// خدمة حالة التشغيل (تسمح بالحقن للاختبارات)
  final QuickServiceStatusService? statusService;

  /// معرف المستخدم الحالي (تسمح بالحقن للاختبارات)
  final String? currentUserId;

  /// حالة فتح كارت النبذة التعريفية افتراضياً (افتراضياً مطوي لتوفير المساحة)
  final bool initialExpandIntro;

  @override
  State<EtsawaqliMarketSheet> createState() => _EtsawaqliMarketSheetState();
}

class _EtsawaqliMarketSheetState extends State<EtsawaqliMarketSheet> {
  late final EtsawaqliService _service;
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  ScaffoldMessengerState get _messenger =>
      _messengerKey.currentState ?? ScaffoldMessenger.of(context);

  late int _currentView; // 0: نبذة وأزرار رئيسية, 1: قائمة المشتريات, 2: سجل العمليات
  late bool _isIntroExpanded;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  // إدخال صنف خاص ليس بالقوائم
  final TextEditingController _customItemNameCtrl = TextEditingController();
  double _customItemQty = 1.0;
  String _customItemUnit = 'كيلو';

  bool _isSubmitting = false;
  String? _submitError;
  int _formStep = 0;
  EtsawaqliProductItem? _pickedCatalogProduct;
  double _pickedCatalogQty = 1.0;

  EtsawaqliMarket? _selectedMarket;
  final Map<String, double> _cartQuantities = {}; // productId -> quantity
  final Map<String, String> _cartNotes = {}; // productId -> notes
  final List<EtsawaqliCartItem> _customItems = []; // أصناف خاصة غير مقيدة بالقائمة الافتراضية

  final List<String> _categories = [
    'الكل',
    'خضروات',
    'فواكه',
    'دواجن',
    'لحوم',
    'أسماك',
    'ألبان وجبن',
  ];

  final List<String> _units = ['كيلو', 'نصف كيلو', 'ربطة', 'قفص / كرتونة', 'حبة / رأس'];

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
    _service = widget.service ?? EtsawaqliService();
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
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    _customItemNameCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final h = (dt.hour % 12 == 0 ? 12 : dt.hour % 12).toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'م' : 'ص';
    return '$d/$m/$y • $h:$min $period';
  }

  double _calculateItemsSubtotal(List<EtsawaqliProductItem> allProducts) {
    double sum = 0.0;
    for (final p in allProducts) {
      final q = _cartQuantities[p.id] ?? 0.0;
      if (q > 0) {
        sum += q * p.estimatedPrice;
      }
    }
    for (final c in _customItems) {
      sum += c.totalPrice;
    }
    return sum;
  }

  List<EtsawaqliCartItem> _buildCartItems(List<EtsawaqliProductItem> allProducts) {
    final list = <EtsawaqliCartItem>[];
    for (final p in allProducts) {
      final q = _cartQuantities[p.id] ?? 0.0;
      if (q > 0) {
        list.add(EtsawaqliCartItem(
          productId: p.id,
          productName: p.name,
          category: p.category,
          unit: p.unit,
          quantity: q,
          unitPrice: p.estimatedPrice,
          userNotes: _cartNotes[p.id] ?? '',
        ));
      }
    }
    list.addAll(_customItems);
    return list;
  }

  void _addCustomItemDirectly() {
    final name = _customItemNameCtrl.text.trim();
    if (name.isEmpty) {
      _messenger.showSnackBar(
        const SnackBar(
          content: Text('يرجى كتابة اسم الصنف المراد إضافته', style: TextStyle(fontFamily: 'Cairo')),
        ),
      );
      return;
    }

    final newItem = EtsawaqliCartItem(
      productId: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      productName: name,
      category: 'أصناف خاصة',
      unit: _customItemUnit,
      quantity: _customItemQty,
      unitPrice: 0.0, // يُحسب بسعر السوق الفعلي
      isCustom: true,
    );

    setState(() {
      _customItems.add(newItem);
      _customItemNameCtrl.clear();
      _customItemQty = 1.0;
    });

    _messenger.showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF16A34A),
        content: Text('تمت إضافة "$name" إلى قائمة مشترياتك بنجاح ✅', style: const TextStyle(fontFamily: 'Cairo')),
      ),
    );
  }

  void _reorderPrevious(EtsawaqliOrder order) {
    setState(() {
      for (final item in order.items) {
        if (item.isCustom) {
          final exists = _customItems.any((c) => c.productName == item.productName);
          if (!exists) {
            _customItems.add(item);
          }
        } else {
          _cartQuantities[item.productId] = item.quantity;
        }
      }
      if (order.deliveryAddress.isNotEmpty) {
        _addressCtrl.text = order.deliveryAddress;
      }
      _currentView = 1;
    });

    _messenger.showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF16A34A),
        content: Text(
          'تم نسخ أصناف الشروة إلى سلة المشتريات بنجاح 🧺',
          style: TextStyle(fontFamily: 'Cairo'),
        ),
      ),
    );
  }

  Future<void> _submitMarketOrder(List<EtsawaqliProductItem> allProducts) async {
    setState(() => _submitError = null);
    final uid = _currentUid;
    if (uid.isEmpty) {
      const msg = 'يرجى تسجيل الدخول أولاً لإرسال طلب التسوق';
      setState(() => _submitError = msg);
      _messenger.showSnackBar(
        const SnackBar(content: Text(msg, style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final cartItems = _buildCartItems(allProducts);
    if (cartItems.isEmpty) {
      const msg = 'يرجى اختيار أو إضافة صنف واحد على الأقل في قائمة المشتريات';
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
      const msg = 'يرجى إدخال عنوان أو مكان التوصيل بالقرية';
      setState(() => _submitError = msg);
      _messenger.showSnackBar(
        const SnackBar(content: Text(msg, style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final market = _selectedMarket ?? EtsawaqliService.defaultMarkets.first;
    final subtotal = _calculateItemsSubtotal(allProducts);

    setState(() => _isSubmitting = true);
    try {
      final orderId = await _service.createOrder(
        userId: uid,
        userName: name,
        userPhone: PhoneValidator.normalize(phone) ?? phone,
        marketId: market.id,
        marketName: market.name,
        marketDay: market.dayOfWeek,
        items: cartItems,
        itemsSubtotal: subtotal,
        serviceFee: market.serviceFee,
        deliveryFee: market.deliveryFee,
        deliveryAddress: address,
        notes: _notesCtrl.text.trim(),
      );

      _cartQuantities.clear();
      _cartNotes.clear();
      _customItems.clear();
      _notesCtrl.clear();

      String createdInvoiceNumber = '';
      String createdClaimCode = '';
      try {
        final createdSnap = await _service
            .watchMyOrders(uid)
            .first
            .timeout(const Duration(seconds: 2));
        final created = createdSnap.where((o) => o.id == orderId).firstOrNull;
        if (created != null) {
          createdInvoiceNumber = created.invoiceNumber;
          createdClaimCode = created.claimCode;
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _currentView = 2; // الانتقال مباشرة لسجل العمليات
        });

        if (createdInvoiceNumber.isNotEmpty && createdClaimCode.isNotEmpty) {
          await _showOrderCreatedConfirmation(
            invoiceNumber: createdInvoiceNumber,
            claimCode: createdClaimCode,
          );
        } else {
          _messenger.showSnackBar(
            const SnackBar(
              backgroundColor: Color(0xFF16A34A),
              content: Text(
                'تم تسجيل طلب تسوقك بنجاح! ستتسوق المندوبة وتوصل لك يوم السوق حتى باب بيتك 🧺',
                style: TextStyle(fontFamily: 'Cairo'),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final errMsg = 'تعذر تسجيل الطلب: $e';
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
        maxHeight: MediaQuery.of(context).size.height * 0.92,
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
              // مقبض النافذة العلوي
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
                  serviceKey: QuickServiceKeys.etsawaqli,
                  serviceTitle: 'خدمة «إتسوقلي» 🧺',
                  statusService: widget.statusService,
                  accentColor: const Color(0xFF16A34A),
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
        return _buildShoppingListView(theme);
      case 2:
        return _buildOrdersHistoryView(theme, uid);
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
                  color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.shopping_basket_rounded,
                  color: Color(0xFF16A34A),
                  size: 24,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'خدمة إتسوقلي (تسوق أسواق القرية) 🧺',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        ),
                    ),
                    Text(
                      'تسوق سوق الجمعة والأسواق المجاورة حتى باب منزلك',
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
                                const Color(0xFF14532D),
                                const Color(0xFF0F172A),
                              ]
                            : [
                                const Color(0xFFF0FDF4),
                                const Color(0xFFDCFCE7),
                              ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      border: Border.all(
                        color: const Color(0xFF16A34A).withValues(alpha: isDark ? 0.4 : 0.6),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF16A34A).withValues(alpha: isDark ? 0.2 : 0.1),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() => _isIntroExpanded = !_isIntroExpanded),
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
                                      colors: [Color(0xFF16A34A), Color(0xFF15803D)],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF16A34A).withValues(alpha: 0.35),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.shopping_basket_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'خدمة إتسوقلي — تسوق أسواق القرية والمراكز',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        'خزين بيتك الأسبوعي بسعر السوق وتوصيل موفّر لباب بيتك',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF16A34A),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // كبسولة إشارة الفتح والطي
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF16A34A).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFF16A34A).withValues(alpha: 0.35),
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
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        _isIntroExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 16,
                                        color: const Color(0xFF16A34A),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // المحتوى القابل للطي
                            AnimatedCrossFade(
                              firstChild: const SizedBox(width: double.infinity, height: 0),
                              secondChild: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 10),
                                  Divider(
                                    color: const Color(0xFF16A34A).withValues(alpha: 0.25),
                                    height: 1,
                                  ),
                                  const SizedBox(height: 10),

                                  // الفقرة التعريفية المنسقة
                                  Text(
                                    'خدمتك المخصصة لتسوق الخضار والفواكه واللحوم والأسماك والدواجن والتموين الطازج من سوق الجمعة بأبودشيشة وأسواق المراكز المجاورة (بلقاس، المعصرة، الستاموني...). نوفر عليك عناء وتعب ومصاريف المشوار، مع انتقاء أجود البضائع الطازجة وتوصيلها حتى باب منزلك في مواعيد الأسواق أو فوراً، والدفع عند المعاينة والاستلام.',
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.65,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.grey.shade200 : const Color(0xFF14532D),
                                    ),
                                  ),

                                  const SizedBox(height: 12),

                                  // رقائق المزايا
                                  const QuickServiceFeaturesGrid(
                                    items: [
                                      QuickServiceFeatureItem(
                                        icon: Icons.eco_rounded,
                                        title: 'أسعار السوق الحقيقية',
                                        subtitle: 'شراء بأسعار وتخفيضات السوق',
                                        color: Color(0xFF16A34A),
                                      ),
                                      QuickServiceFeatureItem(
                                        icon: Icons.verified_rounded,
                                        title: 'تنقية وجودة ممتازة',
                                        subtitle: 'اختيار طازج ونضج يناسبك',
                                        color: Color(0xFF2563EB),
                                      ),
                                      QuickServiceFeatureItem(
                                        icon: Icons.local_shipping_rounded,
                                        title: 'توصيل لباب بيتك',
                                        subtitle: 'استلام مريح دون تعب المشوار',
                                        color: Color(0xFFD97706),
                                      ),
                                      QuickServiceFeatureItem(
                                        icon: Icons.payments_rounded,
                                        title: 'دفع عند الاستلام',
                                        subtitle: 'معاينة البضاعة والدفع كاش',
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

                // 1. زر قائمة المشتريات
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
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
                        'قائمة المشتريات 🧺',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 2. زر سجل العمليات
                StreamBuilder<List<EtsawaqliOrder>>(
                  stream: uid.isNotEmpty ? _service.watchMyOrders(uid) : const Stream.empty(),
                  builder: (context, snap) {
                    final ordersCount = snap.data?.length ?? 0;
                    final activeCount = snap.data?.where((o) => o.status == 'shopping' || o.status == 'delivering' || o.status == 'pending').length ?? 0;

                    return OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF16A34A),
                        side: const BorderSide(color: Color(0xFF16A34A), width: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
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
                                ? 'سجل العمليات ($activeCount جاري 🧺)'
                                : (ordersCount > 0 ? 'سجل العمليات ($ordersCount)' : 'سجل العمليات 📜'),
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

                // 3. زر التقدم للعمل كمندوب تسوق في إتسوقلي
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
                      foregroundColor: const Color(0xFF15803D),
                      backgroundColor:
                          const Color(0xFF16A34A).withValues(alpha: 0.08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.badge_rounded, size: 19),
                    label: const Text(
                      'تقدم للعمل كمندوب تسوق «إتسوقلي» 🧺',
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

  // ───────────────────────── 2. شاشة قائمة المشتريات واختيار السلع ─────────────────────────
  Widget _buildShoppingListView(ThemeData theme) {
    return StreamBuilder<List<EtsawaqliMarket>>(
      stream: _service.watchActiveMarkets(),
      builder: (context, marketsSnap) {
        final markets = marketsSnap.data ?? EtsawaqliService.defaultMarkets;
        _selectedMarket ??= markets.first;

        return StreamBuilder<List<EtsawaqliProductItem>>(
          stream: _service.watchProducts(),
          builder: (context, productsSnap) {
            final allProducts = productsSnap.data ?? EtsawaqliService.defaultProducts;

            final cartCount = _cartQuantities.values.where((q) => q > 0).length + _customItems.length;
            final subtotal = _calculateItemsSubtotal(allProducts);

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
                          'قائمة المشتريات 🧺',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (cartCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$cartCount صنف بالسلة',
                            style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                  child: ServiceStepHeader(
                    title: 'خطوات طلب «إتسوقلي» (${_formStep + 1} من 3)',
                    accentColor: const Color(0xFF16A34A),
                    activeStep: _formStep,
                    steps: const [
                      'السوق والمشتريات',
                      'بيانات التوصيل',
                      'المراجعة والإرسال',
                    ],
                  ),
                ),

                const Divider(height: 1),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
                    children: [
                      if (_formStep == 0) ...[
                      // 0. شريط ضمان الشفافية والثقة
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFF16A34A).withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.verified_rounded, size: 18, color: Color(0xFF16A34A)),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'أسعار السوق الفعلية يوم الشراء · انتقاء يدوي طازج · الدفع عند الاستلام',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 1. اختيار السوق المستهدف
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.storefront_rounded, size: 20, color: Color(0xFF16A34A)),
                            const SizedBox(width: 8),
                            const Text(
                              'سوق التسوق:',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedMarket?.id ?? markets.first.id,
                                  isExpanded: true,
                                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF16A34A)),
                                  items: markets.map((m) {
                                    return DropdownMenuItem<String>(
                                      value: m.id,
                                      child: Text(
                                        '${m.name} (${m.dayOfWeek})',
                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (id) {
                                    if (id == null) return;
                                    setState(() {
                                      _selectedMarket = markets.firstWhere((m) => m.id == id);
                                    });
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // 2. سلع السوق المقترحة من قائمة منسدلة (التصنيف والبحث داخلها)
                      _buildCatalogDropdownCard(theme, allProducts),

                      const SizedBox(height: 12),

                      // 3. كارت إضافة صنف خاص ليس بالقوائم (أسفل السلع)
                      _buildAddCustomItemCard(theme),

                      const SizedBox(height: 14),

                      // 4. فاتورة المشتريات المنسقة للبنود المختارة والخاصة
                      if (cartCount > 0) ...[
                        _buildLiveInvoiceCard(
                            theme, allProducts, cartCount, subtotal),
                        const SizedBox(height: 12),
                      ],
                      ] else if (_formStep == 1) ...[

                      // 7. بيانات التوصيل الأساسية
                      const Text(
                        'بيانات التوصيل:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: 'اسم صاحب الطلب *',
                          labelStyle: const TextStyle(fontSize: 12.5),
                          prefixIcon: const Icon(Icons.person_outline, size: 20),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'رقم الهاتف للتواصل *',
                          labelStyle: const TextStyle(fontSize: 12.5),
                          prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _addressCtrl,
                        decoration: InputDecoration(
                          labelText: 'عنوان أو مكان التوصيل بالقرية *',
                          hintText: 'مثال: بجوار المسجد، منزل فلان...',
                          labelStyle: const TextStyle(fontSize: 12.5),
                          hintStyle: const TextStyle(fontSize: 11, color: Colors.grey),
                          prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notesCtrl,
                        decoration: InputDecoration(
                          labelText: 'أي ملاحظات خاصة أو تفضيل للجودة (اختياري)',
                          hintText: 'مثال: الطماطم جامدة للسلطة، الموز مستوي...',
                          labelStyle: const TextStyle(fontSize: 12),
                          hintStyle: const TextStyle(fontSize: 11, color: Colors.grey),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      ] else ...[
                        // الخطوة 3: مراجعة الفاتورة وبيانات التوصيل قبل الإرسال
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF16A34A).withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.fact_check_rounded,
                                      color: Color(0xFF16A34A), size: 20),
                                  SizedBox(width: 8),
                                  Text(
                                    'مراجعة بيانات التوصيل والسوق',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF15803D),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 14),
                              Text(
                                'السوق: ${_selectedMarket?.name ?? markets.first.name}',
                                style: const TextStyle(
                                    fontSize: 12.5, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text('العميل: ${_nameCtrl.text.trim()}',
                                  style: const TextStyle(fontSize: 12.5)),
                              const SizedBox(height: 3),
                              Text('الهاتف: ${_phoneCtrl.text.trim()}',
                                  style: const TextStyle(fontSize: 12.5)),
                              const SizedBox(height: 3),
                              Text('العنوان: ${_addressCtrl.text.trim()}',
                                  style: const TextStyle(fontSize: 12.5)),
                              if (_notesCtrl.text.trim().isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text('ملاحظات: ${_notesCtrl.text.trim()}',
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.grey)),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildLiveInvoiceCard(
                            theme, allProducts, cartCount, subtotal),
                      ],

                      const SizedBox(height: 14),

                      ServiceStepNavBar(
                        currentStep: _formStep,
                        totalSteps: 3,
                        accentColor: const Color(0xFF16A34A),
                        submitLabel: 'تأكيد وإرسال طلب التسوق 🧺',
                        submitIcon: Icons.send_rounded,
                        isSubmitting: _isSubmitting,
                        errorMessage: _submitError,
                        onBack: () => setState(() {
                          _submitError = null;
                          _formStep = (_formStep - 1).clamp(0, 2);
                        }),
                        onNext: () {
                          if (_formStep == 0) {
                            if (cartCount <= 0) {
                              setState(() => _submitError =
                                  'يرجى اختيار سلعة واحدة على الأقل أو إضافة صنف خاص قبل الانتقال');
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
                        onSubmit: () => _submitMarketOrder(allProducts),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // كارت إضافة صنف ليس بالقوائم
  Widget _buildAddCustomItemCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.add_task_rounded, size: 18, color: Color(0xFF16A34A)),
              SizedBox(width: 6),
              Text(
                'إضافة صنف خاص ليس بالقوائم (يُعامل كبنود التطبيق):',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Color(0xFF16A34A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: TextField(
                  controller: _customItemNameCtrl,
                  decoration: InputDecoration(
                    hintText: 'اسم الصنف (مثال: نعناع، ملوخية، ليمون...)',
                    hintStyle: const TextStyle(fontSize: 11, color: Colors.grey),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // اختيار الوحدة
              Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.4)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _customItemUnit,
                    items: _units.map((u) {
                      return DropdownMenuItem(
                        value: u,
                        child: Text(u, style: const TextStyle(fontSize: 11)),
                      );
                    }).toList(),
                    onChanged: (u) {
                      if (u != null) setState(() => _customItemUnit = u);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('الكمية:', style: TextStyle(fontSize: 11.5)),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 22),
                onPressed: () {
                  if (_customItemQty > 0.5) {
                    setState(() => _customItemQty -= 0.5);
                  }
                },
              ),
              Text(
                _customItemQty.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline, color: Color(0xFF16A34A), size: 22),
                onPressed: () => setState(() => _customItemQty += 0.5),
              ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _addCustomItemDirectly,
                icon: const Icon(Icons.add, size: 16),
                label: const Text(
                  'إضافة للقائمة ➕',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // عرض الصنف المخصص كبند تماماً مثل بنود التطبيق
  Widget _buildCustomCartItemTile(ThemeData theme, EtsawaqliCartItem item, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFD97706).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.stars_rounded, color: Color(0xFFD97706), size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                ),
                Text(
                  'صنف خاص • ${item.quantity} ${item.unit} (سعر السوق الفعلي)',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, size: 20, color: Colors.grey),
                onPressed: () {
                  if (item.quantity > 0.5) {
                    setState(() {
                      _customItems[index] = EtsawaqliCartItem(
                        productId: item.productId,
                        productName: item.productName,
                        category: item.category,
                        unit: item.unit,
                        quantity: item.quantity - 0.5,
                        unitPrice: item.unitPrice,
                        isCustom: true,
                      );
                    });
                  } else {
                    setState(() => _customItems.removeAt(index));
                  }
                },
              ),
              Text(
                item.quantity.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline, size: 20, color: Color(0xFF16A34A)),
                onPressed: () {
                  setState(() {
                    _customItems[index] = EtsawaqliCartItem(
                      productId: item.productId,
                      productName: item.productName,
                      category: item.category,
                      unit: item.unit,
                      quantity: item.quantity + 0.5,
                      unitPrice: item.unitPrice,
                      isCustom: true,
                    );
                  });
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                onPressed: () => setState(() => _customItems.removeAt(index)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────────────────── 3. شاشة سجل العمليات (منسقة مثل إشتريلي) ─────────────────────────
  Widget _buildOrdersHistoryView(ThemeData theme, String uid) {
    if (uid.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline_rounded, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('يرجى تسجيل الدخول أولاً لعرض سجل العمليات', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () => setState(() => _currentView = 0),
              child: const Text('رجوع للرئيسية', style: TextStyle(fontFamily: 'Cairo')),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // ترويسة سجل العمليات مع زر رجوع وزر تسوق جديد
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
                  'سجل العمليات 📜',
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
                  'تسوق جديد',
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
          child: StreamBuilder<List<EtsawaqliOrder>>(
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
                        const Icon(Icons.receipt_long_outlined, size: 54, color: Colors.grey),
                        const SizedBox(height: 12),
                        const Text(
                          'ليس لديك أي عمليات تسوق سابقة',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'اختر الأصناف والسلع التي ترغب بها ومندوبة القرية ستتسوق لك يوم السوق.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                          onPressed: () => setState(() => _currentView = 1),
                          icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                          label: const Text('ابدأ أول تسوق الآن 🧺', style: TextStyle(fontFamily: 'Cairo')),
                        ),
                      ],
                    ),
                  ),
                );
              }

              // قائمة كروت العمليات الملخصة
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
  Widget _buildOrderSummaryCard(ThemeData theme, EtsawaqliOrder order) {
    final isCompleted = order.status == 'completed';
    final isCancelled = order.status == 'cancelled';
    final isInProgress = order.status == 'shopping' || order.status == 'delivering';

    final Color statusColor = isCompleted
        ? const Color(0xFF16A34A)
        : (isCancelled
            ? Colors.red
            : (isInProgress ? const Color(0xFF2563EB) : const Color(0xFFD97706)));

    final String statusLabel = isCompleted
        ? 'تم التسليم بنجاح ✅'
        : (isCancelled
            ? 'ملغي ❌'
            : (order.status == 'delivering'
                ? 'في الطريق للتوصيل 🚚'
                : (order.status == 'shopping' ? 'جاري التسوق بالسوق 🧺' : 'بانتظار موعد السوق ⏳')));

    final String priceText = order.totalAmount > 0
        ? '${order.totalAmount.toStringAsFixed(0)} ج'
        : 'حسب فاتورة الكاشير 🧾';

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
                        order.invoiceNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                      const Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey),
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
                      const Icon(Icons.payments_outlined, size: 15, color: Color(0xFF16A34A)),
                      const SizedBox(width: 4),
                      Text(
                        priceText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: order.totalAmount > 0 ? const Color(0xFF16A34A) : Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),

              // 3. ملخص الأصناف وتلميح النقر
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${order.marketName} • ${order.items.length} صنف',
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
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.replay_rounded, size: 13, color: Color(0xFF16A34A)),
                              SizedBox(width: 3),
                              Text(
                                'إعادة الشروة 🔄',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF16A34A),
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
                              color: Color(0xFF16A34A),
                            ),
                          ),
                          Icon(Icons.chevron_left_rounded, size: 16, color: Color(0xFF16A34A)),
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

  // ───────────────────────── 4. شيت تفاصيل العملية بالكامل (بدون كود التسليم) ─────────────────────────
  void _showOrderDetailSheet(BuildContext context, ThemeData theme, EtsawaqliOrder order) {
    final isCancelled = order.status == 'cancelled';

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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded, color: Color(0xFF16A34A), size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تفاصيل العملية (${order.invoiceNumber})',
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
                      // مؤشر تتبع المراحل
                      if (!isCancelled) ...[
                        _buildOrderStepper(order),
                        const SizedBox(height: 16),
                      ],

                      // كارت السوق وموعده
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.storefront_rounded, size: 20, color: Color(0xFF16A34A)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${order.marketName} • يوم ${order.marketDay}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // قائمة الأصناف المشتراة
                      const Text(
                        'الأصناف والسلع المطلوبة:',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            for (final item in order.items)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '• ${item.productName} (${item.quantity} ${item.unit})',
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                    Text(
                                      item.totalPrice > 0 ? '${item.totalPrice.toStringAsFixed(0)} ج' : 'سعر السوق',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),

                      // بيانات المندوبة إن وجدت
                      if (order.shopperPhone.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 18,
                                backgroundColor: Color(0xFF16A34A),
                                child: Icon(Icons.person_pin_circle_rounded, color: Colors.white, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'المندوبة: ${order.shopperName.isNotEmpty ? order.shopperName : 'مندوبة القرية'}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                                    ),
                                    Text(order.shopperPhone, style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'اتصال هاتفي',
                                icon: const Icon(Icons.phone_in_talk_rounded, color: Color(0xFF16A34A), size: 20),
                                onPressed: () => launchPhoneCall(order.shopperPhone),
                              ),
                              IconButton(
                                tooltip: 'واتساب',
                                icon: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF16A34A), size: 20),
                                onPressed: () {
                                  final waUrl = egyptianWhatsAppUrl(order.shopperPhone);
                                  if (waUrl != null) launchWhatsAppUrl(waUrl);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 12),

                      // الحساب المالي
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('إجمالي السلع التقديري:', style: TextStyle(fontSize: 11.5)),
                                Text('${order.itemsSubtotal.toStringAsFixed(0)} ج', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('رسوم التسوق:', style: TextStyle(fontSize: 11.5)),
                                Text('${order.serviceFee.toStringAsFixed(0)} ج', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('مصاريف التوصيل:', style: TextStyle(fontSize: 11.5)),
                                Text('${order.deliveryFee.toStringAsFixed(0)} ج', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const Divider(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('الإجمالي المستحق عند الاستلام:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                                Text(
                                  '${order.totalAmount.toStringAsFixed(0)} ج',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF16A34A)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // زر إعادة طلب نفس الشروة بنقرة واحدة
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _reorderPrevious(order);
                        },
                        icon: const Icon(Icons.replay_rounded, size: 19),
                        label: const Text(
                          'إعادة طلب نفس الشروة 🔄',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),

                      const SizedBox(height: 10),

                      // زر طباعة ومشاركة فاتورة كاشير الطلب
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => CommercialReceiptDialog.showEtsawaqliReceipt(
                          context,
                          order: order,
                        ),
                        icon: const Icon(Icons.print_rounded, size: 18, color: Color(0xFF16A34A)),
                        label: const Text(
                          'طباعة ومشاركة فاتورة الكاشير 🖨️',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // زر واتساب الإدارة للشكاوى والتعديلات
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF16A34A),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          final wa = egyptianWhatsAppUrl('01032231330');
                          if (wa != null) {
                            final msg =
                                'السلام عليكم، لدي شكوى أو تعديل على فاتورة إتسوقلي رقم (${order.invoiceNumber})';
                            launchWhatsAppUrl('$wa?text=${Uri.encodeComponent(msg)}');
                          }
                        },
                        icon: const Icon(Icons.support_agent_rounded, size: 18),
                        label: const Text(
                          'شكوى أو تعديل — واتساب الإدارة (01032231330)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),

                      if (!order.isTerminal && order.status != 'cancel_requested') ...[
                        const SizedBox(height: 6),
                        Center(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                            icon: const Icon(Icons.cancel_outlined, size: 16),
                            label: Text(
                              (order.status == 'shopping' || order.status == 'delivering')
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

  Widget _buildOrderStepper(EtsawaqliOrder order) {
    var step = 1;
    if (order.status == 'shopping') step = 2;
    if (order.status == 'delivering') step = 3;
    if (order.status == 'completed') step = 4;

    return OrderProgressStepper(
      nodeRadius: 11,
      dividerWidth: 16,
      fontSize: 9,
      steps: [
        const OrderProgressStep(label: 'استلام الطلب 📝', isDone: true),
        OrderProgressStep(label: 'جاري التسوق 🧺', isDone: step >= 2),
        OrderProgressStep(label: 'في الطريق 🚚', isDone: step >= 3),
        OrderProgressStep(label: 'تم التسليم ✅', isDone: step >= 4),
      ],
    );
  }

  Future<void> _showOrderCreatedConfirmation({
    required String invoiceNumber,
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
                'تم تسجيل طلب التسوق بنجاح!',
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
              'رقم الفاتورة: $invoiceNumber',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF16A34A).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    'كود التسليم السري (احتفظ به)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    claimCode,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                      color: Color(0xFF14532D),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'أعطِ هذا الكود للمندوب فقط عند استلام المشتريات. الكود لا يظهر في الفاتورة المطبوعة.',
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
            child: const Text('حسناً، متابعة الفاتورة'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmCancelOrder(EtsawaqliOrder order) async {
    if (order.status == 'shopping' || order.status == 'delivering') {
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
                'تم توجيه طلبك للمندوب بالفعل. في حال الإلغاء بعد التحرك أو عند الوصول قد تُحتسب رسوم مشوار التوصيل.',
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
        title: const Text('إلغاء طلب التسوق', style: TextStyle(fontFamily: 'Cairo')),
        content: const Text('هل أنت متأكد من رغبتك في إلغاء هذا الطلب؟', style: TextStyle(fontFamily: 'Cairo')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('تراجع')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد الإلغاء', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      await _service.cancelOrder(order.id);
      if (mounted) {
        _messenger.showSnackBar(
          const SnackBar(content: Text('تم إلغاء الطلب بنجاح', style: TextStyle(fontFamily: 'Cairo'))),
        );
      }
    }
  }

  // كارت اختيار السلع من قائمة منسدلة مدمجة (تحتوي على البحث والتصنيف بداخلها)
  Widget _buildCatalogDropdownCard(
      ThemeData theme, List<EtsawaqliProductItem> allProducts) {
    final isDark = theme.brightness == Brightness.dark;
    final picked = _pickedCatalogProduct;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF16A34A).withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.storefront_rounded,
                  color: Color(0xFF16A34A), size: 18),
              SizedBox(width: 6),
              Text(
                'السلع المقترحة من السوق:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF15803D),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => _openProductPickerSheet(allProducts),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: picked != null
                      ? const Color(0xFF16A34A)
                      : Colors.grey.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.list_alt_rounded,
                      color: Color(0xFF16A34A), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      picked == null
                          ? 'اضغط لاختيار صنف (مع البحث والتصنيف بالداخل)...'
                          : '${picked.name} (${picked.estimatedPrice.toStringAsFixed(0)} ج / ${picked.unit})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            picked == null ? FontWeight.w500 : FontWeight.w700,
                        color: picked == null
                            ? Colors.grey[600]
                            : theme.textTheme.bodyMedium?.color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      color: Color(0xFF16A34A), size: 22),
                ],
              ),
            ),
          ),
          if (picked != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('الكمية:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline,
                      color: Colors.red, size: 22),
                  onPressed: () {
                    if (_pickedCatalogQty > 0.5) {
                      setState(() => _pickedCatalogQty -= 0.5);
                    }
                  },
                ),
                Text(
                  '${_pickedCatalogQty.toStringAsFixed(1)} ${picked.unit}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 12.5),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline,
                      color: Color(0xFF16A34A), size: 22),
                  onPressed: () => setState(() => _pickedCatalogQty += 0.5),
                ),
                const Spacer(),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: const Size(0, 36),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    setState(() {
                      _cartQuantities[picked.id] =
                          (_cartQuantities[picked.id] ?? 0.0) +
                              _pickedCatalogQty;
                      _pickedCatalogProduct = null;
                      _pickedCatalogQty = 1.0;
                      _submitError = null;
                    });
                  },
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                  label: const Text(
                    'إضافة للفاتورة',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openProductPickerSheet(
      List<EtsawaqliProductItem> allProducts) async {
    String modalCategory = 'الكل';
    String modalQuery = '';
    final picked = await showModalBottomSheet<EtsawaqliProductItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = allProducts.where((p) {
              final catOk =
                  modalCategory == 'الكل' || p.category == modalCategory;
              final qOk = modalQuery.trim().isEmpty ||
                  p.name.contains(modalQuery.trim()) ||
                  p.category.contains(modalQuery.trim());
              return catOk && qOk;
            }).toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              minChildSize: 0.5,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) => DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          const Icon(Icons.shopping_basket_rounded,
                              color: Color(0xFF16A34A)),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'اختر سلعة من السوق',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        onChanged: (v) => setModalState(() => modalQuery = v),
                        decoration: InputDecoration(
                          hintText: 'ابحث باسم السلعة (طماطم، بطاطس، جبنة...)...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _categories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) {
                          final cat = _categories[idx];
                          final active = modalCategory == cat;
                          return ChoiceChip(
                            label: Text(cat,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: active
                                        ? FontWeight.bold
                                        : FontWeight.normal)),
                            selected: active,
                            selectedColor:
                                const Color(0xFF16A34A).withValues(alpha: 0.16),
                            onSelected: (_) =>
                                setModalState(() => modalCategory = cat),
                          );
                        },
                      ),
                    ),
                    const Divider(height: 16),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text('لا توجد سلع مطابقة للبحث',
                                  style: TextStyle(color: Colors.grey)))
                          : ListView.separated(
                              controller: scrollCtrl,
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (_, idx) {
                                final p = filtered[idx];
                                final inCart = _cartQuantities[p.id] ?? 0.0;
                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: inCart > 0
                                          ? const Color(0xFF16A34A)
                                          : Colors.grey.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xFF16A34A)
                                        .withValues(alpha: 0.12),
                                    child: const Icon(
                                        Icons.shopping_bag_outlined,
                                        color: Color(0xFF16A34A),
                                        size: 18),
                                  ),
                                  title: Text(p.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  subtitle: Text(
                                    '${p.category} • تقريباً ${p.estimatedPrice.toStringAsFixed(0)} ج / ${p.unit}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  trailing: inCart > 0
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF16A34A),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'بالفاتورة (${inCart.toStringAsFixed(1)})',
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold),
                                          ),
                                        )
                                      : const Icon(Icons.add_circle_outline,
                                          color: Color(0xFF16A34A)),
                                  onTap: () => Navigator.pop(ctx, p),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _pickedCatalogProduct = picked;
        _pickedCatalogQty = 1.0;
        _submitError = null;
      });
    }
  }

  // كارت الفاتورة الحية للمشتريات (بنفس تنسيق فواتير ما بعد إتمام الطلب)
  Widget _buildLiveInvoiceCard(
    ThemeData theme,
    List<EtsawaqliProductItem> allProducts,
    int cartCount,
    double subtotal,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    final catalogEntries = _cartQuantities.entries
        .where((e) => e.value > 0)
        .map((e) {
          final prod = allProducts.cast<EtsawaqliProductItem?>().firstWhere(
                (p) => p?.id == e.key,
                orElse: () => null,
              );
          return prod == null ? null : MapEntry(prod, e.value);
        })
        .whereType<MapEntry<EtsawaqliProductItem, double>>()
        .toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cartCount > 0
              ? const Color(0xFF16A34A).withValues(alpha: 0.35)
              : Colors.grey.withValues(alpha: 0.25),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded,
                  color: Color(0xFF16A34A), size: 19),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'فاتورة مشترياتك ($cartCount بند)',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF15803D),
                  ),
                ),
              ),
              if (cartCount > 0)
                Text(
                  '~${subtotal.toStringAsFixed(0)} ج',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF16A34A),
                  ),
                ),
            ],
          ),
          const Divider(height: 16),
          if (catalogEntries.isEmpty && _customItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'لم تُضف أي أصناف للفاتورة بعد — اختر من القائمة المنسدلة أو أضف صنفاً خاصاً بالأعلى.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: Colors.grey[600]),
              ),
            )
          else ...[
            ...catalogEntries.map((entry) {
              final prod = entry.key;
              final qty = entry.value;
              final estTotal = prod.estimatedPrice * qty;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFF16A34A).withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(prod.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12.5)),
                          Text(
                            '${qty.toStringAsFixed(1)} ${prod.unit} × ${prod.estimatedPrice.toStringAsFixed(0)} ج ≈ ${estTotal.toStringAsFixed(0)} ج',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline,
                          color: Colors.red, size: 20),
                      onPressed: () {
                        setState(() {
                          if (qty <= 0.5) {
                            _cartQuantities.remove(prod.id);
                          } else {
                            _cartQuantities[prod.id] = qty - 0.5;
                          }
                        });
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline,
                          color: Color(0xFF16A34A), size: 20),
                      onPressed: () {
                        setState(() => _cartQuantities[prod.id] = qty + 0.5);
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.red, size: 18),
                      onPressed: () {
                        setState(() => _cartQuantities.remove(prod.id));
                      },
                    ),
                  ],
                ),
              );
            }),
            ..._customItems.asMap().entries.map(
                  (e) => _buildCustomCartItemTile(theme, e.value, e.key),
                ),
          ],
        ],
      ),
    );
  }
}
