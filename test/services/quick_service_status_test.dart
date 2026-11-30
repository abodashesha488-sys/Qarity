import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
      expect(find.text('اطلب رحلة جديدة الآن'), findsNothing);

      await statusService.setStatus(
        serviceKey: QuickServiceKeys.wassalni,
        isEnabled: true,
        statusMessage: 'الخدمة متوقفة حالياً',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('اطلب رحلة جديدة الآن'), findsOneWidget);
    });
  });
}
