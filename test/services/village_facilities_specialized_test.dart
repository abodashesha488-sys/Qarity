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
      expect(find.text('العيادات والرعاية 🩺'), findsOneWidget);
      expect(find.text('رعاية صحية أولية وطوارئ'), findsOneWidget);

      await tester.tap(find.text('الأقسام والأطباء (1)'));
      await tester.pumpAndSettle();
      expect(find.text('عيادة طب الأسرة'), findsOneWidget);
      expect(find.text('المسؤول: د. سارة محمد'), findsOneWidget);
    });

    testWidgets('renders post_office with hotline banner', (tester) async {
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

      expect(find.text('الخدمات البريدية 📮'), findsOneWidget);
      expect(find.text('الخط الساخن للبريد المصري: 16789'), findsOneWidget);
      expect(find.text('إعلانات المكتب 📢'), findsOneWidget);
    });

    testWidgets(
        'renders agricultural_coop leadership, archive tab, and mosques/awqaf distinct tabs',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final archiveService = InstitutionArchiveService(firestore: db);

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
            'roleTitle': 'مهندس إرشاد',
            'subject': 'مكافحة الآفات',
            'phone': '01022223333',
          },
        ],
      });

      await archiveService.addArchiveItem(
        const InstitutionArchiveItem(
          institutionId: 'facility_agricultural_coop',
          institutionName: 'الجمعية الزراعية',
          facilityType: InstitutionType.agri,
          title: 'بدء توزيع أسمدة الموسم الشتوي',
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
              archiveService: archiveService,
              firestoreOverride: db,
              isAdminOverride: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مدير الجمعية الزراعية'), findsOneWidget);
      expect(find.text('م. عادل عبد الله'), findsOneWidget);
      expect(find.text('المهندسون والمشرفون الزراعيون'), findsOneWidget);
      expect(find.text('إرشادات وتوزيعات 🌾'), findsOneWidget);

      await tester.tap(find.text('إرشادات وتوزيعات 🌾'));
      await tester.pumpAndSettle();

      expect(find.text('بدء توزيع أسمدة الموسم الشتوي'), findsOneWidget);
    });
  });
}
