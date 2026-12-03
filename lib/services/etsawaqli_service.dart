import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/eshterili_model.dart';
import '../models/etsawaqli_model.dart';
import 'agent_application_service.dart';
import 'group_deal_service.dart';
import 'notification_inbox_service.dart';
import 'quick_service_status_service.dart';
import 'remote_push_service.dart';

/// خدمة إدارة أسواق ومشتريات وفواتير «إتسوقلي»
class EtsawaqliService {
  EtsawaqliService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _marketsCol =>
      _firestore.collection('etsawaqli_markets');

  CollectionReference<Map<String, dynamic>> get _productsCol =>
      _firestore.collection('etsawaqli_products');

  CollectionReference<Map<String, dynamic>> get _ordersCol =>
      _firestore.collection('etsawaqli_orders');

  /// توليد كود استلام سري عشوائي من 4 أرقام
  static String generateClaimCode() => GroupDealService.generateClaimCode();

  /// توليد رقم فاتورة كاشير فريد غير متكرر: TS-YYYYMMDD-XXXX
  static String generateInvoiceNumber() {
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final rand = (1000 + Random.secure().nextInt(9000)).toString();
    return 'TS-$y$m$d-$rand';
  }

  // ───────────────────────── الأسواق ─────────────────────────

  /// قائمة الأسواق الافتراضية
  static const List<EtsawaqliMarket> defaultMarkets = [
    EtsawaqliMarket(
      id: 'market_friday_abudshisha',
      name: 'سوق الجمعة (أبودشيشة)',
      dayOfWeek: 'الجمعة',
      village: 'أبودشيشة',
      cutoffTimeText: 'الخميس حتى 10:00 مساءً',
      deliveryTimeText: 'الجمعة من 11:30 ص حتى 2:30 ظهراً',
    ),
    EtsawaqliMarket(
      id: 'market_tuesday_belqas',
      name: 'سوق الثلاثاء (بلقاس)',
      dayOfWeek: 'الثلاثاء',
      village: 'بلقاس',
      cutoffTimeText: 'الإثنين حتى 10:00 مساءً',
      deliveryTimeText: 'الثلاثاء من 12:00 ظهراً حتى 3:00 عصراً',
      serviceFee: 30.0,
      deliveryFee: 20.0,
    ),
    EtsawaqliMarket(
      id: 'market_sunday_maasara',
      name: 'سوق الأحد (المعصرة)',
      dayOfWeek: 'الأحد',
      village: 'المعصرة',
      cutoffTimeText: 'السبت حتى 10:00 مساءً',
      deliveryTimeText: 'الأحد من 12:00 ظهراً حتى 3:00 عصراً',
      serviceFee: 30.0,
      deliveryFee: 20.0,
    ),
    EtsawaqliMarket(
      id: 'market_wednesday_stamoni',
      name: 'سوق الأربعاء (الستاموني)',
      dayOfWeek: 'الأربعاء',
      village: 'الستاموني',
      cutoffTimeText: 'الثلاثاء حتى 10:00 مساءً',
      deliveryTimeText: 'الأربعاء من 12:00 ظهراً حتى 3:00 عصراً',
      serviceFee: 30.0,
      deliveryFee: 20.0,
    ),
  ];

  /// بث الأسواق النشطة مع الدمج الذكي للأسواق الافتراضية وأسواق Firestore
  /// حتى لا تختفي الأسواق الأساسية عند إضافة أو تعديل سوق من لوحة التحكم.
  Stream<List<EtsawaqliMarket>> watchActiveMarkets() {
    return _marketsCol.snapshots().map((snap) {
      final merged = <String, EtsawaqliMarket>{
        for (final m in defaultMarkets) m.id: m,
      };
      for (final d in snap.docs) {
        merged[d.id] = EtsawaqliMarket.fromJson(d.data(), d.id);
      }
      return merged.values.where((m) => m.isActive).toList();
    });
  }

  /// إضافة أو تعديل سوق
  Future<void> upsertMarket(EtsawaqliMarket market) async {
    final docId = market.id.isEmpty ? _marketsCol.doc().id : market.id;
    await _marketsCol.doc(docId).set(market.toJson(), SetOptions(merge: true));
  }

  // ───────────────────────── قائمة السلع وأسعار السوق ─────────────────────────

  /// السلع الشائعة الافتراضية للأسواق الريفية المصرية
  static const List<EtsawaqliProductItem> defaultProducts = [
    // خضروات
    EtsawaqliProductItem(
        id: 'veg_tomato',
        name: 'طماطم بلدي طازة',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 15.0),
    EtsawaqliProductItem(
        id: 'veg_potato',
        name: 'بطاطس تحمير',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 20.0),
    EtsawaqliProductItem(
        id: 'veg_onion',
        name: 'بصل أحمر بلدي',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 18.0),
    EtsawaqliProductItem(
        id: 'veg_cucumber',
        name: 'خيار بلدي صابح',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 16.0),
    EtsawaqliProductItem(
        id: 'veg_pepper',
        name: 'فلفل رومي وشطة',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 22.0),
    EtsawaqliProductItem(
        id: 'veg_eggplant',
        name: 'باذنجان رومي وعروس',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 12.0),
    EtsawaqliProductItem(
        id: 'veg_zucchini',
        name: 'كوسة فلاحي',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 18.0),
    EtsawaqliProductItem(
        id: 'veg_lemon',
        name: 'ليمون بلدي بنزهير',
        category: 'خضروات',
        unit: 'كيلو',
        estimatedPrice: 30.0),
    EtsawaqliProductItem(
        id: 'veg_greens',
        name: 'خضرة مشكلة (شبت وبقدونس وكزبرة)',
        category: 'خضروات',
        unit: 'رابطة',
        estimatedPrice: 5.0),

    // فواكه
    EtsawaqliProductItem(
        id: 'fruit_banana',
        name: 'موز بلدي فاخر',
        category: 'فواكه',
        unit: 'كيلو',
        estimatedPrice: 25.0),
    EtsawaqliProductItem(
        id: 'fruit_orange',
        name: 'برتقال ويوسفي بلدي',
        category: 'فواكه',
        unit: 'كيلو',
        estimatedPrice: 20.0),
    EtsawaqliProductItem(
        id: 'fruit_apple',
        name: 'تفاح مصري سكري',
        category: 'فواكه',
        unit: 'كيلو',
        estimatedPrice: 45.0),
    EtsawaqliProductItem(
        id: 'fruit_strawberry',
        name: 'فراولة بلدي سكري',
        category: 'فواكه',
        unit: 'كيلو',
        estimatedPrice: 35.0),
    EtsawaqliProductItem(
        id: 'fruit_guava',
        name: 'جوافة بناتي',
        category: 'فواكه',
        unit: 'كيلو',
        estimatedPrice: 30.0),

    // لحوم ودواجن
    EtsawaqliProductItem(
        id: 'poultry_white',
        name: 'فراخ بيضاء مذبوحة طازة ومغسولة',
        category: 'دواجن',
        unit: 'كيلو',
        estimatedPrice: 90.0),
    EtsawaqliProductItem(
        id: 'poultry_baladi',
        name: 'فراخ بلدي حشو',
        category: 'دواجن',
        unit: 'كيلو',
        estimatedPrice: 125.0),
    EtsawaqliProductItem(
        id: 'poultry_pane',
        name: 'صدور بانيه بلدي صافي',
        category: 'دواجن',
        unit: 'كيلو',
        estimatedPrice: 210.0),
    EtsawaqliProductItem(
        id: 'meat_beef',
        name: 'لحم بقري بلدي مشكل',
        category: 'لحوم',
        unit: 'كيلو',
        estimatedPrice: 380.0),
    EtsawaqliProductItem(
        id: 'meat_minced',
        name: 'لحم مفروم بلدي',
        category: 'لحوم',
        unit: 'كيلو',
        estimatedPrice: 360.0),

    // أسماك
    EtsawaqliProductItem(
        id: 'fish_tilapia',
        name: 'سمك بلطي نيلي طازة',
        category: 'أسماك',
        unit: 'كيلو',
        estimatedPrice: 85.0),
    EtsawaqliProductItem(
        id: 'fish_mullet',
        name: 'سمك بوري نمرة واحد',
        category: 'أسماك',
        unit: 'كيلو',
        estimatedPrice: 140.0),

    // ألبان وجبن فلاحي
    EtsawaqliProductItem(
        id: 'dairy_cottage',
        name: 'جبن قريش فلاحي أصلي',
        category: 'ألبان وجبن',
        unit: 'كيلو',
        estimatedPrice: 80.0),
    EtsawaqliProductItem(
        id: 'dairy_butter',
        name: 'زبدة بلدي جاموسي فلاحي',
        category: 'ألبان وجبن',
        unit: 'كيلو',
        estimatedPrice: 240.0),
    EtsawaqliProductItem(
        id: 'dairy_eggs',
        name: 'بيض بلدي طازج',
        category: 'ألبان وجبن',
        unit: 'كرتونة',
        estimatedPrice: 165.0),
  ];

  /// بث السلع المتاحة مصنفة — يدمج القائمة الافتراضية مع أصناف Firestore
  /// بحيث لا تُلغى القائمة الأساسية أبداً عند إضافة صنف جديد من لوحة التحكم.
  Stream<List<EtsawaqliProductItem>> watchProducts({String? category}) {
    return _productsCol.snapshots().map((snap) {
      final merged = <String, EtsawaqliProductItem>{
        for (final p in defaultProducts) p.id: p,
      };
      for (final d in snap.docs) {
        merged[d.id] = EtsawaqliProductItem.fromJson(d.data(), d.id);
      }
      final items = merged.values.where((p) => p.isAvailable).toList();
      if (category != null && category.isNotEmpty && category != 'الكل') {
        return items.where((p) => p.category == category).toList();
      }
      return items;
    });
  }

  /// بث جميع السلع للأدمن (بما فيها غير المتاحة لتعديلها أو تفعيلها)
  Stream<List<EtsawaqliProductItem>> watchAllProductsForAdmin() {
    return _productsCol.snapshots().map((snap) {
      final merged = <String, EtsawaqliProductItem>{
        for (final p in defaultProducts) p.id: p,
      };
      for (final d in snap.docs) {
        merged[d.id] = EtsawaqliProductItem.fromJson(d.data(), d.id);
      }
      return merged.values.toList();
    });
  }

  /// تحديث سعر سلعة أو إضافتها (للأدمن)
  Future<void> upsertProduct(EtsawaqliProductItem item) async {
    final docId = item.id.isEmpty ? _productsCol.doc().id : item.id;
    await _productsCol.doc(docId).set(item.toJson(), SetOptions(merge: true));
  }

  /// حذف سلعة
  Future<void> deleteProduct(String productId) async {
    await _productsCol.doc(productId).delete();
  }

  // ───────────────────────── طلبات وفواتير التسوق ─────────────────────────

  /// إنشاء فاتورة اشتراك وتسوق جديدة
  Future<String> createOrder({
    required String userId,
    required String userName,
    required String userPhone,
    required String marketId,
    required String marketName,
    required String marketDay,
    required List<EtsawaqliCartItem> items,
    required double itemsSubtotal,
    required double serviceFee,
    required double deliveryFee,
    required String deliveryAddress,
    bool isRecurringWeekly = false,
    String notes = '',
  }) async {
    await QuickServiceStatusService(firestore: _firestore)
        .ensureEnabled(QuickServiceKeys.etsawaqli);
    final docRef = _ordersCol.doc();
    final invoiceNumber = generateInvoiceNumber();
    final claimCode = generateClaimCode();

    final order = EtsawaqliOrder(
      id: docRef.id,
      invoiceNumber: invoiceNumber,
      userId: userId,
      userName: userName,
      userPhone: userPhone,
      marketId: marketId,
      marketName: marketName,
      marketDay: marketDay,
      items: items,
      itemsSubtotal: itemsSubtotal,
      serviceFee: serviceFee,
      deliveryFee: deliveryFee,
      totalAmount: itemsSubtotal + serviceFee + deliveryFee,
      claimCode: claimCode,
      deliveryAddress: deliveryAddress.trim(),
      isRecurringWeekly: isRecurringWeekly,
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );

    await docRef.set(order.toJson());
    unawaited(RemotePushService.notifyAdmins('etsawaqli_orders'));
    return docRef.id;
  }

  static const int maxCodeAttempts = 5;

  /// بث المناديب المسجلين مرتبين: المتفرغ أولاً ثم الأقل في طلبات إتسوقلي النشطة
  Stream<List<EshteriliAgentOption>> watchAvailableAgents() {
    return _firestore
        .collection('users')
        .snapshots()
        .map((snap) {
      final list = snap.docs.where((doc) {
        final d = doc.data();
        if (d['isActive'] == false || d['isAdminPaused'] == true) return false;
        final role = (d['role'] as String?) ?? '';
        final roles = (d['roles'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [];
        return role == 'delivery_agent' || roles.contains('delivery_agent');
      }).map((doc) {
        final d = doc.data();
        return EshteriliAgentOption.fromUserDoc(
          d,
          doc.id,
          activeOrdersCount: (d['activeEtsawaqliCount'] as num?)?.toInt() ?? 0,
        );
      }).toList();

      list.sort((a, b) {
        if (a.isAvailable != b.isAvailable) {
          return a.isAvailable ? -1 : 1;
        }
        return a.activeOrdersCount.compareTo(b.activeOrdersCount);
      });
      return list;
    });
  }

  /// ربط طلب إتسوقلي بمندوب محدد ذرياً عبر Transaction لمنع تداخل الطلبات
  Future<void> assignAgentAtomically({
    required String orderId,
    required String agentId,
    required String agentName,
    required String agentPhone,
    String nextStatus = 'shopping',
  }) async {
    final orderRef = _ordersCol.doc(orderId);
    late String invoiceNumber;
    late String customerUid;
    late String customerName;

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) throw StateError('الفاتورة غير موجودة');
      final data = snap.data()!;
      final status = (data['status'] as String?) ?? 'pending';
      if (status == 'completed' ||
          status == 'cancelled' ||
          status == 'cancelled_on_arrival' ||
          data['financialLocked'] == true) {
        throw StateError('لا يمكن توجيه طلب منتهٍ أو مقفل محاسبياً');
      }

      invoiceNumber = (data['invoiceNumber'] as String?) ?? orderId;
      customerUid = (data['userId'] as String?) ?? '';
      customerName = (data['userName'] as String?) ?? '';
      final oldAgentId = (data['assignedAgentId'] as String?) ?? '';

      DocumentSnapshot<Map<String, dynamic>>? oldAgentSnap;
      DocumentSnapshot<Map<String, dynamic>>? newAgentSnap;
      if (oldAgentId.isNotEmpty && oldAgentId != agentId) {
        oldAgentSnap =
            await tx.get(_firestore.collection('users').doc(oldAgentId));
      }
      if (agentId.isNotEmpty && oldAgentId != agentId) {
        newAgentSnap =
            await tx.get(_firestore.collection('users').doc(agentId));
      }

      tx.update(orderRef, {
        'assignedAgentId': agentId,
        'shopperName': agentName.trim(),
        'shopperPhone': agentPhone.trim(),
        'status': nextStatus,
      });

      if (oldAgentSnap != null) {
        final cnt =
            (oldAgentSnap.data()?['activeEtsawaqliCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(oldAgentId),
          {'activeEtsawaqliCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
      if (newAgentSnap != null) {
        final cnt =
            (newAgentSnap.data()?['activeEtsawaqliCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(agentId),
          {'activeEtsawaqliCount': cnt + 1},
          SetOptions(merge: true),
        );
      }
    });

    if (agentId.isNotEmpty) {
      _notifyUser(
        userId: agentId,
        title: 'طلب إتسوقلي جديد مُوجَّه إليك 🧺',
        body: 'تم تكليفك بمتابعة الفاتورة ($invoiceNumber) للعميل $customerName.',
        kind: 'etsawaqli_assigned',
      );
    }
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'تم توجيه طلبك لمندوب السوق 🧺',
        body:
            'المندوب $agentName يتولى تجهيز طلبك ($invoiceNumber). احتفظ بكود التسليم عند الاستلام.',
        kind: 'etsawaqli_assigned',
      );
    }
  }

  /// تحديث حالة الطلب (مقفل بعد الإتمام)
  Future<void> updateOrderStatus(String orderId, String newStatus,
      {String shopperName = '', String shopperPhone = ''}) async {
    final snap = await _ordersCol.doc(orderId).get();
    if (!snap.exists) return;
    final data = snap.data()!;
    if (data['financialLocked'] == true || data['status'] == 'completed') {
      throw StateError('الطلب مقفل محاسبياً بعد الإتمام');
    }
    final updateData = <String, dynamic>{'status': newStatus};
    if (shopperName.isNotEmpty) updateData['shopperName'] = shopperName;
    if (shopperPhone.isNotEmpty) updateData['shopperPhone'] = shopperPhone;
    await _ordersCol.doc(orderId).update(updateData);
  }

  Future<void> markArrivedAtCustomer(String orderId) async {
    await _ordersCol.doc(orderId).update({
      'arrivedAtCustomer': true,
      'arrivedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> requestLateCancel(String orderId,
      {required String reason}) async {
    final docRef = _ordersCol.doc(orderId);
    final snap = await docRef.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final invoiceNumber = (data['invoiceNumber'] as String?) ?? orderId;
    final userName = (data['userName'] as String?) ?? 'عميل';
    final agentId = (data['assignedAgentId'] as String?) ?? '';

    await docRef.update({
      'status': 'cancel_requested',
      'cancellationReason': reason.trim(),
    });

    unawaited(RemotePushService.notifyAdmins('etsawaqli_orders'));
    if (agentId.isNotEmpty) {
      _notifyUser(
        userId: agentId,
        title: 'طلب إلغاء متأخر (إتسوقلي) ⚠️',
        body:
            'طلب العميل $userName إلغاء الفاتورة ($invoiceNumber). السبب: $reason',
        kind: 'etsawaqli_cancel_request',
      );
    }
  }

  Future<void> markCancelledOnArrival({
    required String orderId,
    required String reason,
    double deliveryCompensationFee = 15.0,
  }) async {
    final orderRef = _ordersCol.doc(orderId);
    late String invoiceNumber;
    late String customerUid;
    late String customerName;
    late String agentId;

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) return;
      final data = snap.data()!;
      final status = (data['status'] as String?) ?? 'pending';
      if (status == 'completed' ||
          status == 'cancelled' ||
          status == 'cancelled_on_arrival') {
        return;
      }

      invoiceNumber = (data['invoiceNumber'] as String?) ?? orderId;
      customerUid = (data['userId'] as String?) ?? '';
      customerName = (data['userName'] as String?) ?? '';
      agentId = (data['assignedAgentId'] as String?) ?? '';
      final currentDeliv = (data['deliveryFee'] as num?)?.toDouble() ?? 0.0;
      final compFee = currentDeliv > 0 ? currentDeliv : deliveryCompensationFee;

      DocumentSnapshot<Map<String, dynamic>>? agentSnap;
      DocumentSnapshot<Map<String, dynamic>>? custSnap;
      if (agentId.isNotEmpty) {
        agentSnap = await tx.get(_firestore.collection('users').doc(agentId));
      }
      if (customerUid.isNotEmpty) {
        custSnap =
            await tx.get(_firestore.collection('users').doc(customerUid));
      }

      tx.update(orderRef, {
        'status': 'cancelled_on_arrival',
        'cancellationReason': reason.trim(),
        'itemsSubtotal': 0.0,
        'serviceFee': 0.0,
        'deliveryFee': compFee,
        'totalAmount': compFee,
        'financialLocked': true,
      });

      if (agentSnap != null) {
        final cnt =
            (agentSnap.data()?['activeEtsawaqliCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(agentId),
          {'activeEtsawaqliCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
      if (custSnap != null) {
        final lateCnt =
            (custSnap.data()?['etsawaqliLateCancelCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(customerUid),
          {'etsawaqliLateCancelCount': lateCnt + 1},
          SetOptions(merge: true),
        );
      }
    });

    final body =
        'تم توثيق إلغاء الطلب ($invoiceNumber) للعميل ($customerName) عند الوصول. السبب: $reason';
    unawaited(RemotePushService.notifyAdmins('etsawaqli_orders'));
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'توثيق إلغاء الطلب عند الوصول ⚠️',
        body: body,
        kind: 'etsawaqli_cancelled_arrival',
      );
    }
    if (agentId.isNotEmpty) {
      _notifyUser(
        userId: agentId,
        title: 'تم حفظ حق المشوار ($invoiceNumber)',
        body: body,
        kind: 'etsawaqli_cancelled_arrival',
      );
    }
  }

  /// تأكيد تسليم فاتورة المشتريات للعميل بمطابقة كود الاستلام ذرياً
  /// مع إرسال الإشعار الموحد للثلاثة: «تم تسليم الطلب (<رقم الفاتورة>) للعميل (<اسم العميل>)»
  Future<bool> verifyAndDeliverOrder({
    required String orderId,
    required String inputCode,
    required String shopperUid,
  }) async {
    final docRef = _ordersCol.doc(orderId);
    bool verified = false;
    String invoiceNumber = '';
    String customerUid = '';
    String customerName = '';
    String assignedAgentId = '';

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) return;

      final data = snap.data()!;
      final status = (data['status'] as String?) ?? 'pending';
      if (status == 'completed' ||
          status == 'cancelled' ||
          status == 'cancelled_on_arrival') {
        return;
      }

      final attempts = (data['failedCodeAttempts'] as num?)?.toInt() ?? 0;
      if (attempts >= maxCodeAttempts) {
        throw StateError(
          'تم إيقاف التحقق مؤقتاً لتجاوز الحد الأقصى لمحاولات الكود الخاطئة ($maxCodeAttempts).',
        );
      }

      final realCode = (data['claimCode'] as String?) ?? '';
      if (realCode.trim() != inputCode.trim()) {
        tx.update(docRef, {'failedCodeAttempts': attempts + 1});
        verified = false;
        return;
      }

      invoiceNumber = (data['invoiceNumber'] as String?) ?? orderId;
      customerUid = (data['userId'] as String?) ?? '';
      customerName = (data['userName'] as String?) ?? '';
      assignedAgentId = (data['assignedAgentId'] as String?) ?? '';

      DocumentSnapshot<Map<String, dynamic>>? agentSnap;
      if (assignedAgentId.isNotEmpty) {
        agentSnap =
            await tx.get(_firestore.collection('users').doc(assignedAgentId));
      }

      tx.update(docRef, {
        'status': 'completed',
        'deliveredAt': FieldValue.serverTimestamp(),
        'deliveredBy': shopperUid,
        'financialLocked': true,
      });

      if (agentSnap != null) {
        final cnt =
            (agentSnap.data()?['activeEtsawaqliCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(assignedAgentId),
          {'activeEtsawaqliCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }

      verified = true;
    });

    if (!verified) return false;

    final completionMsg =
        'تم تسليم الطلب ($invoiceNumber) للعميل ($customerName)';
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'تم تسليم طلبك بنجاح ✅',
        body: completionMsg,
        kind: 'etsawaqli_completed',
      );
    }
    final targetAgent = assignedAgentId.isNotEmpty ? assignedAgentId : shopperUid;
    if (targetAgent.isNotEmpty) {
      _notifyUser(
        userId: targetAgent,
        title: 'تم تأكيد تسليم الفاتورة ✅',
        body: completionMsg,
        kind: 'etsawaqli_completed',
      );
    }
    unawaited(_notifyAdminsOrderCompleted(orderId, completionMsg));
    return true;
  }

  void _notifyUser({
    required String userId,
    required String title,
    required String body,
    required String kind,
  }) {
    try {
      unawaited(
        NotificationInboxService.instance.push(
          userId: userId,
          title: title,
          body: body,
          route: '/etsawaqli',
          kind: kind,
        ),
      );
      unawaited(
        AgentApplicationService.pushToUserDevice(
          firestore: _firestore,
          userId: userId,
          title: title,
          body: body,
          collection: 'etsawaqli_orders',
        ),
      );
    } catch (_) {}
  }

  Future<void> _notifyAdminsOrderCompleted(
      String orderId, String completionMsg) async {
    try {
      final adminsSnap = await _firestore
          .collection('users')
          .where('role', whereIn: ['admin', 'assistant_admin', 'commercial_admin'])
          .get();
      for (final doc in adminsSnap.docs) {
        _notifyUser(
          userId: doc.id,
          title: 'إتمام طلب إتسوقلي ✅',
          body: completionMsg,
          kind: 'etsawaqli_completed',
        );
      }
      unawaited(RemotePushService.notifyAdmins('etsawaqli_orders'));
    } catch (_) {}
  }

  /// إلغاء الطلب قبل تحرك المندوب
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {
    final orderRef = _ordersCol.doc(orderId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) return;
      final data = snap.data()!;
      final status = (data['status'] as String?) ?? 'pending';
      if (status == 'completed' ||
          status == 'cancelled' ||
          status == 'cancelled_on_arrival') {
        return;
      }
      final agentId = (data['assignedAgentId'] as String?) ?? '';
      DocumentSnapshot<Map<String, dynamic>>? agentSnap;
      if (agentId.isNotEmpty) {
        agentSnap = await tx.get(_firestore.collection('users').doc(agentId));
      }
      tx.update(orderRef, {
        'status': 'cancelled',
        if (reason.trim().isNotEmpty) 'cancellationReason': reason.trim(),
      });
      if (agentSnap != null) {
        final cnt =
            (agentSnap.data()?['activeEtsawaqliCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(agentId),
          {'activeEtsawaqliCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
    });
  }

  /// متابعة فواتير وتاريخ اشتراكات المستخدم الحالي
  Stream<List<EtsawaqliOrder>> watchMyOrders(String userId) {
    return _ordersCol
        .where('userId', isEqualTo: userId)
        .limit(30)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => EtsawaqliOrder.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// متابعة كل فواتير التسوق للوحة الإدارة والمندوبات
  Stream<List<EtsawaqliOrder>> watchAllOrders() {
    return _ordersCol.limit(60).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => EtsawaqliOrder.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }
}
