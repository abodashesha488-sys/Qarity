import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/features/village/specialized_facility_screen.dart';
import 'package:qurity/features/village/village_facilities_screen.dart';
import 'package:qurity/models/institution_archive_model.dart';
import 'package:qurity/models/village_content_models.dart';
import 'package:qurity/services/institution_archive_service.dart';
import 'package:qurity/services/village_content_service.dart';

void main() {
  group('VillageFacilitiesScreen Cover Photo & Grid Tests', () {
    testWidgets('renders all 8 facility tiles and shows admin photo button when admin',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = FakeFirebaseFirestore();
      await db
          .collection('village_institutions')
          .doc('facility_meta_health_unit')
          .set({'imageUrl': 'https://example.com/health.jpg'});

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: VillageFacilitiesScreen(
              firestoreOverride: db,
              isAdminOverride: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('صروح ومنشآت قرية أبودشيشة'), findsOneWidget);
      expect(find.byTooltip('إدارة صور خلفيات المنشآت'), findsOneWidget);

      for (final f in kVillageFacilities) {
        expect(find.byKey(Key('facility-tile-${f.id}')), findsOneWidget);
      }
    });
  });

  group('SpecializedFacilityScreen Identity Tests', () {
    testWidgets('renders health_unit with specialized medical banner and records',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final contentService = VillageContentService(db);
      await contentService.saveInstitution(
        const VillageInstitution(
          name: 'عيادة طب الأسرة',
          type: InstitutionType.health,
          supervisor: 'د. سارة محمد',
          phone: '01011223344',
          facultyMembers: [
            EducationalStaffMember(
              name: 'د. أحمد حسن',
              roleTitle: 'أخصائي باطنة',
              subject: 'السبت والأحد 9 ص - 2 م',
              phone: '01099887766',
            ),
            EducationalStaffMember(
              name: 'د. منى علي',
              roleTitle: 'طب الأسرة',
              subject: 'الاثنين والثلاثاء 9 ص - 2 م',
            ),
          ],
        ),
      );

      final facility =
          kVillageFacilities.firstWhere((f) => f.id == 'health_unit');

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SpecializedFacilityScreen(
              facility: facility,
              contentService: contentService,
              firestoreOverride: db,
              isAdminOverride: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الوحدة الصحية'), findsWidgets);
      expect(find.text('عن الوحدة'), findsOneWidget);
      expect(find.text('القوافل والأرشيف'), findsOneWidget);
      expect(find.text('رعاية صحية أولية وطوارئ'), findsOneWidget);

      await tester.tap(find.text('الأقسام والأطباء (1)'));
      await tester.pumpAndSettle();
      expect(find.text('عيادة طب الأسرة'), findsOneWidget);
      expect(find.text('د. أحمد حسن'), findsOneWidget);
      expect(find.text('د. منى علي'), findsOneWidget);
    });

    testWidgets('renders post_office with hotline banner and office-only announcements',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final facility =
          kVillageFacilities.firstWhere((f) => f.id == 'post_office');

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SpecializedFacilityScreen(
              facility: facility,
              firestoreOverride: db,
              isAdminOverride: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الخدمات البريدية'), findsOneWidget);
      expect(find.text('الخط الساخن للبريد المصري: 16789'), findsOneWidget);
      expect(find.text('إعلانات المكتب'), findsOneWidget);

      await tester.tap(find.text('إعلانات المكتب'));
      await tester.pumpAndSettle();
      expect(find.text('صور تذكارية'), findsNothing);
    });

    testWidgets(
        'renders agricultural_coop board of directors and warehouse tab with prices',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final contentService = VillageContentService(db);

      await db
          .collection('village_institutions')
          .doc('facility_meta_agricultural_coop')
          .set({
        'directorName': 'م. عادل عبد الله',
        'directorPhone': '01044445555',
        'deputyName': 'أ. فؤاد حسن',
        'staffMembers': [
          {
            'name': 'م. محمد سعيد',
            'roleTitle': 'عضو مجلس إدارة',
            'subject': 'مكافحة الآفات',
            'phone': '01022223333',
          },
        ],
      });

      await contentService.saveInstitution(
        const VillageInstitution(
          name: 'سماد يوريا 46%',
          type: InstitutionType.agri,
          fees: '250 ج.م',
          capacity: '50 شيكارة',
        ),
      );

      final agriFacility =
          kVillageFacilities.firstWhere((f) => f.id == 'agricultural_coop');

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SpecializedFacilityScreen(
              facility: agriFacility,
              contentService: contentService,
              firestoreOverride: db,
              isAdminOverride: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مجلس الإدارة'), findsOneWidget);
      expect(find.text('رئيس مجلس الإدارة'), findsOneWidget);
      expect(find.text('م. عادل عبد الله'), findsOneWidget);
      expect(find.text('نائب رئيس مجلس الإدارة'), findsOneWidget);
      expect(find.text('أعضاء مجلس الإدارة'), findsOneWidget);
      expect(find.text('المخزن (1)'), findsOneWidget);

      await tester.tap(find.text('المخزن (1)'));
      await tester.pumpAndSettle();

      expect(find.text('سماد يوريا 46%'), findsOneWidget);
      expect(find.text('السعر: 250 ج.م'), findsOneWidget);
    });

    testWidgets('renders mosques cards and opens per-mosque detail with archive',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final contentService = VillageContentService(db);
      final archiveService = InstitutionArchiveService(firestore: db);

      await contentService.saveInstitution(
        const VillageInstitution(
          id: 'mosque_1',
          name: 'المسجد الكبير',
          type: InstitutionType.mosque,
          supervisor: 'الشيخ أحمد',
          location: 'وسط القرية',
        ),
      );
      await archiveService.addArchiveItem(
        const InstitutionArchiveItem(
          institutionId: 'mosque_1',
          institutionName: 'المسجد الكبير',
          facilityType: InstitutionType.mosque,
          title: 'صورة المسجد بعد التجديد',
        ),
      );

      final mosqueFacility =
          kVillageFacilities.firstWhere((f) => f.id == 'mosques');

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SpecializedFacilityScreen(
              facility: mosqueFacility,
              contentService: contentService,
              archiveService: archiveService,
              firestoreOverride: db,
              isAdminOverride: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('المسجد الكبير'), findsOneWidget);
      await tester.tap(find.text('المسجد الكبير'));
      await tester.pumpAndSettle();

      expect(find.text('بيانات المسجد'), findsOneWidget);
      expect(find.text('أرشيف المسجد'), findsOneWidget);

      await tester.tap(find.text('أرشيف المسجد'));
      await tester.pumpAndSettle();
      expect(find.text('صورة المسجد بعد التجديد'), findsOneWidget);
    });
  });
}
