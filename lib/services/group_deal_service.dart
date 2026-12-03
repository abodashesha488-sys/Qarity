import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/eshterili_model.dart';
import '../models/group_deal_model.dart';
import 'agent_application_service.dart';
import 'notification_inbox_service.dart';
import 'quick_service_status_service.dart';
import 'remote_push_service.dart';

/// نتيجة عملية تسليم البضاعة عبر كود التحقق
class DeliveryVerificationResult {
  final bool isSuccess;
  final String message;
  final DealParticipantModel? participant;

  const DeliveryVerificationResult({
    required this.isSuccess,
    required this.message,
    this.participant,
  });
}

/// تقرير مالي وحسابي شامل للصفقة
class GroupDealFinancialSummary {
  final int targetCount;
  final int confirmedCount;
  final int unconfirmedCount;
  final int deliveredCount;
  final int pendingDeliveryCount;
  final double marketPrice;
  final double dealPrice;
  final double depositAmount;
  final double savingsPerUnit;
  final double totalVillageSavings;
  final double totalConfirmedSales;
  final double totalDepositsCollected;
  final double totalRemainingToCollect;
  final double totalDeliveredValue;

  double get totalVillageSavingsAchieved => totalVillageSavings;

  const GroupDealFinancialSummary({
    required this.targetCount,
    required this.confirmedCount,
    required this.unconfirmedCount,
    required this.deliveredCount,
    required this.pendingDeliveryCount,
    required this.marketPrice,
    required this.dealPrice,
    required this.depositAmount,
    required this.savingsPerUnit,
    required this.totalVillageSavings,
    required this.totalConfirmedSales,
    required this.totalDepositsCollected,
    required this.totalRemainingToCollect,
    required this.totalDeliveredValue,
  });

  factory GroupDealFinancialSummary.calculate(
    GroupDealModel deal,
    List<DealParticipantModel> participants,
  ) {
    int confirmedUnits = 0;
    int unconfirmedUnits = 0;
    int deliveredUnits = 0;
    int pendingDeliveryUnits = 0;

    for (final p in participants) {
      if (p.isConfirmedByAdmin) {
        confirmedUnits += p.quantity;
        if (p.isDelivered) {
          deliveredUnits += p.quantity;
        } else {
          pendingDeliveryUnits += p.quantity;
        }
      } else {
        unconfirmedUnits += p.quantity;
      }
    }

    final savings = deal.savingsPerUnit;
    final totalSavings = confirmedUnits * savings;
    final totalSales = confirmedUnits * deal.dealPrice;
    final totalDeposits = confirmedUnits * deal.depositAmount;
    final totalRemaining =
        confirmedUnits * (deal.dealPrice - deal.depositAmount);
    final totalDeliveredVal = deliveredUnits * deal.dealPrice;

    return GroupDealFinancialSummary(
      targetCount: deal.targetCount,
      confirmedCount: confirmedUnits,
      unconfirmedCount: unconfirmedUnits,
      deliveredCount: deliveredUnits,
      pendingDeliveryCount: pendingDeliveryUnits,
      marketPrice: deal.marketPrice,
      dealPrice: deal.dealPrice,
      depositAmount: deal.depositAmount,
      savingsPerUnit: savings,
      totalVillageSavings: totalSavings,
      totalConfirmedSales: totalSales,
      totalDepositsCollected: totalDeposits,
      totalRemainingToCollect: totalRemaining,
      totalDeliveredValue: totalDeliveredVal,
    );
  }
}

class GroupDealService {
  GroupDealService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth? _auth;

  CollectionReference<Map<String, dynamic>> get _dealsCol =>
      _firestore.collection('group_deals');

  CollectionReference<Map<String, dynamic>> get _participantsCol =>
      _firestore.collection('deal_participants');

  /// توليد كود تسليم عشوائي مكون من 4 أرقام (1000 - 9999)
  static String generateClaimCode() {
    final rand = Random();
    final code = 1000 + rand.nextInt(9000);
    return code.toString();
  }

  /// بث حي بكافة الصفقات النشطة الجارية حالياً
  Stream<List<GroupDealModel>> watchActiveDeals() {
    return _dealsCol.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => GroupDealModel.fromJson(d.data(), d.id))
          .where((d) => d.isActive && !d.isCompleted && !d.isExpired)
          .toList();
      // ترتيب الصفقات: الأقرب للانتهاء أولاً
      list.sort((a, b) => a.endTime.compareTo(b.endTime));
      return list;
    });
  }

  /// بث حي بكافة الصفقات المنفذة والمكتملة (أرشيف وسجل الصفقات السابقة)
  Stream<List<GroupDealModel>> watchExecutedDeals() {
    return _dealsCol.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => GroupDealModel.fromJson(d.data(), d.id))
          .where((d) => d.isCompleted || d.isExpired)
          .toList();
      list.sort((a, b) => b.endTime.compareTo(a.endTime));
      return list;
    });
  }

  /// بث حي للصفقة الأهم حالياً لعرضها في الداش بورد الرئيسي
  Stream<GroupDealModel?> watchPrimaryFeaturedDeal() {
    return watchActiveDeals().map((deals) {
      if (deals.isEmpty) return null;
      // نختار أول صفقة متاحة للحجز ولم تنتهِ بعد
      return deals.firstWhere(
        (d) => d.isAvailableForBooking,
        orElse: () => deals.first,
      );
    });
  }

  /// بث تفاصيل صفقة معينة
  Stream<GroupDealModel?> watchDeal(String dealId) {
    return _dealsCol.doc(dealId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return GroupDealModel.fromJson(snap.data()!, snap.id);
    });
  }

  /// بث قائمة المشتركين في صفقة معينة (للأدمن والمندوب)
  Stream<List<DealParticipantModel>> watchDealParticipants(String dealId) {
    return _participantsCol
        .where('dealId', isEqualTo: dealId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => DealParticipantModel.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) {
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  /// الاسم البديل لبث المشتركين
  Stream<List<DealParticipantModel>> watchParticipants(String dealId) =>
      watchDealParticipants(dealId);

  /// بث حجز المستخدم الحالي لصفقة معينة
  Stream<DealParticipantModel?> watchUserBooking(String dealId, String userId) {
    if (userId.isEmpty) return Stream.value(null);
    return _participantsCol
        .where('dealId', isEqualTo: dealId)
        .where('userId', isEqualTo: userId)
        .limit(1)
        .snapshots()
        .map((snap) {
      if (snap.docs.isEmpty) return null;
      return DealParticipantModel.fromJson(
          snap.docs.first.data(), snap.docs.first.id);
    });
  }

  /// تسجيل حجز جديد في الصفقة الجماعية (معاملة ذرية لتحديث العداد الفعلي فورياً)
  Future<String> bookDeal({
    required String dealId,
    required String userId,
    required String userName,
    required String userPhone,
    int quantity = 1,
    String paymentMethod = 'الدفع عند الاستلام',
    String deliveryOption = 'hub',
    String deliveryAddress = '',
    double deliveryFee = 0.0,
    String notes = '',
  }) async {
    await QuickServiceStatusService(firestore: _firestore)
        .ensureEnabled(QuickServiceKeys.groupDeals);
    final claimCode = generateClaimCode();
    final cleanQty = quantity.clamp(1, 100);

    final dealRef = _dealsCol.doc(dealId);
    final participantRef = _participantsCol.doc();

    await _firestore.runTransaction((tx) async {
      final dealSnap = await tx.get(dealRef);
      if (!dealSnap.exists) throw Exception('الصفقة غير موجودة');

      final data = dealSnap.data() ?? {};
      final current = (data['currentCount'] as num?)?.toInt() ?? 0;
      final target = (data['targetCount'] as num?)?.toInt() ?? 1;
      final maxPerUser = (data['maxPerUser'] as num?)?.toInt() ?? 0;
      if (maxPerUser > 0 && cleanQty > maxPerUser) {
        throw Exception('الحد الأقصى المسموح به لكل عميل هو $maxPerUser حصة');
      }
      final newCount = current + cleanQty;

      tx.set(participantRef, {
        'dealId': dealId,
        'userId': userId,
        'userName': userName.trim(),
        'userPhone': userPhone.trim(),
        'quantity': cleanQty,
        'paymentMethod': paymentMethod,
        'claimCode': claimCode,
        'isConfirmedByAdmin': false,
        'confirmedAt': null,
        'confirmedBy': '',
        'isDelivered': false,
        'deliveredAt': null,
        'deliveredBy': '',
        'deliveryOption': deliveryOption,
        'deliveryAddress': deliveryAddress.trim(),
        'deliveryFee': deliveryFee,
        'status': 'reserved',
        'agentId': '',
        'agentName': '',
        'agentPhone': '',
        'cancellationReason': '',
        'failedCodeAttempts': 0,
        'financialLocked': false,
        'notes': notes.trim(),
        'createdAt': Timestamp.now(),
      });

      tx.update(dealRef, {
        'currentCount': newCount,
        'isCompleted': newCount >= target,
      });
    });

    // إشعار الأدمن بحجز جديد
    unawaited(RemotePushService.notifyAdmins('group_deals'));

    return claimCode;
  }

  /// تعديل كمية الحجز بواسطة المستخدم قبل اكتمال أو انتهاء الصفقة
  Future<void> updateBookingQuantity({
    required String dealId,
    required String participantId,
    required int oldQuantity,
    required int newQuantity,
    required bool wasConfirmed,
  }) async {
    final diff = newQuantity - oldQuantity;
    if (diff == 0) return;

    final dealRef = _dealsCol.doc(dealId);
    final participantRef = _participantsCol.doc(participantId);

    await _firestore.runTransaction((tx) async {
      final dealSnap = await tx.get(dealRef);
      if (!dealSnap.exists) throw Exception('الصفقة غير موجودة');

      final current = (dealSnap.data()?['currentCount'] as num?)?.toInt() ?? 0;
      final confirmed =
          (dealSnap.data()?['confirmedCount'] as num?)?.toInt() ?? 0;
      final target = (dealSnap.data()?['targetCount'] as num?)?.toInt() ?? 1;

      final newCurrent = (current + diff).clamp(0, 999999);
      final newConfirmed =
          wasConfirmed ? (confirmed + diff).clamp(0, newCurrent) : confirmed;

      tx.update(participantRef, {
        'quantity': newQuantity,
      });

      tx.update(dealRef, {
        'currentCount': newCurrent,
        if (wasConfirmed) 'confirmedCount': newConfirmed,
        'isCompleted': newCurrent >= target,
      });
    });
  }

  /// إلغاء حجز المشترك لنفسه قبل تسليم البضاعة
  Future<void> cancelUserBooking({
    required String dealId,
    required String participantId,
    required int quantity,
    required bool wasConfirmed,
  }) async {
    await cancelParticipant(
      dealId: dealId,
      participantId: participantId,
      quantity: quantity,
      wasConfirmed: wasConfirmed,
    );
  }

  /// تأكيد الحجز للتجهيز بواسطة الأدمن (معاملة ذرية بدون عربون)
  Future<void> confirmBooking({
    required String dealId,
    required String participantId,
    required int quantity,
    required String adminUid,
  }) async {
    final dealRef = _dealsCol.doc(dealId);
    final participantRef = _participantsCol.doc(participantId);

    await _firestore.runTransaction((tx) async {
      final dealSnap = await tx.get(dealRef);
      if (!dealSnap.exists) throw Exception('الصفقة غير موجودة');

      final partSnap = await tx.get(participantRef);
      final wasConfirmed =
          (partSnap.data()?['isConfirmedByAdmin'] as bool?) ?? false;

      final current = (dealSnap.data()?['currentCount'] as num?)?.toInt() ?? 0;
      final confirmed =
          (dealSnap.data()?['confirmedCount'] as num?)?.toInt() ?? 0;
      final target = (dealSnap.data()?['targetCount'] as num?)?.toInt() ?? 1;
      final newConfirmed = wasConfirmed ? confirmed : (confirmed + quantity);
      final safeCurrent = current < newConfirmed ? newConfirmed : current;

      tx.update(participantRef, {
        'isConfirmedByAdmin': true,
        'status': 'confirmed',
        'confirmedAt': Timestamp.now(),
        'confirmedBy': adminUid,
      });

      tx.update(dealRef, {
        'confirmedCount': newConfirmed,
        'currentCount': safeCurrent,
        'isCompleted': safeCurrent >= target,
      });
    });
  }

  /// الاسم المتوافق لتأكيد الحجز
  Future<void> confirmDeposit({
    required String dealId,
    required String participantId,
    required int quantity,
    required String adminUid,
  }) =>
      confirmBooking(
        dealId: dealId,
        participantId: participantId,
        quantity: quantity,
        adminUid: adminUid,
      );

  /// بث قائمة مندوبي القرية المتاحين لتسليم الحصص المنزلية
  Stream<List<EshteriliAgentOption>> watchAvailableAgents() {
    return _firestore
        .collection('users')
        .snapshots()
        .map((snap) {
      final list = snap.docs.where((doc) {
        final data = doc.data();
        if (data['isActive'] == false || data['isAdminPaused'] == true) {
          return false;
        }
        final role = (data['role'] as String?) ?? '';
        final roles = (data['roles'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [];
        return role == 'delivery_agent' || roles.contains('delivery_agent');
      }).map((d) {
        final data = d.data();
        return EshteriliAgentOption.fromUserDoc(
          data,
          d.id,
          activeOrdersCount: (data['activeDealsCount'] as num?)?.toInt() ?? 0,
        );
      }).toList();
      list.sort((a, b) {
        if (a.isAvailable != b.isAvailable) return a.isAvailable ? -1 : 1;
        return a.activeOrdersCount.compareTo(b.activeOrdersCount);
      });
      return list;
    });
  }

  /// توجيه حجز التوصيل المنزلي لمندوب محدد ذرياً
  Future<void> assignAgentAtomically({
    required String dealId,
    required String participantId,
    required String agentId,
    required String agentName,
    required String agentPhone,
  }) async {
    final partRef = _participantsCol.doc(participantId);
    final dealRef = _dealsCol.doc(dealId);
    final newAgentRef = _firestore.collection('users').doc(agentId);

    String userId = '';
    String dealTitle = 'صفقة اليوم';

    await _firestore.runTransaction((tx) async {
      final partSnap = await tx.get(partRef);
      if (!partSnap.exists) throw Exception('الحجز غير موجود');
      final pData = partSnap.data()!;
      if (pData['financialLocked'] == true) {
        throw Exception('هذا الحجز مقفل مالياً ولا يمكن تعديله');
      }

      final dealSnap = await tx.get(dealRef);
      dealTitle = (dealSnap.data()?['title'] as String?) ?? 'صفقة اليوم';
      userId = (pData['userId'] as String?) ?? '';

      final oldAgentId = (pData['agentId'] as String?) ?? '';
      final wasConfirmed = (pData['isConfirmedByAdmin'] as bool?) ?? false;
      final qty = (pData['quantity'] as num?)?.toInt() ?? 1;

      DocumentSnapshot<Map<String, dynamic>>? oldAgentSnap;
      if (oldAgentId.isNotEmpty && oldAgentId != agentId) {
        oldAgentSnap =
            await tx.get(_firestore.collection('users').doc(oldAgentId));
      }
      final newAgentSnap = await tx.get(newAgentRef);

      if (oldAgentSnap != null && oldAgentSnap.exists) {
        final cnt =
            (oldAgentSnap.data()?['activeDealsCount'] as num?)?.toInt() ?? 0;
        tx.update(oldAgentSnap.reference, {
          'activeDealsCount': (cnt - 1).clamp(0, 9999),
        });
      }

      if (oldAgentId != agentId) {
        final newCnt =
            (newAgentSnap.data()?['activeDealsCount'] as num?)?.toInt() ?? 0;
        tx.set(
          newAgentRef,
          {'activeDealsCount': newCnt + 1},
          SetOptions(merge: true),
        );
      }

      tx.update(partRef, {
        'agentId': agentId,
        'agentName': agentName.trim(),
        'agentPhone': agentPhone.trim(),
        'status': 'assigned',
        'isConfirmedByAdmin': true,
      });

      if (!wasConfirmed && dealSnap.exists) {
        final confirmed =
            (dealSnap.data()?['confirmedCount'] as num?)?.toInt() ?? 0;
        final current =
            (dealSnap.data()?['currentCount'] as num?)?.toInt() ?? 0;
        final newConfirmed = confirmed + qty;
        tx.update(dealRef, {
          'confirmedCount': newConfirmed,
          'currentCount': current < newConfirmed ? newConfirmed : current,
        });
      }
    });

    await _notifyUser(
      userId: userId,
      title: 'تم توجيه حجزك للمندوب 🛵',
      body: 'حجزك في «$dealTitle» مع المندوب $agentName ($agentPhone).',
      kind: 'group_deal_assigned',
    );
    await _notifyUser(
      userId: agentId,
      title: 'مهمة تسليم صفقة جديدة 📦',
      body: 'تم إسناد توصيل حجز في «$dealTitle» إليك.',
      kind: 'group_deal_agent_assigned',
    );
  }

  /// طلب إلغاء من العميل بعد التجهيز أو خروج المندوب
  Future<void> requestLateCancel({
    required String dealId,
    required String participantId,
    required String reason,
  }) async {
    await _participantsCol.doc(participantId).update({
      'status': 'cancel_requested',
      'cancellationReason': reason.trim(),
    });
    unawaited(RemotePushService.notifyAdmins('group_deals'));
  }

  /// توثيق إلغاء الحجز عند وصول المندوب مع حفظ رسوم المشوار
  Future<void> markCancelledOnArrival({
    required String dealId,
    required String participantId,
    required String reason,
    double deliveryCompensationFee = 10.0,
  }) async {
    final partRef = _participantsCol.doc(participantId);
    final dealRef = _dealsCol.doc(dealId);

    String userId = '';
    String agentId = '';
    String dealTitle = 'صفقة اليوم';

    await _firestore.runTransaction((tx) async {
      final partSnap = await tx.get(partRef);
      if (!partSnap.exists) throw Exception('الحجز غير موجود');
      final pData = partSnap.data()!;
      if (pData['financialLocked'] == true) return;

      userId = (pData['userId'] as String?) ?? '';
      agentId = (pData['agentId'] as String?) ?? '';
      final qty = (pData['quantity'] as num?)?.toInt() ?? 1;
      final wasConfirmed = (pData['isConfirmedByAdmin'] as bool?) ?? false;

      final dealSnap = await tx.get(dealRef);
      dealTitle = (dealSnap.data()?['title'] as String?) ?? 'صفقة اليوم';

      DocumentSnapshot<Map<String, dynamic>>? agentSnap;
      if (agentId.isNotEmpty) {
        agentSnap = await tx.get(_firestore.collection('users').doc(agentId));
      }
      DocumentSnapshot<Map<String, dynamic>>? userSnap;
      if (userId.isNotEmpty) {
        userSnap = await tx.get(_firestore.collection('users').doc(userId));
      }

      tx.update(partRef, {
        'status': 'cancelled_on_arrival',
        'cancellationReason': reason.trim(),
        'deliveryFee': deliveryCompensationFee,
        'financialLocked': true,
      });

      if (dealSnap.exists) {
        final dData = dealSnap.data()!;
        final current = (dData['currentCount'] as num?)?.toInt() ?? 0;
        final confirmed = (dData['confirmedCount'] as num?)?.toInt() ?? 0;
        final target = (dData['targetCount'] as num?)?.toInt() ?? 1;
        final newCurrent = (current - qty).clamp(0, 999999);
        final newConfirmed =
            wasConfirmed ? (confirmed - qty).clamp(0, newCurrent) : confirmed;
        tx.update(dealRef, {
          'currentCount': newCurrent,
          if (wasConfirmed) 'confirmedCount': newConfirmed,
          'isCompleted': newCurrent >= target,
        });
      }

      if (agentSnap != null && agentSnap.exists) {
        final cnt =
            (agentSnap.data()?['activeDealsCount'] as num?)?.toInt() ?? 0;
        tx.update(agentSnap.reference, {
          'activeDealsCount': (cnt - 1).clamp(0, 9999),
        });
      }

      if (userSnap != null && userSnap.exists) {
        final lateCnt =
            (userSnap.data()?['dealLateCancelCount'] as num?)?.toInt() ?? 0;
        tx.update(userSnap.reference, {
          'dealLateCancelCount': lateCnt + 1,
        });
      }
    });

    await _notifyUser(
      userId: userId,
      title: 'تم توثيق إلغاء حجز الصفقة ⚠️',
      body: 'صفقة «$dealTitle»: $reason',
      kind: 'group_deal_cancelled_on_arrival',
    );
    if (agentId.isNotEmpty) {
      await _notifyUser(
        userId: agentId,
        title: 'تم إلغاء التسليم وحفظ التعويض',
        body:
            'تم توثيق إلغاء حجز «$dealTitle» وحفظ رسوم التوصيل (${deliveryCompensationFee.toStringAsFixed(0)} ج.م).',
        kind: 'group_deal_cancelled_on_arrival',
      );
    }
  }

  Future<void> _notifyUser({
    required String userId,
    required String title,
    required String body,
    required String kind,
  }) async {
    if (userId.isEmpty) return;
    try {
      await NotificationInboxService.instance.push(
        userId: userId,
        title: title,
        body: body,
        route: '/group-deals',
        kind: kind,
      );
      unawaited(
        AgentApplicationService.pushToUserDevice(
          firestore: _firestore,
          userId: userId,
          title: title,
          body: body,
          collection: 'group_deals',
        ),
      );
    } catch (_) {}
  }

  /// إلغاء حجز أو إرجاعه بواسطة الأدمن
  Future<void> cancelParticipant({
    required String dealId,
    required String participantId,
    required int quantity,
    required bool wasConfirmed,
  }) async {
    final dealRef = _dealsCol.doc(dealId);
    final participantRef = _participantsCol.doc(participantId);

    await _firestore.runTransaction((tx) async {
      final dealSnap = await tx.get(dealRef);
      if (dealSnap.exists) {
        final current =
            (dealSnap.data()?['currentCount'] as num?)?.toInt() ?? 0;
        final confirmed =
            (dealSnap.data()?['confirmedCount'] as num?)?.toInt() ?? 0;
        final target = (dealSnap.data()?['targetCount'] as num?)?.toInt() ?? 1;

        final newCurrent = (current - quantity).clamp(0, 999999);
        final newConfirmed = wasConfirmed
            ? (confirmed - quantity).clamp(0, newCurrent)
            : confirmed;

        tx.update(dealRef, {
          'currentCount': newCurrent,
          if (wasConfirmed) 'confirmedCount': newConfirmed,
          'isCompleted': newCurrent >= target,
        });
      }
      tx.delete(participantRef);
    });
  }

  /// تسليم البضاعة والتحقق من كود الـ 4 أرقام مع القفل المالي والإشعار الثلاثي
  Future<DeliveryVerificationResult> verifyAndDeliverByCode({
    required String dealId,
    required String inputCode,
    required String deliveryAgentUid,
    String? participantId,
  }) async {
    final cleanCode = inputCode.trim();
    if (cleanCode.length != 4) {
      return const DeliveryVerificationResult(
        isSuccess: false,
        message: 'يرجى إدخال كود استلام صحيح مكون من 4 أرقام.',
      );
    }

    QuerySnapshot<Map<String, dynamic>> query;
    if (participantId != null && participantId.isNotEmpty) {
      final singleSnap = await _participantsCol.doc(participantId).get();
      if (!singleSnap.exists || singleSnap.data() == null) {
        return const DeliveryVerificationResult(
          isSuccess: false,
          message: 'سجل الحجز غير موجود.',
        );
      }
      final pData = singleSnap.data()!;
      final attempts = (pData['failedCodeAttempts'] as num?)?.toInt() ?? 0;
      if (attempts >= 5) {
        return const DeliveryVerificationResult(
          isSuccess: false,
          message: 'تم تجاوز الحد الأقصى لمحاولات الكود (5 محاولات).',
        );
      }
      if ((pData['claimCode'] as String? ?? '') != cleanCode) {
        await singleSnap.reference.update({'failedCodeAttempts': attempts + 1});
        return const DeliveryVerificationResult(
          isSuccess: false,
          message: 'كود الاستلام غير صحيح لهذا المشترك!',
        );
      }
      return _finalizeDelivery(
        docRef: singleSnap.reference,
        docId: singleSnap.id,
        pData: pData,
        dealId: dealId,
        deliveryAgentUid: deliveryAgentUid,
      );
    }

    query = await _participantsCol
        .where('dealId', isEqualTo: dealId)
        .where('claimCode', isEqualTo: cleanCode)
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      return const DeliveryVerificationResult(
        isSuccess: false,
        message: 'كود الاستلام غير صحيح أو غير مسجل في هذه الصفقة.',
      );
    }

    final doc = query.docs.first;
    return _finalizeDelivery(
      docRef: doc.reference,
      docId: doc.id,
      pData: doc.data(),
      dealId: dealId,
      deliveryAgentUid: deliveryAgentUid,
    );
  }

  Future<DeliveryVerificationResult> _finalizeDelivery({
    required DocumentReference<Map<String, dynamic>> docRef,
    required String docId,
    required Map<String, dynamic> pData,
    required String dealId,
    required String deliveryAgentUid,
  }) async {
    final participant = DealParticipantModel.fromJson(pData, docId);

    if (participant.status == 'cancelled' ||
        participant.status == 'cancelled_on_arrival') {
      return DeliveryVerificationResult(
        isSuccess: false,
        message: 'تم إلغاء هذا الحجز مسبقاً ولا يمكن تسليمه.',
        participant: participant,
      );
    }

    if (participant.isDelivered || participant.financialLocked) {
      return DeliveryVerificationResult(
        isSuccess: false,
        message: 'تم تسليم هذا الطلب بالفعل مسبقاً!',
        participant: participant,
      );
    }

    String dealTitle = 'صفقة اليوم';
    await _firestore.runTransaction((tx) async {
      final dealRef = _dealsCol.doc(dealId);
      final dealSnap = await tx.get(dealRef);
      dealTitle = (dealSnap.data()?['title'] as String?) ?? 'صفقة اليوم';

      DocumentSnapshot<Map<String, dynamic>>? agentSnap;
      if (participant.agentId.isNotEmpty) {
        agentSnap = await tx
            .get(_firestore.collection('users').doc(participant.agentId));
      }

      tx.update(docRef, {
        'isConfirmedByAdmin': true,
        'isDelivered': true,
        'status': 'delivered',
        'financialLocked': true,
        'deliveredAt': Timestamp.now(),
        'deliveredBy': deliveryAgentUid,
      });

      if (!participant.isConfirmedByAdmin && dealSnap.exists) {
        final confirmed =
            (dealSnap.data()?['confirmedCount'] as num?)?.toInt() ?? 0;
        final current =
            (dealSnap.data()?['currentCount'] as num?)?.toInt() ?? 0;
        final newConfirmed = confirmed + participant.quantity;
        tx.update(dealRef, {
          'confirmedCount': newConfirmed,
          'currentCount': current < newConfirmed ? newConfirmed : current,
        });
      }

      if (agentSnap != null && agentSnap.exists) {
        final cnt =
            (agentSnap.data()?['activeDealsCount'] as num?)?.toInt() ?? 0;
        tx.update(agentSnap.reference, {
          'activeDealsCount': (cnt - 1).clamp(0, 9999),
        });
      }
    });

    final notifyBody =
        'تم تسليم حجز صفقة ($dealTitle) للعميل (${participant.userName}).';
    await _notifyUser(
      userId: participant.userId,
      title: 'تم استلام حجزك بنجاح ✅',
      body: notifyBody,
      kind: 'group_deal_delivered',
    );
    if (participant.agentId.isNotEmpty) {
      await _notifyUser(
        userId: participant.agentId,
        title: 'تم توثيق تسليم الحصة ✅',
        body: notifyBody,
        kind: 'group_deal_delivered',
      );
    }
    unawaited(RemotePushService.notifyAdmins('group_deals'));

    final updatedParticipant = DealParticipantModel.fromJson({
      ...pData,
      'isConfirmedByAdmin': true,
      'isDelivered': true,
      'status': 'delivered',
      'financialLocked': true,
      'deliveredAt': Timestamp.now(),
      'deliveredBy': deliveryAgentUid,
    }, docId);

    return DeliveryVerificationResult(
      isSuccess: true,
      message:
          'تم التحقق من الكود وتوثيق تسليم (${participant.quantity} حصة) لـ ${participant.userName} بنجاح ✅',
      participant: updatedParticipant,
    );
  }

  /// إنشاء صفقة جديدة من قبل الإدارة
  Future<String> createDeal(GroupDealModel deal) async {
    final uid = (_auth ?? FirebaseAuth.instance).currentUser?.uid ?? '';
    final ref = await _dealsCol.add({
      ...deal.toJson(),
      'createdBy': uid,
      'createdAt': Timestamp.now(),
    });
    return ref.id;
  }

  /// تعديل صفقة
  Future<void> updateDeal(GroupDealModel deal) async {
    await _dealsCol.doc(deal.id).update(deal.toJson());
  }

  /// تفعيل أو إيقاف صفقة
  Future<void> toggleDealActive(String dealId, bool isActive) async {
    await _dealsCol.doc(dealId).update({'isActive': isActive});
  }

  /// حذف صفقة نهائياً
  Future<void> deleteDeal(String dealId) async {
    await _dealsCol.doc(dealId).delete();
    final parts =
        await _participantsCol.where('dealId', isEqualTo: dealId).get();
    for (final doc in parts.docs) {
      await doc.reference.delete();
    }
  }

  // ───────────────────────── طلبات إعادة فتح الصفقات ─────────────────────────

  CollectionReference<Map<String, dynamic>> get _reopensCol =>
      _firestore.collection('group_deal_reopens');

  /// تقديم طلب من المستخدم لإعادة فتح صفقة منتهية لم يلحق التسجيل بها
  Future<bool> requestDealReopen({
    required String dealId,
    required String dealTitle,
    required String userId,
    required String userName,
    required String userPhone,
    int requestedQuantity = 1,
  }) async {
    // التحقق إن كان المستخدم قدم طلباً مسبقاً لهذه الصفقة
    final existing = await _reopensCol
        .where('dealId', isEqualTo: dealId)
        .where('userId', isEqualTo: userId)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      return false; // طلب مسبقاً
    }

    final req = GroupDealReopenRequest(
      id: '',
      dealId: dealId,
      dealTitle: dealTitle,
      userId: userId,
      userName: userName,
      userPhone: userPhone,
      requestedQuantity: requestedQuantity,
      createdAt: DateTime.now(),
    );

    await _reopensCol.add(req.toJson());
    await _dealsCol.doc(dealId).update({
      'reopenRequestsCount': FieldValue.increment(1),
    });
    return true;
  }

  /// بث طلبات إعادة فتح الصفقات للوحة الإدارة
  Stream<List<GroupDealReopenRequest>> watchReopenRequests({String? dealId}) {
    Query<Map<String, dynamic>> q = _reopensCol;
    if (dealId != null && dealId.isNotEmpty) {
      q = q.where('dealId', isEqualTo: dealId);
    }
    return q.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => GroupDealReopenRequest.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// إعادة طرح صفقة جديدة معتمدة على صفقة سابقة ولكن برقم جديد وسجل مستخدمين جديد
  Future<String> relaunchDealFromOld({
    required GroupDealModel oldDeal,
    required int durationDays,
    int? newTargetCount,
  }) async {
    final newDeal = GroupDealModel(
      id: '',
      title: oldDeal.title,
      description: oldDeal.description,
      imageUrl: oldDeal.primaryImage,
      imageUrls: oldDeal.allImages,
      marketPrice: oldDeal.marketPrice,
      dealPrice: oldDeal.dealPrice,
      targetCount: newTargetCount ?? oldDeal.targetCount,
      maxPerUser: oldDeal.maxPerUser,
      unitName: oldDeal.unitName,
      category: oldDeal.category,
      endTime: DateTime.now().add(Duration(days: durationDays)),
    );

    return await createDeal(newDeal);
  }

  /// جلب صفقة محددة عبر معرفها
  Future<GroupDealModel?> getDealById(String dealId) async {
    final doc = await _dealsCol.doc(dealId).get();
    if (!doc.exists || doc.data() == null) return null;
    return GroupDealModel.fromJson(doc.data()!, doc.id);
  }
}
