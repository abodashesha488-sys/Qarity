import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/models/wassalni_model.dart';
import 'package:qurity/services/eshterili_service.dart';
import 'package:qurity/services/etsawaqli_service.dart';
import 'package:qurity/services/group_deal_service.dart';
import 'package:qurity/services/quick_service_status_service.dart';
import 'package:qurity/services/wassalni_service.dart';
import 'package:qurity/widgets/wassalni_ride_sheet.dart';

void main() {
  group('QuickServiceStatusService Tests', () {
    test('defaults to enabled and updates status + preset messages', () async {
      final fakeDb = FakeFirebaseFirestore();
      final statusService = QuickServiceStatusService(firestore: fakeDb);

      final initial =
          await statusService.watchStatus(QuickServiceKeys.wassalni).first;
      expect(initial.isEnabled, isTrue);

      await statusService.setStatus(
        serviceKey: QuickServiceKeys.wassalni,
        isEnabled: false,
        statusMessage: 'الخدمة تحت الصيانة',
      );

      final paused =
          await statusService.watchStatus(QuickServiceKeys.wassalni).first;
      expect(paused.isEnabled, isFalse);
      expect(paused.statusMessage, 'الخدمة تحت الصيانة');

      final all = await statusService.watchAllStatuses().first;
      expect(all[QuickServiceKeys.wassalni]?.isEnabled, isFalse);
      expect(all[QuickServiceKeys.eshterili]?.isEnabled, isTrue);
    });

    testWidgets(
        'ServiceMaintenanceGate blocks WassalniRideSheet with configured message when disabled',
        (tester) async {
      final fakeDb = FakeFirebaseFirestore();
      final statusService = QuickServiceStatusService(firestore: fakeDb);

      await statusService.setStatus(
        serviceKey: QuickServiceKeys.wassalni,
        isEnabled: false,
        statusMessage: 'الخدمة ستعمل قريباً',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WassalniRideSheet(
              currentUserId: 'u_test',
              service: WassalniService(firestore: fakeDb),
              statusService: statusService,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('الخدمة ستعمل قريباً'), findsOneWidget);
      // واجهة الخدمة تظل ظاهرة في الخلفية لكنها معطلة عن التفاعل
      expect(find.text('اطلب رحلة جديدة الآن'), findsOneWidget);

      await tester.tap(find.text('اطلب رحلة جديدة الآن'), warnIfMissed: false);
      await tester.pump();
      expect(find.text('حجز رحلة «وصّلني» 🚖'), findsNothing);

      await statusService.setStatus(
        serviceKey: QuickServiceKeys.wassalni,
        isEnabled: true,
        statusMessage: 'الخدمة متوقفة حالياً',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('الخدمة ستعمل قريباً'), findsNothing);
      expect(find.text('اطلب رحلة جديدة الآن'), findsOneWidget);
    });

    test(
        'backend create methods reject submissions when service is disabled',
        () async {
      final fakeDb = FakeFirebaseFirestore();
      final statusService = QuickServiceStatusService(firestore: fakeDb);

      for (final key in QuickServiceKeys.allKeys) {
        await statusService.setStatus(
          serviceKey: key,
          isEnabled: false,
          statusMessage: 'الخدمة متوقفة حالياً',
        );
      }

      final dealService = GroupDealService(firestore: fakeDb);
      final eshService = EshteriliService(firestore: fakeDb);
      final etsService = EtsawaqliService(firestore: fakeDb);
      final wasService = WassalniService(firestore: fakeDb);

      await expectLater(
        () => dealService.bookDeal(
          dealId: 'd_1',
          userId: 'u_1',
          userName: 'أحمد',
          userPhone: '01012345678',
        ),
        throwsException,
      );
      await expectLater(
        () => eshService.createOrder(
          userId: 'u_1',
          userName: 'أحمد',
          userPhone: '01012345678',
          itemsDescription: 'طلب',
          estimatedBudget: 50,
          storeOrArea: 'القرية',
          deliveryAddress: 'المنزل',
        ),
        throwsException,
      );
      await expectLater(
        () => etsService.createOrder(
          userId: 'u_1',
          userName: 'أحمد',
          userPhone: '01012345678',
          marketId: 'm_1',
          marketName: 'سوق الجمعة',
          marketDay: 'الجمعة',
          items: const [],
          itemsSubtotal: 50,
          serviceFee: 20,
          deliveryFee: 15,
          deliveryAddress: 'المنزل',
        ),
        throwsException,
      );
      await expectLater(
        () => wasService.createRide(
          userId: 'u_1',
          userName: 'أحمد',
          userPhone: '01012345678',
          vehicleType: WassalniVehicleType.tuktuk,
          pickupLocation: 'البيت',
          dropoffLocation: 'السوق',
        ),
        throwsException,
      );
    });
  });
}
