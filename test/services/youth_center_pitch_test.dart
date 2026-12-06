import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/features/village/youth_center_screen.dart';
import 'package:qurity/models/pitch_booking_model.dart';
import 'package:qurity/models/youth_center_models.dart';
import 'package:qurity/services/pitch_booking_service.dart';
import 'package:qurity/services/youth_center_service.dart';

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
      expect(second.status, PitchBookingStatus.pending);
      await service.adminApproveBooking(second);
      final approvedSnap = await service.watchBookingsForDate('2026-12-05').first;
      expect(approvedSnap.first.status, PitchBookingStatus.confirmed);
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
      final youthService = YouthCenterService(firestore: db);
      final fixedNow = DateTime(2026, 12, 2, 10);

      await service.updateSettings(
        const PitchSettings(
          boardMembers: [
            BoardMember(
              name: 'أ. طارق السعيد',
              roleTitle: 'رئيس مجلس الإدارة',
              phone: '01088887777',
            ),
          ],
        ),
      );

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
              youthCenterService: youthService,
              currentUserId: 'player_1',
              nowOverride: fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مركز شباب قرية أبودشيشة'), findsOneWidget);
      expect(find.text('عن المركز'), findsOneWidget);
      expect(find.text('الأرشيف'), findsOneWidget);
      expect(find.text('حجز الملعب'), findsOneWidget);
      expect(find.text('حجوزاتي'), findsOneWidget);

      // يبدأ بتبويب عن المركز ومجلس الإدارة
      expect(find.text('أ. طارق السعيد'), findsOneWidget);
      expect(find.text('رئيس مجلس الإدارة'), findsOneWidget);

      // الانتقال إلى تبويب حجز الملعب
      await tester.tap(find.text('حجز الملعب'));
      await tester.pumpAndSettle();

      // الخطوة 1: اختيار نوع الحجز (ساعة أو أكثر)
      expect(find.text('ساعة أو أكثر'), findsOneWidget);
      expect(find.text('موعد ثابت'), findsOneWidget);
      await tester.tap(find.text('ساعة أو أكثر'));
      await tester.pumpAndSettle();

      // الخطوة 2: اختيار التاريخ -> التالي لجدول الساعات
      await tester.ensureVisible(find.text('التالي: ساعات 2026-12-02'));
      await tester.tap(find.text('التالي: ساعات 2026-12-02'));
      await tester.pumpAndSettle();

      // الخطوة 3: جدول الساعات (18 بانتظار الموافقة، 19 متاحة)
      await tester.ensureVisible(find.byKey(const Key('pitch-slot-18')));
      expect(find.text('بانتظار الموافقة — فريق الصقور'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('pitch-slot-19')));
      await tester.tap(find.byKey(const Key('pitch-slot-19')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('التالي: بيانات الحاجز والتأكيد'));
      await tester.tap(find.text('التالي: بيانات الحاجز والتأكيد'));
      await tester.pumpAndSettle();

      // الخطوة 4: بيانات الحاجز والتأكيد
      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الحاجز / الكابتن *'),
        'علي حسن',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الحجز / الفريق (اختياري)'),
        'شباب القرية',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'رقم الهاتف للتواصل *'),
        '01012345678',
      );
      await tester.ensureVisible(find.text('تأكيد طلب الحجز ⚽'));
      await tester.tap(find.text('تأكيد طلب الحجز ⚽'));
      await tester.pumpAndSettle();

      expect(find.text('طلب حجز بانتظار موافقة الإدارة ⏳'), findsOneWidget);
      expect(find.text('YC-20261202-19'), findsOneWidget);
      expect(find.text('مشاركة عبر وسائل التواصل'), findsOneWidget);
    });
  });

  group('Batch Booking, Past Slot Guard & YouthCenterService Tests', () {
    test('books consecutive hours & multi-day slots atomically and rejects past slots',
        () async {
      final db = FakeFirebaseFirestore();
      final service = PitchBookingService(firestore: db);
      final fixedNow = DateTime(2026, 12, 2, 14);

      await db.collection('users').doc('sports_1').set({
        'role': 'sports_admin',
        'roles': ['sports_admin'],
      });

      // رفض حجز أكثر من 3 ساعات في نفس اليوم لمنع التخريب
      expect(
        () => service.bookSlotsBatch(
          slots: [
            (dateKey: '2026-12-03', hour: 15),
            (dateKey: '2026-12-03', hour: 16),
            (dateKey: '2026-12-03', hour: 17),
            (dateKey: '2026-12-03', hour: 18),
          ],
          userId: 'u1',
          userName: 'أحمد',
          userPhone: '01011112222',
          nowOverride: fixedNow,
        ),
        throwsA(isA<PitchSlotAlreadyBookedException>()),
      );

      // رفض ساعة فاتت في نفس اليوم
      expect(
        () => service.bookSlotsBatch(
          slots: [(dateKey: '2026-12-02', hour: 12)],
          userId: 'u1',
          userName: 'أحمد',
          userPhone: '01011112222',
          nowOverride: fixedNow,
        ),
        throwsA(isA<PitchSlotAlreadyBookedException>()),
      );

      // حجز ساعتين متتاليتين + يوم إضافي
      final created = await service.bookSlotsBatch(
        slots: [
          (dateKey: '2026-12-02', hour: 18),
          (dateKey: '2026-12-02', hour: 19),
          (dateKey: '2026-12-05', hour: 18),
        ],
        userId: 'u1',
        userName: 'أحمد',
        userPhone: '01011112222',
        nowOverride: fixedNow,
      );

      expect(created.length, 3);
      expect(created.first.groupBookingId, isNotEmpty);
      expect(created.first.status, PitchBookingStatus.pending);

      await service.adminApproveBooking(created.first);
      final pendingAfter = await service.watchPendingBookings().first;
      expect(pendingAfter.length, 2);

      final notifs = await db
          .collection('notifications')
          .where('userId', isEqualTo: 'sports_1')
          .get();
      expect(notifs.docs.length, 1);
      expect(notifs.docs.first.data()['type'], 'pitch_booking');
    });

    test('YouthCenterService manages archive and board inquiries with notifications',
        () async {
      final db = FakeFirebaseFirestore();
      final youthService = YouthCenterService(firestore: db);

      await db.collection('users').doc('sports_1').set({
        'role': 'sports_admin',
        'roles': ['sports_admin'],
      });

      await youthService.addArchiveItem(
        const YouthCenterArchiveItem(
          title: 'بطولة أبودشيشة الرمضانية',
          eventDate: '2026-03-20',
        ),
      );
      final arch = await youthService.watchArchive().first;
      expect(arch.length, 1);
      expect(arch.first.title, 'بطولة أبودشيشة الرمضانية');

      await youthService.submitInquiry(
        const YouthCenterInquiryItem(
          userId: 'u1',
          userName: 'محمد',
          inquiryType: 'مقترح',
          message: 'إقامة دورة للناشئين',
        ),
      );

      final inqs = await youthService.watchAllInquiries().first;
      expect(inqs.length, 1);

      final adminNotifs = await db
          .collection('notifications')
          .where('userId', isEqualTo: 'sports_1')
          .get();
      expect(adminNotifs.docs.length, 1);
      expect(adminNotifs.docs.first.data()['type'], 'youth_center_inquiry');

      await youthService.replyToInquiry(
        inquiry: inqs.first,
        replyText: 'فكرة ممتازة وسيتم دراستها في الاجتماع القادم',
        repliedByUid: 'sports_1',
      );
      final myInqs = await youthService.watchMyInquiries('u1').first;
      expect(myInqs.first.isReplied, isTrue);
    });
  });
}
