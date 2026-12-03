import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/eshterili_model.dart';
import 'agent_application_service.dart';
import 'group_deal_service.dart';
import 'notification_inbox_service.dart';
import 'quick_service_status_service.dart';
import 'remote_push_service.dart';

/// خدمة إدارة طلبات ومحاسبة وفئات ومناديب «إشتريلي»
class EshteriliService {
  EshteriliService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _ordersCol =>
      _firestore.collection('eshterili_orders');

  CollectionReference<Map<String, dynamic>> get _categoriesCol =>
      _firestore.collection('eshterili_categories');

  static const int maxCodeAttempts = 5;

  /// الفئات الافتراضية لطلبات «إشتريلي» قبل تعديلها من لوحة التحكم
  static const List<String> defaultCategoryNames = [
    'أدوية وصيدلية',
    'بقالة وسوبر ماركت',
    'مخبوزات وفطائر',
    'خضار وفواكه',
    'لحوم ودواجن',
    'مستلزمات منزلية',
    'أخرى',
  ];

  static List<EshteriliCategory> get defaultCategories => [
        for (int i = 0; i < defaultCategoryNames.length; i++)
          EshteriliCategory(
            id: 'default_$i',
            name: defaultCategoryNames[i],
            sortOrder: i,
          ),
      ];

  /// توليد كود استلام سري عشوائي من 4 أرقام
  static String generateClaimCode() => GroupDealService.generateClaimCode();

  /// توليد رقم طلب/فاتورة فريد غير متكرر: ESH-YYYYMMDD-XXXX
  static String generateOrderNumber() {
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final rand = (1000 + Random.secure().nextInt(9000)).toString();
    return 'ESH-$y$m$d-$rand';
  }

  /// بناء النص المنسق من قائمة البنود المنظمة
  static String formatItemsDescription(List<EshteriliOrderItem> items) {
    return items.map((e) => '• ${e.formattedLine}').join('\n');
  }

  // ─────────────────────── إدارة فئات الطلبات من لوحة التحكم ───────────────────────

  Stream<List<EshteriliCategory>> watchCategories() {
    return _categoriesCol.snapshots().map((snap) {
      if (snap.docs.isEmpty) return defaultCategories;
      final list = snap.docs
          .map((d) => EshteriliCategory.fromJson(d.data(), d.id))
          .where((c) => c.name.isNotEmpty && c.isActive)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return list.isEmpty ? defaultCategories : list;
    });
  }

  Future<void> addCategory(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final snap = await _categoriesCol.get();
    await _categoriesCol.add({
      'name': clean,
      'sortOrder': snap.docs.length,
      'isActive': true,
    });
  }

  Future<void> updateCategory(String id, String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (id.startsWith('default_')) {
      await _categoriesCol.add({'name': clean, 'sortOrder': 0, 'isActive': true});
      return;
    }
    await _categoriesCol.doc(id).update({'name': clean});
  }

  Future<void> deleteCategory(String id) async {
    if (id.startsWith('default_')) return;
    await _categoriesCol.doc(id).delete();
  }

  // ─────────────────────── إنشاء الطلب ───────────────────────

  /// إنشاء طلب شراء جديد من المستخدم (يذهب للإدارة لتوجيهه للمندوب المتفرغ)
  Future<String> createOrder({
    required String userId,
    required String userName,
    required String userPhone,
    List<EshteriliOrderItem> items = const [],
    required String itemsDescription,
    required double estimatedBudget,
    required String storeOrArea,
    required String deliveryAddress,
    String imageUrl = '',
    List<String> imageUrls = const [],
    String notes = '',
  }) async {
    await QuickServiceStatusService(firestore: _firestore)
        .ensureEnabled(QuickServiceKeys.eshterili);
    final docRef = _ordersCol.doc();
    final claimCode = generateClaimCode();
    final orderNumber = generateOrderNumber();
    final finalDescription = itemsDescription.trim().isNotEmpty
        ? itemsDescription.trim()
        : formatItemsDescription(items);

    final order = EshteriliOrder(
      id: docRef.id,
      orderNumber: orderNumber,
      userId: userId,
      userName: userName,
      userPhone: userPhone,
      items: items,
      itemsDescription: finalDescription,
      estimatedBudget: estimatedBudget,
      storeOrArea: storeOrArea.trim(),
      deliveryAddress: deliveryAddress.trim(),
      status: EshteriliStatus.pendingPricing,
      claimCode: claimCode,
      imageUrl: imageUrl.trim(),
      imageUrls: imageUrls,
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );

    await docRef.set(order.toJson());
    unawaited(RemotePushService.notifyAdmins('eshterili_orders'));
    return docRef.id;
  }

  /// إرفاق صورة فاتورة الشراء الورقية الصادرة من المحل (بواسطة المندوب)
  Future<void> attachReceiptImage(String orderId, String receiptImageUrl) async {
    await _ordersCol.doc(orderId).update({
      'receiptImageUrl': receiptImageUrl.trim(),
    });
  }

  // ─────────────────────── منظومة المناديب المتفرغين والتعيين الذري ───────────────────────

  /// بث المناديب المسجلين مرتبين تلقائياً: المتفرغ المتواجد أولاً ثم الأقل في الطلبات النشطة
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
          activeOrdersCount: (d['activeEshteriliCount'] as num?)?.toInt() ?? 0,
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

  /// ربط الطلب بمندوب محدد ذرياً عبر Transaction لمنع تداخل الطلبات أو الأخطاء المحاسبية
  Future<void> assignAgentAtomically({
    required String orderId,
    required String agentId,
    required String agentName,
    required String agentPhone,
    double? deliveryFee,
    double? serviceFee,
  }) async {
    final orderRef = _ordersCol.doc(orderId);
    late String orderNumber;
    late String customerUid;
    late String customerName;

    await _firestore.runTransaction((tx) async {
      final orderSnap = await tx.get(orderRef);
      if (!orderSnap.exists) {
        throw StateError('الطلب غير موجود');
      }
      final data = orderSnap.data()!;
      final status = EshteriliStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal) {
        throw StateError('لا يمكن توجيه طلب مكتمل أو ملغى');
      }
      if (data['financialLocked'] == true) {
        throw StateError('الطلب مقفل محاسبياً ولا يقبل التعديل');
      }

      orderNumber = (data['orderNumber'] as String?) ?? orderId;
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

      final itemCost = (data['itemCost'] as num?)?.toDouble() ?? 0.0;
      final nextServiceFee =
          serviceFee ?? ((data['serviceFee'] as num?)?.toDouble() ?? 0.0);
      final nextDeliveryFee =
          deliveryFee ?? ((data['deliveryFee'] as num?)?.toDouble() ?? 0.0);

      tx.update(orderRef, {
        'assignedAgentId': agentId,
        'assignedAgentName': agentName.trim(),
        'assignedAgentPhone': agentPhone.trim(),
        'serviceFee': nextServiceFee,
        'deliveryFee': nextDeliveryFee,
        'totalAmount': itemCost + nextServiceFee + nextDeliveryFee,
        'status': EshteriliStatus.inProgress.code,
      });

      if (oldAgentSnap != null) {
        final oldCnt =
            (oldAgentSnap.data()?['activeEshteriliCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(oldAgentId),
          {'activeEshteriliCount': (oldCnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
      if (newAgentSnap != null) {
        final newCnt =
            (newAgentSnap.data()?['activeEshteriliCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(agentId),
          {'activeEshteriliCount': newCnt + 1},
          SetOptions(merge: true),
        );
      }
    });

    // إشعار المندوب المعيَّن والعميل
    if (agentId.isNotEmpty) {
      _notifyUser(
        userId: agentId,
        title: 'طلب إشتريلي جديد مُوجَّه إليك 🛵',
        body: 'تم تكليفك بالطلب ($orderNumber) للعميل $customerName.',
        kind: 'eshterili_assigned',
      );
    }
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'تم توجيه طلبك لمندوب القرية 🛵',
        body:
            'المندوب $agentName في طريقه لتنفيذ طلبك ($orderNumber). احتفظ بكود التسليم عند الاستلام.',
        kind: 'eshterili_assigned',
      );
    }
  }

  /// تسعير الطلب من قبل الإدارة أو المندوب (مقفل بعد الإتمام)
  Future<void> priceOrder({
    required String orderId,
    required double itemCost,
    required double serviceFee,
    required double deliveryFee,
    String assignedAgentId = '',
    String assignedAgentName = '',
    String assignedAgentPhone = '',
    String notes = '',
  }) async {
    final snap = await _ordersCol.doc(orderId).get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final currentStatus = EshteriliStatusX.fromCode(data['status'] as String?);
    if (data['financialLocked'] == true || currentStatus.isTerminal) {
      throw StateError('لا يمكن تعديل أسعار طلب مقفل أو منتهٍ محاسبياً');
    }

    final nextStatus = currentStatus == EshteriliStatus.inProgress
        ? EshteriliStatus.inProgress
        : EshteriliStatus.pricedWaitingApproval;

    final updateData = <String, dynamic>{
      'itemCost': itemCost,
      'serviceFee': serviceFee,
      'deliveryFee': deliveryFee,
      'totalAmount': itemCost + serviceFee + deliveryFee,
      'status': nextStatus.code,
    };
    if (assignedAgentId.isNotEmpty) updateData['assignedAgentId'] = assignedAgentId;
    if (assignedAgentName.isNotEmpty) {
      updateData['assignedAgentName'] = assignedAgentName;
    }
    if (assignedAgentPhone.isNotEmpty) {
      updateData['assignedAgentPhone'] = assignedAgentPhone;
    }
    if (notes.isNotEmpty) updateData['notes'] = notes;

    await _ordersCol.doc(orderId).update(updateData);
  }

  /// موافقة المستخدم على التسعير وبدء التنفيذ
  Future<void> approvePricedOrder(String orderId) async {
    await _ordersCol.doc(orderId).update({
      'status': EshteriliStatus.inProgress.code,
    });
  }

  /// توثيق وصول المندوب إلى موقع العميل قبل التسليم أو الإلغاء عند الوصول
  Future<void> markArrivedAtCustomer(String orderId) async {
    await _ordersCol.doc(orderId).update({
      'arrivedAtCustomer': true,
      'arrivedAt': FieldValue.serverTimestamp(),
    });
  }

  /// إلغاء الطلب قبل تحرك المندوب
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {
    final orderRef = _ordersCol.doc(orderId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) return;
      final data = snap.data()!;
      final status = EshteriliStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal) return;

      final agentId = (data['assignedAgentId'] as String?) ?? '';
      DocumentSnapshot<Map<String, dynamic>>? agentSnap;
      if (agentId.isNotEmpty) {
        agentSnap = await tx.get(_firestore.collection('users').doc(agentId));
      }
      tx.update(orderRef, {
        'status': EshteriliStatus.cancelled.code,
        if (reason.trim().isNotEmpty) 'cancellationReason': reason.trim(),
      });
      if (agentSnap != null) {
        final cnt =
            (agentSnap.data()?['activeEshteriliCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(agentId),
          {'activeEshteriliCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
    });
  }

  /// طلب إلغاء متأخر من العميل بعد تحرك المندوب (يمنع الإلغاء الصامت المجاني)
  Future<void> requestLateCancel(String orderId, {required String reason}) async {
    final docRef = _ordersCol.doc(orderId);
    final snap = await docRef.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final orderNumber = (data['orderNumber'] as String?) ?? orderId;
    final userName = (data['userName'] as String?) ?? 'عميل';
    final agentId = (data['assignedAgentId'] as String?) ?? '';

    await docRef.update({
      'status': EshteriliStatus.cancelRequested.code,
      'cancellationReason': reason.trim(),
    });

    unawaited(RemotePushService.notifyAdmins('eshterili_orders'));
    if (agentId.isNotEmpty) {
      _notifyUser(
        userId: agentId,
        title: 'طلب إلغاء متأخر ⚠️',
        body:
            'طلب العميل $userName إلغاء الطلب ($orderNumber) بعد التحرك. السبب: $reason',
        kind: 'eshterili_cancel_request',
      );
    }
  }

  /// توثيق إلغاء الطلب عند وصول المندوب: يحفظ رسوم المشوار للمندوب ويسجل عدّاد الحماية
  Future<void> markCancelledOnArrival({
    required String orderId,
    required String reason,
    double deliveryCompensationFee = 15.0,
  }) async {
    final orderRef = _ordersCol.doc(orderId);
    late String orderNumber;
    late String customerUid;
    late String customerName;
    late String agentId;

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) return;
      final data = snap.data()!;
      final status = EshteriliStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal) return;

      orderNumber = (data['orderNumber'] as String?) ?? orderId;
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
        'status': EshteriliStatus.cancelledOnArrival.code,
        'cancellationReason': reason.trim(),
        'itemCost': 0.0,
        'serviceFee': 0.0,
        'deliveryFee': compFee,
        'totalAmount': compFee,
        'financialLocked': true,
      });

      if (agentSnap != null) {
        final cnt =
            (agentSnap.data()?['activeEshteriliCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(agentId),
          {'activeEshteriliCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
      if (custSnap != null) {
        final lateCnt =
            (custSnap.data()?['eshteriliLateCancelCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(customerUid),
          {'eshteriliLateCancelCount': lateCnt + 1},
          SetOptions(merge: true),
        );
      }
    });

    final body =
        'تم توثيق إلغاء الطلب ($orderNumber) للعميل ($customerName) عند الوصول. السبب: $reason';
    unawaited(RemotePushService.notifyAdmins('eshterili_orders'));
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'توثيق إلغاء الطلب عند الوصول ⚠️',
        body: body,
        kind: 'eshterili_cancelled_arrival',
      );
    }
    if (agentId.isNotEmpty) {
      _notifyUser(
        userId: agentId,
        title: 'تم حفظ حق المشوار للطلب ($orderNumber)',
        body: body,
        kind: 'eshterili_cancelled_arrival',
      );
    }
  }

  /// تأكيد التسليم للعميل بمطابقة كود الاستلام من جهاز المندوب ذرياً
  /// مع إرسال الإشعار الموحد للعميل والمندوب والإدارة:
  /// «تم تسليم الطلب (<رقم الطلب>) للعميل (<اسم العميل>)»
  Future<bool> verifyAndDeliverOrder({
    required String orderId,
    required String inputCode,
    required String agentUid,
  }) async {
    final docRef = _ordersCol.doc(orderId);
    bool verified = false;
    String orderNumber = '';
    String customerUid = '';
    String customerName = '';
    String assignedAgentId = '';

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) return;

      final data = snap.data()!;
      final status = EshteriliStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal) return;

      final attempts = (data['failedCodeAttempts'] as num?)?.toInt() ?? 0;
      if (attempts >= maxCodeAttempts) {
        throw StateError(
          'تم إيقاف التحقق مؤقتاً لتجاوز الحد الأقصى لمحاولات الكود الخاطئة ($maxCodeAttempts). يرجى مراجعة الإدارة.',
        );
      }

      final realCode = (data['claimCode'] as String?) ?? '';
      if (realCode.trim() != inputCode.trim()) {
        tx.update(docRef, {'failedCodeAttempts': attempts + 1});
        verified = false;
        return;
      }

      orderNumber = (data['orderNumber'] as String?) ?? orderId;
      customerUid = (data['userId'] as String?) ?? '';
      customerName = (data['userName'] as String?) ?? '';
      assignedAgentId = (data['assignedAgentId'] as String?) ?? '';

      DocumentSnapshot<Map<String, dynamic>>? agentSnap;
      if (assignedAgentId.isNotEmpty) {
        agentSnap =
            await tx.get(_firestore.collection('users').doc(assignedAgentId));
      }

      tx.update(docRef, {
        'status': EshteriliStatus.completed.code,
        'deliveredAt': FieldValue.serverTimestamp(),
        'deliveredBy': agentUid,
        'financialLocked': true,
      });

      if (agentSnap != null) {
        final cnt =
            (agentSnap.data()?['activeEshteriliCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(assignedAgentId),
          {'activeEshteriliCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }

      verified = true;
    });

    if (!verified) return false;

    final completionMsg =
        'تم تسليم الطلب ($orderNumber) للعميل ($customerName)';

    // 1) إشعار العميل
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'تم تسليم طلبك بنجاح ✅',
        body: completionMsg,
        kind: 'eshterili_completed',
      );
    }

    // 2) إشعار المندوب
    final targetAgent = assignedAgentId.isNotEmpty ? assignedAgentId : agentUid;
    if (targetAgent.isNotEmpty) {
      _notifyUser(
        userId: targetAgent,
        title: 'تم تأكيد تسليم الطلب ✅',
        body: completionMsg,
        kind: 'eshterili_completed',
      );
    }

    // 3) إشعار الإدارة (إرسال للـ admins + التنبيه الفوري)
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
          route: '/eshterili',
          kind: kind,
        ),
      );
      unawaited(
        AgentApplicationService.pushToUserDevice(
          firestore: _firestore,
          userId: userId,
          title: title,
          body: body,
          collection: 'eshterili_orders',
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
          title: 'إتمام طلب إشتريلي ✅',
          body: completionMsg,
          kind: 'eshterili_completed',
        );
      }
      unawaited(RemotePushService.notifyAdmins('eshterili_orders'));
    } catch (_) {}
  }

  /// متابعة طلبات المستخدم الحالي
  Stream<List<EshteriliOrder>> watchMyOrders(String userId) {
    return _ordersCol
        .where('userId', isEqualTo: userId)
        .limit(30)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => EshteriliOrder.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// متابعة كل طلبات إشتريلي للوحة الإدارة
  Stream<List<EshteriliOrder>> watchAllOrders() {
    return _ordersCol.limit(60).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => EshteriliOrder.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// حذف طلب
  Future<void> deleteOrder(String orderId) async {
    await _ordersCol.doc(orderId).delete();
  }
}
