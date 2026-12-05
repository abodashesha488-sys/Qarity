import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/features/village/educational_institution_screen.dart';
import 'package:qurity/features/village/village_facilities_screen.dart';
import 'package:qurity/models/data_models.dart';
import 'package:qurity/models/institution_archive_model.dart';
import 'package:qurity/models/institution_honor_model.dart';
import 'package:qurity/models/village_content_models.dart';
import 'package:qurity/services/institution_archive_service.dart';
import 'package:qurity/services/institution_educational_service.dart';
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
      final eduService = InstitutionEducationalService(firestore: db);

      await contentService.saveInstitution(
        const VillageInstitution(
          name: 'مدرسة أبودشيشة الابتدائية المشتركة',
          type: InstitutionType.schools,
          stage: 'ابتدائي',
          supervisor: 'أ. محمود السيد',
          phone: '01055556666',
          deputyName: 'أ. خالد علي',
          deputyPhone: '01011112222',
          facultyMembers: [
            EducationalStaffMember(
              name: 'أ. سارة أحمد',
              roleTitle: 'معلم أول',
              subject: 'اللغة العربية',
              phone: '01033334444',
            ),
          ],
          workingHours: '٧:٣٠ ص - ١:٣٠ م',
          capacity: '12 فصلاً',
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
              educationalService: eduService,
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
      expect(find.text('مدير المدرسة'), findsOneWidget);
      expect(find.text('وكيل المدرسة'), findsOneWidget);
      expect(find.text('أ. خالد علي'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('أ. سارة أحمد'), findsOneWidget);
      expect(find.text('اتصال: 01055556666'), findsOneWidget);
      expect(find.textContaining('أرشيف المنشأة'), findsOneWidget);
      expect(find.textContaining('لوحة المتفوقين'), findsOneWidget);
    });

    testWidgets(
        'preserves Azhar terminology (شيخ المعهد / وكيل المعهد / المعلمون والشيوخ) and renders honor roll tab',
        (tester) async {
      final db = FakeFirebaseFirestore();
      final contentService = VillageContentService(db);
      final archiveService = InstitutionArchiveService(firestore: db);
      final eduService = InstitutionEducationalService(firestore: db);

      await eduService.addHonor(
        const InstitutionHonorItem(
          institutionId: 'azhar_1',
          institutionName: 'معهد أبودشيشة الأزهري',
          facilityType: InstitutionType.azhar,
          studentName: 'أحمد محمد علي',
          gradeLevel: 'الثالث الإعدادي الأزهري',
          academicYear: '2025',
          monthOrTerm: 'الترم الثاني',
          score: '490 / 500',
          percentage: '98%',
          rank: 'الأول على المعهد',
        ),
      );

      final azharFacility =
          kVillageFacilities.firstWhere((f) => f.id == 'azhar_institutes');

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: EducationalBranchDetailScreen(
              facility: azharFacility,
              branch: const VillageInstitution(
                id: 'azhar_1',
                name: 'معهد أبودشيشة الأزهري',
                type: InstitutionType.azhar,
                stage: 'إعدادي أزهري',
                supervisor: 'الشيخ عبد الرحمن',
                phone: '01099998888',
                deputyName: 'الشيخ مصطفى',
                deputyPhone: '01077776666',
                facultyMembers: [
                  EducationalStaffMember(
                    name: 'الشيخ حسن',
                    roleTitle: 'معلم قرآن',
                    subject: 'التجويد والقراءات',
                  ),
                ],
              ),
              contentService: contentService,
              archiveService: archiveService,
              educationalService: eduService,
              isAdminOverride: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('شيخ المعهد'), findsOneWidget);
      expect(find.text('وكيل المعهد'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('المعلمون والشيوخ وهيئة التدريس'), findsOneWidget);

      await tester.tap(find.textContaining('لوحة المتفوقين'));
      await tester.pumpAndSettle();

      expect(find.text('أحمد محمد علي'), findsOneWidget);
      expect(find.text('📊 98%'), findsOneWidget);
      expect(find.text('📅 2025'), findsOneWidget);
    });
  });

  group('InstitutionEducationalService & UserModel Tests', () {
    test('retains honors across years and supports inquiry + admin reply',
        () async {
      final db = FakeFirebaseFirestore();
      final eduService = InstitutionEducationalService(firestore: db);

      await eduService.addHonor(
        const InstitutionHonorItem(
          institutionId: 'school_1',
          institutionName: 'مدرسة القرية',
          facilityType: InstitutionType.schools,
          studentName: 'سلمى إبراهيم',
          gradeLevel: 'السادس الابتدائي',
          academicYear: '2024',
          monthOrTerm: 'نهاية العام',
          score: '295 / 300',
          percentage: '98.3%',
        ),
      );
      await eduService.addHonor(
        const InstitutionHonorItem(
          institutionId: 'school_1',
          institutionName: 'مدرسة القرية',
          facilityType: InstitutionType.schools,
          studentName: 'عمر محمود',
          gradeLevel: 'السادس الابتدائي',
          academicYear: '2026',
          monthOrTerm: 'فبراير',
          score: '99 / 100',
          percentage: '99%',
        ),
      );

      final honors = await eduService.watchHonors('school_1').first;
      expect(honors.length, 2);
      expect(honors.map((h) => h.academicYear), containsAll(['2024', '2026']));

      await db.collection('users').doc('inst_admin_1').set({
        'role': 'institution_admin',
        'roles': ['institution_admin'],
        'managedInstitutionIds': ['school_1'],
      });

      final inqId = await eduService.submitInquiry(
        const InstitutionInquiryItem(
          institutionId: 'school_1',
          institutionName: 'مدرسة القرية',
          facilityType: InstitutionType.schools,
          userId: 'parent_1',
          userName: 'ولي أمر',
          message: 'متى موعد التقديم؟',
        ),
      );

      final adminNotifs = await db
          .collection('notifications')
          .where('userId', isEqualTo: 'inst_admin_1')
          .get();
      expect(adminNotifs.docs.length, 1);
      expect(adminNotifs.docs.first.data()['type'], 'institution_inquiry');

      final allInq = await eduService.watchAllInquiries('school_1').first;
      expect(allInq.length, 1);
      expect(allInq.first.id, inqId);

      await eduService.replyToInquiry(
        inquiry: allInq.first,
        replyText: 'التقديم يبدأ يوم الأحد القادم',
        repliedByUid: 'inst_admin_1',
      );

      final myInq =
          await eduService.watchMyInquiries('school_1', 'parent_1').first;
      expect(myInq.first.isReplied, isTrue);
      expect(myInq.first.reply, 'التقديم يبدأ يوم الأحد القادم');

      final notifs = await db
          .collection('notifications')
          .where('userId', isEqualTo: 'parent_1')
          .get();
      expect(notifs.docs.length, 1);
    });

    test('UserModel serializes managedInstitutionIds for institution_admin', () {
      final user = UserModel.fromJson({
        'name': 'مدير مدرسة',
        'email': 'principal@qarity.app',
        'role': 'institution_admin',
        'roles': ['institution_admin'],
        'managedInstitutionIds': ['school_1', 'school_2'],
      }, 'u1');

      expect(user.hasRole('institution_admin'), isTrue);
      expect(user.managedInstitutionIds, ['school_1', 'school_2']);
      expect(user.toJson()['managedInstitutionIds'], ['school_1', 'school_2']);
    });
  });
}
