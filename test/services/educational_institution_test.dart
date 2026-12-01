import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/features/village/educational_institution_screen.dart';
import 'package:qurity/features/village/village_facilities_screen.dart';
import 'package:qurity/models/institution_archive_model.dart';
import 'package:qurity/models/village_content_models.dart';
import 'package:qurity/services/institution_archive_service.dart';
import 'package:qurity/services/village_content_service.dart';

void main() {
  group('InstitutionArchiveService Tests', () {
    test('stores and filters memorial photos and events per branch and facility type',
        () async {
      final db = FakeFirebaseFirestore();
      final archiveService = InstitutionArchiveService(firestore: db);

      await archiveService.addArchiveItem(
        const InstitutionArchiveItem(
          institutionId: 'school_1',
          institutionName: 'مدرسة أبودشيشة الابتدائية',
          facilityType: InstitutionType.schools,
          title: 'حفل تكريم المتفوقين',
          category: InstitutionArchiveCategory.honors,
          eventDate: '2026-05-10',
        ),
      );

      await archiveService.addArchiveItem(
        const InstitutionArchiveItem(
          institutionId: 'azhar_1',
          institutionName: 'معهد أبودشيشة الأزهري',
          facilityType: InstitutionType.azhar,
          title: 'مسابقة القرآن الكريم',
          category: InstitutionArchiveCategory.event,
          eventDate: '2026-04-02',
        ),
      );

      final schoolArchives =
          await archiveService.watchByFacilityType(InstitutionType.schools).first;
      expect(schoolArchives.length, 1);
      expect(schoolArchives.first.title, 'حفل تكريم المتفوقين');

      final branchArchives =
          await archiveService.watchByInstitution('azhar_1').first;
      expect(branchArchives.length, 1);
      expect(branchArchives.first.title, 'مسابقة القرآن الكريم');
    });
  });

  group('EducationalInstitutionScreen UI Tests', () {
    testWidgets(
        'converts existing village_institutions records into sub-facilities and opens branch detail with archive',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final contentService = VillageContentService(db);
      final archiveService = InstitutionArchiveService(firestore: db);

      await contentService.saveInstitution(
        const VillageInstitution(
          name: 'مدرسة أبودشيشة الابتدائية المشتركة',
          type: InstitutionType.schools,
          stage: 'ابتدائي',
          supervisor: 'أ. محمود السيد',
          phone: '01055556666',
          workingHours: '٧:٣٠ ص - ١:٣٠ م',
          location: 'مجمع المدارس',
          description: 'مدرسة ابتدائية تخدم أبناء القرية.',
        ),
      );

      final schoolsFacility =
          kVillageFacilities.firstWhere((f) => f.id == 'schools');

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: EducationalInstitutionScreen(
              facility: schoolsFacility,
              contentService: contentService,
              archiveService: archiveService,
              isAdminOverride: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مدارس القرية'), findsWidgets);
      expect(find.text('مدرسة أبودشيشة الابتدائية المشتركة'), findsOneWidget);
      expect(find.text('ابتدائي'), findsWidgets);
      expect(find.text('الإدارة: أ. محمود السيد'), findsOneWidget);

      // فتح ملف المنشأة الفرعية وأرشيفها
      await tester.tap(find.text('الملف والأرشيف'));
      await tester.pumpAndSettle();

      expect(find.text('البيانات والتواصل 📋'), findsOneWidget);
      expect(find.text('اتصال: 01055556666'), findsOneWidget);
      expect(find.textContaining('أرشيف المنشأة'), findsOneWidget);
    });
  });
}
