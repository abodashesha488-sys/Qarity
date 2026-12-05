import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/models/agent_application_model.dart';
import 'package:qurity/models/eshterili_model.dart';
import 'package:qurity/models/wassalni_model.dart';
import 'package:qurity/services/agent_application_service.dart';
import 'package:qurity/services/wassalni_service.dart';
import 'package:qurity/widgets/agent_picker_sheet.dart';

void main() {
  group('Wassalni Scheduled Ride Completion Guard', () {
    test('blocks verifyAndCompleteRide before scheduledAt while allowing cancel, then allows after scheduledAt',
        () async {
      final db = FakeFirebaseFirestore();
      final service = WassalniService(firestore: db);
      final now = DateTime(2026, 12, 4, 10);
      final futureTime = DateTime(2026, 12, 4, 18);

      final rideId = await service.createRide(
        userId: 'cust_1',
        userName: 'سعيد',
        userPhone: '01011112222',
        vehicleType: WassalniVehicleType.privateCar,
        pickupLocation: 'أبودشيشة',
        dropoffLocation: 'المنصورة',
        scheduledTimeText: 'الجمعة 2026/12/04 · 06:00 مساءً',
        scheduledAt: futureTime,
      );

      final snap = await db.collection('wassalni_rides').doc(rideId).get();
      final claimCode = snap.data()!['claimCode'] as String;

      // محاولة إتمام الرحلة قبل حلول موعدها المجدول تُرفض
      await expectLater(
        service.verifyAndCompleteRide(
          rideId: rideId,
          inputCode: claimCode,
          driverUid: 'driver_1',
          nowOverride: now,
        ),
        throwsA(isA<StateError>()),
      );

      // بعد حلول موعدها تُقبل وتُتم الرحلة بنجاح
      final ok = await service.verifyAndCompleteRide(
        rideId: rideId,
        inputCode: claimCode,
        driverUid: 'driver_1',
        nowOverride: futureTime.add(const Duration(minutes: 5)),
      );
      expect(ok, isTrue);
    });

    test('allows cancelling a scheduled ride even before its scheduled time',
        () async {
      final db = FakeFirebaseFirestore();
      final service = WassalniService(firestore: db);
      final futureTime = DateTime(2026, 12, 5, 14);

      final rideId = await service.createRide(
        userId: 'cust_2',
        userName: 'طارق',
        userPhone: '01033334444',
        vehicleType: WassalniVehicleType.tuktuk,
        pickupLocation: 'المسجد',
        dropoffLocation: 'بلقاس',
        scheduledTimeText: 'السبت 2026/12/05 · 02:00 مساءً',
        scheduledAt: futureTime,
      );

      await service.cancelRide(rideId, reason: 'تغيير الموعد');
      final snap = await db.collection('wassalni_rides').doc(rideId).get();
      expect(snap.data()!['status'], WassalniStatus.cancelled.code);
    });
  });

  group('AgentApplicationService Job Application & Approval Tests', () {
    test('submitApplication notifies applicant and approveApplication promotes user role + notifies',
        () async {
      final db = FakeFirebaseFirestore();
      final appService = AgentApplicationService(firestore: db);

      final appId = await appService.submitApplication(
        userId: 'applicant_1',
        userName: 'مصطفى علي',
        userPhone: '01055556666',
        desiredRole: AgentJobRole.driver,
        vehicleInfo: 'بجاج 2024',
      );

      // منع التكرار أثناء وجود طلب معلق
      await expectLater(
        appService.submitApplication(
          userId: 'applicant_1',
          userName: 'مصطفى علي',
          userPhone: '01055556666',
          desiredRole: AgentJobRole.driver,
        ),
        throwsA(isA<StateError>()),
      );

      final apps = await appService.watchAllApplications().first;
      expect(apps.length, 1);
      expect(apps.first.id, appId);
      expect(apps.first.status, AgentApplicationStatus.pending);

      // موافقة الإدارة
      await appService.approveApplication(apps.first, adminUid: 'admin_1');

      final userDoc = await db.collection('users').doc('applicant_1').get();
      expect(userDoc.data()!['role'], 'delivery_agent');
      expect(userDoc.data()!['agentType'], 'driver');
      expect(userDoc.data()!['isAgentAvailable'], isTrue);
      expect(userDoc.data()!['roles'], contains('wassalni_driver'));

      // الحفاظ على الأدوار السابقة (مثل بائع + أدمن) عند الموافقة على التوظيف
      await db.collection('users').doc('multi_role_user').set({
        'role': 'medical_admin',
        'roles': ['medical_admin', 'seller'],
      });
      await appService.submitApplication(
        userId: 'multi_role_user',
        userName: 'سالم',
        userPhone: '01077778888',
        desiredRole: AgentJobRole.driver,
      );
      final multiApps =
          await appService.watchMyApplications('multi_role_user').first;
      await appService.approveApplication(multiApps.first, adminUid: 'admin_1');
      final multiDoc =
          await db.collection('users').doc('multi_role_user').get();
      expect(multiDoc.data()!['role'], 'medical_admin');
      expect(
        multiDoc.data()!['roles'],
        containsAll(['medical_admin', 'seller', 'delivery_agent', 'wassalni_driver']),
      );

      final notifs = await db
          .collection('notifications')
          .where('userId', isEqualTo: 'applicant_1')
          .get();
      expect(notifs.docs.length, 2); // تأكيد التقديم + إشعار الموافقة
    });
  });

  group('AgentPickerSection UI Tests', () {
    testWidgets('displays live statuses and filters cleanly without overlap',
        (tester) async {
      const agents = [
        EshteriliAgentOption(
          uid: 'a1',
          name: 'محمود السائق',
          phone: '01011111111',
          agentType: 'driver',
        ),
        EshteriliAgentOption(
          uid: 'a2',
          name: 'كريم المندوب',
          phone: '01022222222',
          isAvailable: false,
          activeOrdersCount: 1,
          activeDeliveryCount: 1,
          agentType: 'courier',
        ),
        EshteriliAgentOption(
          uid: 'a3',
          name: 'حسن بالراحة',
          phone: '01033333333',
          isAvailable: false,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: AgentPickerSection(
                  stream: Stream.value(agents),
                  onSelect: (_) async {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('محمود السائق'), findsNothing);
      expect(find.text('كريم المندوب'), findsOneWidget);
      expect(find.text('في مهمة توصيل (1) 🛵'), findsOneWidget);

      await tester.tap(find.text('مناديب التوصيل فقط 🛵'));
      await tester.pumpAndSettle();
      expect(find.text('محمود السائق'), findsOneWidget);
      expect(find.text('متفرغ — بانتظار طلب 🟢'), findsOneWidget);
      expect(find.text('في فترة راحة ☕'), findsOneWidget);

      await tester.tap(find.text('متاح الآن 🟢'));
      await tester.pumpAndSettle();
      expect(find.text('محمود السائق'), findsOneWidget);
      expect(find.text('كريم المندوب'), findsNothing);
    });
  });
}
