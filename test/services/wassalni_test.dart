import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/models/wassalni_model.dart';
import 'package:qurity/routes/app_routes.dart';
import 'package:qurity/services/wassalni_service.dart';
import 'package:qurity/widgets/wassalni_ride_sheet.dart';

void main() {
  group('WassalniModel & Service Tests', () {
    test('WassalniRide serialization preserves all ride and driver fields', () {
      final now = DateTime(2026, 11, 26, 10);
      final ride = WassalniRide(
        id: 'w_1',
        rideNumber: 'WAS-20261126-4321',
        userId: 'u_1',
        userName: 'أحمد محمود',
        userPhone: '01012345678',
        vehicleType: WassalniVehicleType.privateCar,
        pickupLocation: 'نقطة انطلاق مخصصة',
        dropoffLocation: 'وجهة مخصصة',
        isRoundTrip: true,
        tripPurpose: 'سفر / مطار / محطة ✈️',
        passengersCount: 3,
        estimatedFare: 80.0,
        finalFare: 90.0,
        driverName: 'كابتن كريم',
        driverPhone: '01099887766',
        vehicleInfo: 'هيونداي فيرنا فضي',
        claimCode: '4829',
        arrivedAtPickup: true,
        failedCodeAttempts: 1,
        status: WassalniStatus.accepted,
        createdAt: now,
      );

      final json = ride.toJson();
      final restored = WassalniRide.fromJson(json, 'w_1');

      expect(restored.rideNumber, 'WAS-20261126-4321');
      expect(restored.vehicleType, WassalniVehicleType.privateCar);
      expect(restored.pickupLocation, 'نقطة انطلاق مخصصة');
      expect(restored.dropoffLocation, 'وجهة مخصصة');
      expect(restored.isRoundTrip, isTrue);
      expect(restored.tripTypeLabel, 'ذهاب وعودة');
      expect(restored.tripPurpose, 'سفر / مطار / محطة ✈️');
      expect(restored.claimCode, '4829');
      expect(restored.arrivedAtPickup, isTrue);
      expect(restored.failedCodeAttempts, 1);
      expect(restored.passengersCount, 3);
      expect(restored.effectiveFare, 90.0);
      expect(restored.driverName, 'كابتن كريم');
      expect(restored.status, WassalniStatus.accepted);
    });

    test('generateRideNumber matches WAS-YYYYMMDD-XXXX format', () {
      for (var i = 0; i < 10; i++) {
        expect(
          WassalniService.generateRideNumber(),
          matches(r'^WAS-\d{8}-\d{4}$'),
        );
      }
    });

    test('AppRoutes.wassalni is registered in AppRoutes.routes', () {
      expect(AppRoutes.wassalni, '/wassalni');
      expect(AppRoutes.routes.containsKey(AppRoutes.wassalni), isTrue);
    });

    test(
        'assignDriver and verifyAndCompleteRide manage activeWassalniCount and financialLocked atomically',
        () async {
      final fakeDb = FakeFirebaseFirestore();
      await fakeDb.collection('users').doc('drv_1').set({
        'name': 'كابتن محمد',
        'phone': '01000000001',
        'role': 'delivery_agent',
        'activeWassalniCount': 0,
      });

      final service = WassalniService(firestore: fakeDb);
      final rideId = await service.createRide(
        userId: 'cust_1',
        userName: 'محمود',
        userPhone: '01011111111',
        vehicleType: WassalniVehicleType.tuktuk,
        pickupLocation: 'أمام البيت',
        dropoffLocation: 'المركز',
      );

      await service.assignDriver(
        rideId: rideId,
        driverId: 'drv_1',
        driverName: 'كابتن محمد',
        driverPhone: '01000000001',
        finalFare: 25.0,
      );

      var drvDoc = await fakeDb.collection('users').doc('drv_1').get();
      expect(drvDoc.data()!['activeWassalniCount'], 1);

      final rideDoc =
          await fakeDb.collection('wassalni_rides').doc(rideId).get();
      final claimCode = rideDoc.data()!['claimCode'] as String;
      expect(claimCode.length, 4);

      final bad = await service.verifyAndCompleteRide(
        rideId: rideId,
        inputCode: '0000' == claimCode ? '1111' : '0000',
        driverUid: 'drv_1',
      );
      expect(bad, isFalse);

      final ok = await service.verifyAndCompleteRide(
        rideId: rideId,
        inputCode: claimCode,
        driverUid: 'drv_1',
      );
      expect(ok, isTrue);

      final completedDoc =
          await fakeDb.collection('wassalni_rides').doc(rideId).get();
      expect(completedDoc.data()!['status'], 'completed');
      expect(completedDoc.data()!['financialLocked'], isTrue);

      drvDoc = await fakeDb.collection('users').doc('drv_1').get();
      expect(drvDoc.data()!['activeWassalniCount'], 0);
    });

    test(
        'markCancelledOnArrival locks financials, decrements driver count, and increments customer late cancels',
        () async {
      final fakeDb = FakeFirebaseFirestore();
      await fakeDb.collection('users').doc('drv_2').set({
        'name': 'كابتن علي',
        'phone': '01022222222',
        'activeWassalniCount': 0,
      });
      await fakeDb.collection('users').doc('cust_2').set({
        'name': 'سعيد',
        'wassalniLateCancelCount': 0,
      });

      final service = WassalniService(firestore: fakeDb);
      final rideId = await service.createRide(
        userId: 'cust_2',
        userName: 'سعيد',
        userPhone: '01033333333',
        vehicleType: WassalniVehicleType.privateCar,
        pickupLocation: 'المنزل',
        dropoffLocation: 'المحطة',
        isRoundTrip: true,
        tripPurpose: 'سفر / مطار / محطة ✈️',
      );

      await service.assignDriver(
        rideId: rideId,
        driverId: 'drv_2',
        driverName: 'كابتن علي',
        driverPhone: '01022222222',
        finalFare: 60.0,
      );

      await service.markCancelledOnArrival(
        rideId: rideId,
        reason: 'تأخر العميل وألغى عند الوصول',
        arrivalCompensationFare: 15.0,
      );

      final rideDoc =
          await fakeDb.collection('wassalni_rides').doc(rideId).get();
      expect(rideDoc.data()!['status'], 'cancelled_on_arrival');
      expect(rideDoc.data()!['financialLocked'], isTrue);
      expect(rideDoc.data()!['finalFare'], 15.0);

      final drvDoc = await fakeDb.collection('users').doc('drv_2').get();
      expect(drvDoc.data()!['activeWassalniCount'], 0);

      final custDoc = await fakeDb.collection('users').doc('cust_2').get();
      expect(custDoc.data()!['wassalniLateCancelCount'], 1);
    });
  });

  group('WassalniRideSheet UI & Workflow Tests', () {
    testWidgets(
        'renders landing view, navigates to booking form without quick location chips, and shows trip type and purpose',
        (tester) async {
      final fakeDb = FakeFirebaseFirestore();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WassalniRideSheet(
              currentUserId: 'u_test',
              service: WassalniService(firestore: fakeDb),
            ),
          ),
        ),
      );

      expect(find.text('خدمة «وصّلني» 🚖'), findsOneWidget);
      expect(find.text('اطلب توك توك 🛺'), findsOneWidget);
      expect(find.text('سيارة خاصة 🚗'), findsOneWidget);
      expect(find.text('اطلب رحلة جديدة الآن'), findsOneWidget);

      await tester.tap(find.text('اطلب رحلة جديدة الآن'));
      await tester.pumpAndSettle();

      expect(find.text('حجز رحلة «وصّلني» 🚖'), findsOneWidget);
      expect(find.text('من أين تتحرك؟ (نقطة الانطلاق) *'), findsOneWidget);
      expect(find.text('إلى أين تتجه؟ (الوجهة المطلوبة) *'), findsOneWidget);

      // تأكيد عدم وجود أي أماكن استرشادية
      expect(find.text('وسط القرية (أبوديشيشة)'), findsNothing);
      expect(find.text('كوبري القرية'), findsNothing);
      expect(find.text('بلقاس'), findsNothing);
      expect(find.text('المعصرة'), findsNothing);

      // تأكيد وجود نوع الرحلة في الخطوة 1 والانتقال للخطوة 2 لغرض الرحلة
      expect(find.text('ذهاب فقط'), findsOneWidget);
      expect(find.text('ذهاب وعودة'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'من أين تتحرك؟ (نقطة الانطلاق) *'),
        'أمام المسجد',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'إلى أين تتجه؟ (الوجهة المطلوبة) *'),
        'موقف بلقاس',
      );
      await tester.ensureVisible(find.text('التالي'));
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('مناسبة / غرض الرحلة *'), findsOneWidget);
    });
  });
}
