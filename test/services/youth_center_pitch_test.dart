import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/features/village/youth_center_screen.dart';
import 'package:qurity/models/pitch_booking_model.dart';
import 'package:qurity/services/pitch_booking_service.dart';

void main() {
  group('PitchBooking Model & Pricing Tests', () {
    test('buildSlotId and formatHourRange produce deterministic values', () {
      expect(
        PitchBooking.buildSlotId(dateKey: '2026-12-02', hour: 9),
        'main_5v5_2026-12-02_09',
      );
      expect(
        PitchBooking.buildSlotId(dateKey: '2026-12-02', hour: 20),
        'main_5v5_2026-12-02_20',
      );
      expect(PitchBooking.formatHourRange(18), '6:00 م - 7:00 م');
      expect(PitchBooking.formatHourRange(9), '9:00 ص - 10:00 ص');
    });

    test('PitchSettings distinguishes day and night rates', () {
      const settings = PitchSettings();
      expect(settings.priceForHour(10), 80);
      expect(settings.priceForHour(16), 80);
      expect(settings.priceForHour(17), 120);
      expect(settings.priceForHour(22), 120);
    });
  });

  group('PitchBookingService Atomic Double-Booking Prevention', () {
    test('prevents two users from booking the same slot and allows rebooking after cancel',
        () async {
      final db = FakeFirebaseFirestore();
      final service = PitchBookingService(firestore: db);

      final first = await service.bookSlotAtomically(
        dateKey: '2026-12-05',
        hour: 18,
        userId: 'user_a',
        userName: 'أحمد',
        userPhone: '01011112222',
        teamName: 'فريق النصر',
      );

      expect(first.id, 'main_5v5_2026-12-05_18');
      expect(first.bookingNumber, 'YC-20261205-18');
      expect(first.bookingCode.length, 4);
      expect(first.price, 120);

      // محاولة مستخدم ثانٍ حجز نفس الساعة في نفس اليوم تُرفض تماماً
      await expectLater(
        service.bookSlotAtomically(
          dateKey: '2026-12-05',
          hour: 18,
          userId: 'user_b',
          userName: 'محمد',
          userPhone: '01033334444',
        ),
        throwsA(isA<PitchSlotAlreadyBookedException>()),
      );

      // بعد الإلغاء تصبح الساعة متاحة للحجز من جديد
      await service.cancelBooking(first.id, reason: 'ظرف طارئ');

      final second = await service.bookSlotAtomically(
        dateKey: '2026-12-05',
        hour: 18,
        userId: 'user_b',
        userName: 'محمد',
        userPhone: '01033334444',
      );
      expect(second.userId, 'user_b');
      expect(second.status, PitchBookingStatus.confirmed);
    });

    test('rejects booking when pitch booking is disabled in settings', () async {
      final db = FakeFirebaseFirestore();
      final service = PitchBookingService(firestore: db);
      await service.updateSettings(
        const PitchSettings(
          isBookingEnabled: false,
          maintenanceNote: 'صيانة النجيل الصناعي',
        ),
      );

      await expectLater(
        service.bookSlotAtomically(
          dateKey: '2026-12-05',
          hour: 19,
          userId: 'user_a',
          userName: 'أحمد',
          userPhone: '01011112222',
        ),
        throwsA(isA<PitchBookingDisabledException>()),
      );
    });
  });

  group('YouthCenterScreen UI & Booking Wizard Tests', () {
    testWidgets('shows free vs booked slots and completes 2-step booking wizard',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = FakeFirebaseFirestore();
      final service = PitchBookingService(firestore: db);
      final fixedNow = DateTime(2026, 12, 2, 10);

      // حجز مسبق للساعة 18 لفريق آخر
      await service.bookSlotAtomically(
        dateKey: '2026-12-02',
        hour: 18,
        userId: 'other_user',
        userName: 'كريم',
        userPhone: '01099998888',
        teamName: 'فريق الصقور',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: YouthCenterScreen(
              bookingService: service,
              currentUserId: 'player_1',
              nowOverride: fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مركز شباب قرية أبودشيشة'), findsOneWidget);
      expect(find.text('حجز الملعب ⚽'), findsOneWidget);
      expect(find.text('حجوزاتي 📅'), findsOneWidget);
      expect(find.text('عن المركز 🏛️'), findsOneWidget);

      // الساعة 18 تظهر محجوزة باسم الفريق
      await tester.ensureVisible(find.byKey(const Key('pitch-slot-18')));
      expect(find.text('محجوز — فريق الصقور'), findsOneWidget);

      // الساعة 19 متاحة للحجز
      await tester.ensureVisible(find.byKey(const Key('pitch-slot-19')));
      await tester.tap(find.byKey(const Key('pitch-slot-19')));
      await tester.pumpAndSettle();

      // الخطوة 1 من نافذة الحجز
      expect(find.text('حجز ملعب كرة القدم ⚽'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الفريق أو المجموعة (اختياري)'),
        'شباب القرية',
      );
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      // الخطوة 2: البيانات والتأكيد
      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الكابتن / الحاجز *'),
        'علي حسن',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'رقم الهاتف للتواصل *'),
        '01012345678',
      );
      await tester.tap(find.text('تأكيد حجز الملعب ⚽'));
      await tester.pumpAndSettle();

      expect(find.text('تم حجز الملعب بنجاح! ⚽'), findsOneWidget);
      expect(find.text('رقم الحجز: YC-20261202-19'), findsOneWidget);
    });
  });
}
