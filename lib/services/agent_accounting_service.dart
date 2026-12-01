import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../core/utils/firebase_ts.dart';
import '../models/agent_accounting_model.dart';
import '../models/eshterili_model.dart';
import '../models/etsawaqli_model.dart';
import '../models/group_deal_model.dart';
import '../models/wassalni_model.dart';

/// خدمة إدارة عمولات المنصة وسجلات وحسابات المناديب والسائقين
class AgentAccountingService {
  AgentAccountingService({FirebaseFirestore? firestore})
      : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  /// بث إعدادات عمولات المنصة حسب نوع الخدمة
  Stream<PlatformCommissionConfig> watchCommissions() {
    final db = _db;
    if (db == null) return Stream.value(const PlatformCommissionConfig());
    return db
        .collection('quick_services_config')
        .doc('commissions')
        .snapshots()
        .map((snap) => PlatformCommissionConfig.fromJson(snap.data()));
  }

  /// جلب إعدادات العمولات مرة واحدة
  Future<PlatformCommissionConfig> getCommissions() async {
    final db = _db;
    if (db == null) return const PlatformCommissionConfig();
    try {
      final snap =
          await db.collection('quick_services_config').doc('commissions').get();
      return PlatformCommissionConfig.fromJson(snap.data());
    } catch (_) {
      return const PlatformCommissionConfig();
    }
  }

  /// حفظ إعدادات العمولات من لوحة التحكم
  Future<void> saveCommissions(PlatformCommissionConfig config) async {
    final db = _db;
    if (db == null) return;
    await db
        .collection('quick_services_config')
        .doc('commissions')
        .set(config.toJson(), SetOptions(merge: true));
  }

  /// إيقاف أو تفعيل استلام الطلبات للمندوب إدارياً
  Future<void> setAgentAdminPaused(String agentId,
      {required bool isPaused}) async {
    final db = _db;
    if (db == null) return;
    await db.collection('users').doc(agentId).set(
      {'isAdminPaused': isPaused},
      SetOptions(merge: true),
    );
  }

  /// جلب سجل وحساب مندوب واحد بدقة كاملة (للإدارة وللمندوب نفسه)
  Future<AgentLedgerSummary> fetchAgentLedger(
    String agentId, {
    DateTime? since,
  }) async {
    final db = _db;
    if (db == null || agentId.isEmpty) {
      return AgentLedgerSummary(
          agentId: agentId, agentName: '', agentPhone: '');
    }

    final config = await getCommissions();
    final userDoc = await db.collection('users').doc(agentId).get();
    final u = userDoc.data() ?? {};

    final lastSettledAt = tsToDateTime(u['lastSettledAt']);
    final activeCount =
        ((u['activeEshteriliCount'] as num?)?.toInt() ?? 0) +
            ((u['activeEtsawaqliCount'] as num?)?.toInt() ?? 0) +
            ((u['activeWassalniCount'] as num?)?.toInt() ?? 0) +
            ((u['activeDealsCount'] as num?)?.toInt() ?? 0);

    final settlementsSnap = await db
        .collection('agent_settlements')
        .where('agentId', isEqualTo: agentId)
        .get();
    final settlements = settlementsSnap.docs
        .map((d) => AgentSettlementModel.fromJson(d.data(), d.id))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final entries = <AgentLedgerEntry>[];
    int eshCnt = 0;
    int etsCnt = 0;
    int wasCnt = 0;
    int dealCnt = 0;
    int cancelArrCnt = 0;

    // 1. إشتريلي
    final eshSnap = await db
        .collection('eshterili_orders')
        .where('assignedAgentId', isEqualTo: agentId)
        .get();
    for (final doc in eshSnap.docs) {
      final o = EshteriliOrder.fromJson(doc.data(), doc.id);
      if (o.status != EshteriliStatus.completed &&
          o.status != EshteriliStatus.cancelledOnArrival) {
        continue;
      }
      final dt = o.deliveredAt ?? o.arrivedAt ?? o.createdAt;
      if (since != null && dt.isBefore(since)) continue;

      final isCancel = o.status == EshteriliStatus.cancelledOnArrival;
      final base = isCancel ? o.deliveryFee : (o.serviceFee + o.deliveryFee);
      final cash = isCancel ? o.deliveryFee : o.totalAmount;
      final comm = config.eshterili.computeCommission(base);
      final net = (base - comm).clamp(0.0, base);

      if (isCancel) {
        cancelArrCnt++;
      } else {
        eshCnt++;
      }

      entries.add(AgentLedgerEntry(
        id: o.id,
        serviceKey: 'eshterili',
        serviceLabel: 'إشتريلي 🛒',
        referenceNumber: o.orderNumber,
        customerName: o.userName,
        completedAt: dt,
        cashCollected: cash,
        deliveryOrFareAmount: base,
        platformCommission: comm,
        agentNetEarnings: net,
        isCancelledOnArrival: isCancel,
        isSettled: lastSettledAt != null && !dt.isAfter(lastSettledAt),
      ));
    }

    // 2. إتسوقلي
    final etsSnap = await db
        .collection('etsawaqli_orders')
        .where('assignedAgentId', isEqualTo: agentId)
        .get();
    for (final doc in etsSnap.docs) {
      final o = EtsawaqliOrder.fromJson(doc.data(), doc.id);
      if (o.status != 'completed' && o.status != 'cancelled_on_arrival') {
        continue;
      }
      final dt = o.deliveredAt ?? o.arrivedAt ?? o.createdAt;
      if (since != null && dt.isBefore(since)) continue;

      final isCancel = o.status == 'cancelled_on_arrival';
      final base = isCancel ? o.deliveryFee : (o.serviceFee + o.deliveryFee);
      final cash = isCancel ? o.deliveryFee : o.totalAmount;
      final comm = config.etsawaqli.computeCommission(base);
      final net = (base - comm).clamp(0.0, base);

      if (isCancel) {
        cancelArrCnt++;
      } else {
        etsCnt++;
      }

      entries.add(AgentLedgerEntry(
        id: o.id,
        serviceKey: 'etsawaqli',
        serviceLabel: 'إتسوقلي 🧺',
        referenceNumber: o.invoiceNumber,
        customerName: o.userName,
        completedAt: dt,
        cashCollected: cash,
        deliveryOrFareAmount: base,
        platformCommission: comm,
        agentNetEarnings: net,
        isCancelledOnArrival: isCancel,
        isSettled: lastSettledAt != null && !dt.isAfter(lastSettledAt),
      ));
    }

    // 3. وصّلني
    final wasSnap = await db
        .collection('wassalni_rides')
        .where('driverId', isEqualTo: agentId)
        .get();
    for (final doc in wasSnap.docs) {
      final r = WassalniRide.fromJson(doc.data(), doc.id);
      if (r.status != WassalniStatus.completed &&
          r.status != WassalniStatus.cancelledOnArrival) {
        continue;
      }
      final dt = r.completedAt ?? r.arrivedAt ?? r.createdAt;
      if (since != null && dt.isBefore(since)) continue;

      final isCancel = r.status == WassalniStatus.cancelledOnArrival;
      final base = r.effectiveFare;
      final rule = r.vehicleType == WassalniVehicleType.privateCar
          ? config.wassalniCar
          : config.wassalniTuktuk;
      final comm = rule.computeCommission(base);
      final net = (base - comm).clamp(0.0, base);

      if (isCancel) {
        cancelArrCnt++;
      } else {
        wasCnt++;
      }

      entries.add(AgentLedgerEntry(
        id: r.id,
        serviceKey: 'wassalni',
        serviceLabel: 'وصّلني (${r.vehicleType.labelArabic})',
        referenceNumber: r.rideNumber,
        customerName: r.userName,
        completedAt: dt,
        cashCollected: base,
        deliveryOrFareAmount: base,
        platformCommission: comm,
        agentNetEarnings: net,
        isCancelledOnArrival: isCancel,
        isSettled: lastSettledAt != null && !dt.isAfter(lastSettledAt),
      ));
    }

    // 4. صفقة اليوم (توصيل منزلي)
    final dealSnap = await db
        .collection('deal_participants')
        .where('agentId', isEqualTo: agentId)
        .get();
    if (dealSnap.docs.isNotEmpty) {
      final dealsSnap = await db.collection('group_deals').get();
      final dealsMap = {
        for (final d in dealsSnap.docs)
          d.id: GroupDealModel.fromJson(d.data(), d.id),
      };
      for (final doc in dealSnap.docs) {
        final p = DealParticipantModel.fromJson(doc.data(), doc.id);
        final isCancel = p.status == 'cancelled_on_arrival';
        if (!p.isDelivered && !isCancel) continue;

        final dt = p.deliveredAt ?? p.createdAt ?? DateTime.now();
        if (since != null && dt.isBefore(since)) continue;

        final deal = dealsMap[p.dealId];
        final base = p.deliveryFee;
        final cash = isCancel
            ? p.deliveryFee
            : (deal != null ? p.totalAmount(deal.dealPrice) : p.deliveryFee);
        final comm = config.groupDealsHome.computeCommission(base);
        final net = (base - comm).clamp(0.0, base);

        if (isCancel) {
          cancelArrCnt++;
        } else {
          dealCnt++;
        }

        entries.add(AgentLedgerEntry(
          id: p.id,
          serviceKey: 'group_deals',
          serviceLabel: 'صفقة اليوم 🔥',
          referenceNumber: deal?.title ?? 'حجز ${p.quantity} حصة',
          customerName: p.userName,
          completedAt: dt,
          cashCollected: cash,
          deliveryOrFareAmount: base,
          platformCommission: comm,
          agentNetEarnings: net,
          isCancelledOnArrival: isCancel,
          isSettled: lastSettledAt != null && !dt.isAfter(lastSettledAt),
        ));
      }
    }

    entries.sort((a, b) => b.completedAt.compareTo(a.completedAt));

    int unsettledCount = 0;
    double unsettledCash = 0.0;
    double unsettledFees = 0.0;
    double unsettledComm = 0.0;
    double unsettledNet = 0.0;
    double allComm = 0.0;
    double allNet = 0.0;

    for (final e in entries) {
      allComm += e.platformCommission;
      allNet += e.agentNetEarnings;
      if (!e.isSettled) {
        unsettledCount++;
        unsettledCash += e.cashCollected;
        unsettledFees += e.deliveryOrFareAmount;
        unsettledComm += e.platformCommission;
        unsettledNet += e.agentNetEarnings;
      }
    }

    return AgentLedgerSummary(
      agentId: agentId,
      agentName: (u['name'] as String? ?? 'مندوب').trim(),
      agentPhone: (u['phone'] as String? ?? '').trim(),
      isAvailable: (u['isAgentAvailable'] as bool?) ?? true,
      isAdminPaused: (u['isAdminPaused'] as bool?) ?? false,
      activeCount: activeCount,
      lastSettledAt: lastSettledAt,
      eshteriliCount: eshCnt,
      etsawaqliCount: etsCnt,
      wassalniCount: wasCnt,
      groupDealsCount: dealCnt,
      cancelledOnArrivalCount: cancelArrCnt,
      unsettledCount: unsettledCount,
      unsettledCashCollected: unsettledCash,
      unsettledDeliveryFees: unsettledFees,
      unsettledPlatformCommission: unsettledComm,
      unsettledAgentNet: unsettledNet,
      allTimeCommission: allComm,
      allTimeAgentNet: allNet,
      entries: entries,
      settlements: settlements,
    );
  }

  /// جلب ملخص حسابات جميع المناديب المسجلين للإدارة
  Future<List<AgentLedgerSummary>> fetchAllAgentsSummaries(
      {DateTime? since}) async {
    final db = _db;
    if (db == null) return const [];

    final usersSnap = await db.collection('users').get();
    final agentIds = <String>[];
    for (final doc in usersSnap.docs) {
      final d = doc.data();
      if (d['isActive'] == false) continue;
      final role = (d['role'] as String?) ?? '';
      final roles =
          (d['roles'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
              const [];
      if (role == 'delivery_agent' || roles.contains('delivery_agent')) {
        agentIds.add(doc.id);
      }
    }

    final summaries = <AgentLedgerSummary>[];
    for (final id in agentIds) {
      summaries.add(await fetchAgentLedger(id, since: since));
    }
    summaries.sort((a, b) =>
        b.unsettledPlatformCommission.compareTo(a.unsettledPlatformCommission));
    return summaries;
  }

  /// توثيق تسوية واستلام عمولة المنصة من المندوب وتحديث تاريخ آخر تسوية
  Future<String> recordSettlement({
    required AgentLedgerSummary summary,
    required String adminUid,
    String notes = '',
  }) async {
    final db = _db;
    if (db == null) return '';

    final now = DateTime.now();
    final ref = db.collection('agent_settlements').doc();
    final settlement = AgentSettlementModel(
      id: ref.id,
      agentId: summary.agentId,
      agentName: summary.agentName,
      totalOrdersCount: summary.unsettledCount,
      totalCashCollected: summary.unsettledCashCollected,
      totalDeliveryFees: summary.unsettledDeliveryFees,
      platformCommissionPaid: summary.unsettledPlatformCommission,
      agentNetEarned: summary.unsettledAgentNet,
      settledUpTo: now,
      settledBy: adminUid,
      notes: notes.trim(),
      createdAt: now,
    );

    await db.runTransaction((tx) async {
      tx.set(ref, settlement.toJson());
      tx.set(
        db.collection('users').doc(summary.agentId),
        {'lastSettledAt': Timestamp.fromDate(now)},
        SetOptions(merge: true),
      );
    });

    return ref.id;
  }
}
