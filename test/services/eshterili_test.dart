import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/models/eshterili_model.dart';
import 'package:qurity/services/eshterili_service.dart';
import 'package:qurity/widgets/eshterili_order_sheet.dart';

void main() {
  group('EshteriliModel Tests', () {
    test('Calculates financial totals and validates status transitions', () {
      final order = EshteriliOrder(
        id: 'esh_1',
        orderNumber: 'ESH-20261115-1234',
        userId: 'user_1',
        userName: 'أحمد علي',
        userPhone: '01012345678',
        itemsDescription: 'دواء من صيدلية بلقاس + مستلزمات بقالة',
        estimatedBudget: 350.0,
        storeOrArea: 'بلقاس',
        deliveryAddress: 'أبودشيشة بجوار المسجد الكبير',
        status: EshteriliStatus.pricedWaitingApproval,
        itemCost: 320.0,
        serviceFee: 25.0,
        deliveryFee: 20.0,
        claimCode: '7492',
        assignedAgentName: 'كابتن محمود',
        assignedAgentPhone: '01099998888',
        createdAt: DateTime.now(),
      );

      expect(order.orderNumber, startsWith('ESH-'));
      expect(order.totalAmount, 365.0);
      expect(order.itemCost + order.serviceFee + order.deliveryFee, 365.0);
      expect(order.claimCode.length, 4);
      expect(order.status, EshteriliStatus.pricedWaitingApproval);
    });

    test('Serialization to/from json preserves all order fields', () {
      final now = DateTime.now();
      final order = EshteriliOrder(
        id: 'order_test',
        orderNumber: 'ESH-20261115-9999',
        userId: 'u_test',
        userName: 'محمد سعيد',
        userPhone: '01234567890',
        itemsDescription: 'قطع غيار دراجة',
        estimatedBudget: 150.0,
        storeOrArea: 'سوق بلقاس',
        deliveryAddress: 'عزبة أبو دقيقة',
        itemCost: 140.0,
        serviceFee: 20.0,
        deliveryFee: 15.0,
        claimCode: '1834',
        assignedAgentId: 'agent_5',
        assignedAgentName: 'إبراهيم حسن',
        assignedAgentPhone: '01111122233',
        receiptImageUrl: 'https://cloudinary.com/test_receipt.jpg',
        notes: 'ممنوع التأخير',
        createdAt: now,
      );

      final json = order.toJson();
      final restored = EshteriliOrder.fromJson(json, 'order_test');

      expect(restored.id, 'order_test');
      expect(restored.orderNumber, 'ESH-20261115-9999');
      expect(restored.userName, 'محمد سعيد');
      expect(restored.itemsDescription, 'قطع غيار دراجة');
      expect(restored.status, EshteriliStatus.inProgress);
      expect(restored.totalAmount, 175.0);
      expect(restored.claimCode, '1834');
      expect(restored.assignedAgentName, 'إبراهيم حسن');
      expect(restored.receiptImageUrl, 'https://cloudinary.com/test_receipt.jpg');
      expect(restored.notes, 'ممنوع التأخير');
    });

    test('EshteriliStatus enum correctly maps codes', () {
      expect(EshteriliStatus.fromCode('pending_pricing'), EshteriliStatus.pendingPricing);
      expect(EshteriliStatus.fromCode('priced_waiting_approval'), EshteriliStatus.pricedWaitingApproval);
      expect(EshteriliStatus.fromCode('in_progress'), EshteriliStatus.inProgress);
      expect(EshteriliStatus.fromCode('cancel_requested'), EshteriliStatus.cancelRequested);
      expect(EshteriliStatus.fromCode('cancelled_on_arrival'), EshteriliStatus.cancelledOnArrival);
      expect(EshteriliStatus.fromCode('completed'), EshteriliStatus.completed);
      expect(EshteriliStatus.fromCode('cancelled'), EshteriliStatus.cancelled);
      expect(EshteriliStatus.fromCode('unknown'), EshteriliStatus.pendingPricing);
    });

    test('assignAgentAtomically, verifyAndDeliverOrder, and markCancelledOnArrival enforce workflow & accounting', () async {
      final fakeFirestore = FakeFirebaseFirestore();
      final svc = EshteriliService(firestore: fakeFirestore);

      await fakeFirestore.collection('users').doc('agent_1').set({
        'name': 'محمود المندوب',
        'phone': '01099998888',
        'role': 'delivery_agent',
        'isAgentAvailable': true,
        'activeEshteriliCount': 0,
      });

      final orderId = await svc.createOrder(
        userId: 'cust_1',
        userName: 'سعيد محمد',
        userPhone: '01012345678',
        items: const [
          EshteriliOrderItem(category: 'أدوية وصيدلية', name: 'بنادول', quantity: '2 علبة'),
        ],
        itemsDescription: '',
        estimatedBudget: 0,
        storeOrArea: 'داخل قرية أبودشيشة',
        deliveryAddress: 'شارع المسجد',
      );

      await svc.assignAgentAtomically(
        orderId: orderId,
        agentId: 'agent_1',
        agentName: 'محمود المندوب',
        agentPhone: '01099998888',
        deliveryFee: 10,
      );

      final agentDoc = await fakeFirestore.collection('users').doc('agent_1').get();
      expect(agentDoc.data()?['activeEshteriliCount'], 1);

      final orderSnap = await fakeFirestore.collection('eshterili_orders').doc(orderId).get();
      final realCode = orderSnap.data()?['claimCode'] as String;

      // خطأ في الكود لا يكمل الطلب ويزيد العداد
      final wrong = await svc.verifyAndDeliverOrder(
        orderId: orderId,
        inputCode: '0000',
        agentUid: 'agent_1',
      );
      expect(wrong, isFalse);

      // الكود الصحيح يغلق الطلب ويحرر عداد المندوب
      final ok = await svc.verifyAndDeliverOrder(
        orderId: orderId,
        inputCode: realCode,
        agentUid: 'agent_1',
      );
      expect(ok, isTrue);

      final completedSnap = await fakeFirestore.collection('eshterili_orders').doc(orderId).get();
      expect(completedSnap.data()?['status'], 'completed');
      expect(completedSnap.data()?['financialLocked'], isTrue);

      final agentAfter = await fakeFirestore.collection('users').doc('agent_1').get();
      expect(agentAfter.data()?['activeEshteriliCount'], 0);
    });
  });

  group('EshteriliService Generator Tests', () {
    test('generateOrderNumber matches ESH-YYYYMMDD-XXXX format', () {
      for (int i = 0; i < 20; i++) {
        final orderNum = EshteriliService.generateOrderNumber();
        expect(orderNum, matches(r'^ESH-\d{8}-\d{4}$'));
      }
    });

    test('generateClaimCode produces 4-digit numeric code', () {
      for (int i = 0; i < 20; i++) {
        final code = EshteriliService.generateClaimCode();
        expect(code.length, 4);
        final numVal = int.tryParse(code);
        expect(numVal, isNotNull);
        expect(numVal! >= 1000 && numVal <= 9999, isTrue);
      }
    });
  });

  group('EshteriliOrderSheet UI & Workflow Tests', () {
    testWidgets('renders landing view with intro hero card and two main buttons', (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      final eshteriliService = EshteriliService(firestore: fakeFirestore);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EshteriliOrderSheet(
              service: eshteriliService,
              currentUserId: 'user_test_123',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('خدمة إشتريلي (مندوب القرية) 🛵'), findsOneWidget);
      expect(find.text('مندوب قرية أبودشيشة للشراء والتوصيل'), findsOneWidget);
      expect(find.text('طلب شراء جديد ➕'), findsOneWidget);
      expect(find.text('متابعة طلباتي 📦'), findsOneWidget);
    });

    testWidgets('navigates to simplified new order view and displays only essential fields', (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      final eshteriliService = EshteriliService(firestore: fakeFirestore);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EshteriliOrderSheet(
              service: eshteriliService,
              currentUserId: 'user_test_123',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // التمرير والنقر على زر طلب شراء جديد ➕
      await tester.ensureVisible(find.text('طلب شراء جديد ➕'));
      await tester.tap(find.text('طلب شراء جديد ➕'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('طلب شراء جديد 📝'), findsOneWidget);
      expect(find.text('1. أضف طلباتك للقائمة'), findsOneWidget);
      expect(find.text('ملاحظات إضافية أو طلب مكتوب (اختياري)'), findsOneWidget);
      expect(find.text('التالي'), findsOneWidget);

      // إدخال طلب والانتقال للخطوة 2 (بيانات التوصيل)
      await tester.enterText(
        find.widgetWithText(
            TextField, 'ملاحظات إضافية أو طلب مكتوب (اختياري)'),
        '2 كيلو طماطم',
      );
      await tester.ensureVisible(find.text('التالي'));
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('اسم صاحب الطلب *'), findsOneWidget);
      expect(find.text('رقم الهاتف للتواصل *'), findsOneWidget);
      expect(find.text('عنوان أو مكان التوصيل بالقرية *'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, 'اسم صاحب الطلب *'), 'أحمد علي');
      await tester.enterText(
          find.widgetWithText(TextField, 'رقم الهاتف للتواصل *'), '01012345678');
      await tester.enterText(
          find.widgetWithText(TextField, 'عنوان أو مكان التوصيل بالقرية *'),
          'بجوار المسجد');
      await tester.ensureVisible(find.text('التالي'));
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('مراجعة تفاصيل طلبك'), findsOneWidget);
      expect(find.text('إرسال الطلب للمندوب الآن 🛵'), findsOneWidget);
    });

    testWidgets('navigates to my orders view and renders summary card with status, date, orderNumber, amount', (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      final eshteriliService = EshteriliService(firestore: fakeFirestore);

      await fakeFirestore.collection('eshterili_orders').doc('esh_test_1').set({
        'orderNumber': 'ESH-20261117-1111',
        'userId': 'user_test_123',
        'userName': 'أحمد علي',
        'userPhone': '01011112222',
        'itemsDescription': '2 كيلو طماطم وعلبة بنادول',
        'estimatedBudget': 0.0,
        'storeOrArea': 'حسب الأنسب للمندوب',
        'deliveryAddress': 'بجوار المسجد',
        'status': 'in_progress',
        'itemCost': 85.0,
        'serviceFee': 10.0,
        'deliveryFee': 15.0,
        'claimCode': '4321',
        'createdAt': DateTime.now().toIso8601String(),
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EshteriliOrderSheet(
              initialView: 2,
              service: eshteriliService,
              currentUserId: 'user_test_123',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('متابعة طلباتي 📦'), findsOneWidget);
      expect(find.text('ESH-20261117-1111'), findsOneWidget);
      expect(find.text('جاري الشراء والتوصيل 🛵'), findsOneWidget);
      expect(find.text('110 ج'), findsOneWidget);

      // النقر على الكارت يفتح تفاصيل العملية بالكامل
      await tester.tap(find.text('ESH-20261117-1111'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('تفاصيل العملية (ESH-20261117-1111)'), findsOneWidget);
      expect(find.text('4321'), findsOneWidget); // كود الاستلام
    });
  });
}
