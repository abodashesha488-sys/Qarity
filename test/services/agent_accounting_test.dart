import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/models/agent_accounting_model.dart';
import 'package:qurity/services/agent_accounting_service.dart';

void main() {
  group('CommissionRule & PlatformCommissionConfig Tests', () {
    test('calculates percent and fixed commissions accurately', () {
      const pctRule = CommissionRule(value: 20);
      expect(pctRule.computeCommission(100), 20.0);
      expect(pctRule.computeCommission(0), 0.0);

      const fixedRule = CommissionRule(type: 'fixed', value: 5);
      expect(fixedRule.computeCommission(25), 5.0);
      expect(fixedRule.computeCommission(3), 3.0); // clamped to baseAmount
    });

    test('serialization preserves per-service rules including tuktuk vs car',
        () {
      const cfg = PlatformCommissionConfig(
        eshterili: CommissionRule(value: 25),
        etsawaqli: CommissionRule(type: 'fixed', value: 10),
        wassalniTuktuk: CommissionRule(type: 'fixed', value: 3),
        wassalniCar: CommissionRule(value: 12),
        groupDealsHome: CommissionRule(type: 'fixed', value: 4),
      );
      final restored = PlatformCommissionConfig.fromJson(cfg.toJson());
      expect(restored.eshterili.value, 25);
      expect(restored.etsawaqli.type, 'fixed');
      expect(restored.wassalniTuktuk.value, 3);
      expect(restored.wassalniCar.value, 12);
      expect(restored.groupDealsHome.value, 4);
    });
  });

  group('AgentAccountingService Ledger & Settlement Tests', () {
    test(
        'aggregates all 4 services with per-service commission and settles atomically',
        () async {
      final fakeDb = FakeFirebaseFirestore();
      final service = AgentAccountingService(firestore: fakeDb);

      await service.saveCommissions(const PlatformCommissionConfig(
        etsawaqli: CommissionRule(type: 'fixed', value: 5), // 5
        wassalniTuktuk: CommissionRule(type: 'fixed', value: 4), // 4
        wassalniCar: CommissionRule(value: 10), // 10% of 100 = 10
      ));

      await fakeDb.collection('users').doc('agent_1').set({
        'name': 'مندوب أحمد',
        'phone': '01012345678',
        'role': 'delivery_agent',
        'isAgentAvailable': true,
        'activeEshteriliCount': 1,
      });

      final now = Timestamp.fromDate(
          DateTime.now().subtract(const Duration(hours: 1)));

      await fakeDb.collection('eshterili_orders').doc('e1').set({
        'orderNumber': 'ESH-1',
        'userId': 'u1',
        'userName': 'عميل 1',
        'userPhone': '010',
        'itemsDescription': 'خبز',
        'estimatedBudget': 50,
        'storeOrArea': 'القرية',
        'deliveryAddress': 'البيت',
        'status': 'completed',
        'itemCost': 50.0,
        'serviceFee': 10.0,
        'deliveryFee': 15.0,
        'claimCode': '1111',
        'assignedAgentId': 'agent_1',
        'createdAt': now,
        'deliveredAt': now,
      });

      await fakeDb.collection('etsawaqli_orders').doc('t1').set({
        'invoiceNumber': 'TS-1',
        'userId': 'u2',
        'userName': 'عميل 2',
        'userPhone': '011',
        'marketId': 'm1',
        'marketName': 'سوق الجمعة',
        'marketDay': 'الجمعة',
        'items': [],
        'itemsSubtotal': 100.0,
        'serviceFee': 15.0,
        'deliveryFee': 15.0,
        'totalAmount': 130.0,
        'claimCode': '2222',
        'status': 'completed',
        'assignedAgentId': 'agent_1',
        'deliveryAddress': 'البيت',
        'createdAt': now,
        'deliveredAt': now,
      });

      await fakeDb.collection('wassalni_rides').doc('w1').set({
        'rideNumber': 'WAS-1',
        'userId': 'u3',
        'userName': 'عميل 3',
        'userPhone': '012',
        'vehicleType': 'private_car',
        'pickupLocation': 'أ',
        'dropoffLocation': 'ب',
        'status': 'completed',
        'driverId': 'agent_1',
        'finalFare': 100.0,
        'claimCode': '3333',
        'createdAt': now,
        'completedAt': now,
      });

      await fakeDb.collection('group_deals').doc('d1').set({
        'title': 'كرتونة زيت',
        'marketPrice': 300.0,
        'dealPrice': 240.0,
        'targetCount': 10,
        'endTime': Timestamp.fromDate(DateTime(2026, 12, 5)),
      });

      await fakeDb.collection('deal_participants').doc('p1').set({
        'dealId': 'd1',
        'userId': 'u4',
        'userName': 'عميل 4',
        'userPhone': '015',
        'quantity': 1,
        'claimCode': '4444',
        'isConfirmedByAdmin': true,
        'isDelivered': true,
        'status': 'delivered',
        'deliveryOption': 'home',
        'deliveryFee': 10.0,
        'agentId': 'agent_1',
        'deliveredAt': now,
      });

      final summary = await service.fetchAgentLedger('agent_1');
      expect(summary.eshteriliCount, 1);
      expect(summary.etsawaqliCount, 1);
      expect(summary.wassalniCount, 1);
      expect(summary.groupDealsCount, 1);
      expect(summary.totalCompletedCount, 4);
      expect(summary.unsettledCount, 4);
      // Commissions: 5 + 5 + 10 + 2 = 22
      expect(summary.unsettledPlatformCommission, 22.0);
      // Fees: 25 + 30 + 100 + 10 = 165 => Agent net = 165 - 22 = 143
      expect(summary.unsettledAgentNet, 143.0);

      // إيقاف إداري للمندوب
      await service.setAgentAdminPaused('agent_1', isPaused: true);
      final pausedSummary = await service.fetchAgentLedger('agent_1');
      expect(pausedSummary.isAdminPaused, isTrue);

      // تقفيل وتسوية الحساب
      await service.recordSettlement(
        summary: summary,
        adminUid: 'admin_1',
        notes: 'تسوية مسائية',
      );

      final afterSettle = await service.fetchAgentLedger('agent_1');
      expect(afterSettle.unsettledCount, 0);
      expect(afterSettle.unsettledPlatformCommission, 0.0);
      expect(afterSettle.settlements.length, 1);
      expect(afterSettle.settlements.first.platformCommissionPaid, 22.0);
      expect(afterSettle.entries.every((e) => e.isSettled), isTrue);
    });
  });
}
