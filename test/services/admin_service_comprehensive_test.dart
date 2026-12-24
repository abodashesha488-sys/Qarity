import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/services/admin_service.dart';
import 'package:qurity/services/cache_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheService.clearAll();
  });

  setUp(() async {
    await CacheService.clearAll();
  });

  group('AdminService — العمليات الأساسية مع Firebase وهمي', () {
    late FakeFirebaseFirestore fs;
    late AdminService service;

    setUp(() {
      fs = FakeFirebaseFirestore();
      service = AdminService.withFirestore(fs);
    });

    test('يُنشأ idéal مع Firestore وهمي', () {
      expect(service, isNotNull);
    });

    test('getStatistics يعيد خريطة بعداد المجموعات', () async {
      await fs.collection('users').add({'role': 'user'});
      await fs.collection('news').add({'title': 'خبر test', 'isApproved': true});
      await fs
          .collection('market_products')
          .add({'name': 'منتج test', 'isApproved': true});

      final stats = await service.getStatistics();
      expect(stats, isA<Map<String, int>>());
      expect(stats.containsKey('users'), isTrue);
      expect(stats.containsKey('news'), isTrue);
      expect(stats.containsKey('market_products'), isTrue);
      expect(stats['users'], greaterThanOrEqualTo(1));
      expect(stats['news'], greaterThanOrEqualTo(1));
    });

    test('fetchPendingCounts يعيد عدادات للمجموعات', () async {
      await fs.collection('news').add({'isApproved': false});
      await fs.collection('news').add({'isApproved': false});
      await fs.collection('market_products').add({'isApproved': false});

      final counts = await service.fetchPendingCounts();
      expect(counts, isA<Map<String, int>>());
      expect(counts.containsKey('news'), isTrue);
      expect(counts['news'], greaterThanOrEqualTo(2));
    });

    test('isAdminUser يعيد false لمستخدم غير موجود', () async {
      final result = await service.isAdminUser('nonexistent_uid');
      expect(result, isFalse);
    });

    test('isAdminUser يعيد true لمستخدم role admin', () async {
      await fs.collection('users').doc('admin_uid').set({'role': 'admin'});
      final result = await service.isAdminUser('admin_uid');
      expect(result, isTrue);
    });

    test('isAdminUser يعيد true لمستخدم role assistant_admin', () async {
      await fs
          .collection('users')
          .doc('assistant_uid')
          .set({'role': 'assistant_admin'});
      final result = await service.isAdminUser('assistant_uid');
      expect(result, isTrue);
    });

    test('isGeneralAdminUser يعيد true فقط لـ role == admin', () async {
      await fs.collection('users').doc('admin_uid').set({'role': 'admin'});
      await fs.collection('users').doc('asst_uid').set(
          {'role': 'assistant_admin'});

      expect(await service.isGeneralAdminUser('admin_uid'), isTrue);
      expect(await service.isGeneralAdminUser('asst_uid'), isFalse);
    });

    test('isMedicalAdmin يعيد true لـ medical_admin/admin/assistant_admin', () async {
      await fs.collection('users').doc('medical_uid').set({'role': 'medical_admin'});
      await fs.collection('users').doc('admin_uid').set({'role': 'admin'});
      await fs.collection('users').doc('regular_uid').set({'role': 'user'});

      expect(await service.isMedicalAdmin('medical_uid'), isTrue);
      expect(await service.isMedicalAdmin('admin_uid'), isTrue);
      expect(await service.isMedicalAdmin('regular_uid'), isFalse);
    });

    test('isAgriculturalAdmin يعيد true لـ agricultural_admin', () async {
      await fs.collection('users').doc('agri_uid').set({'role': 'agricultural_admin'});
      expect(await service.isAgriculturalAdmin('agri_uid'), isTrue);
    });

    test('isLegalAdmin يعيد true لـ legal_admin', () async {
      await fs.collection('users').doc('legal_uid').set({'role': 'legal_admin'});
      expect(await service.isLegalAdmin('legal_uid'), isTrue);
    });

    test('isHeritageAdmin يعيد true لـ heritage_admin', () async {
      await fs.collection('users').doc('heritage_uid').set({'role': 'heritage_admin'});
      expect(await service.isHeritageAdmin('heritage_uid'), isTrue);
    });

    test('isCommercialAdmin يعيد true لـ commercial_admin', () async {
      await fs.collection('users').doc('commercial_uid').set({'role': 'commercial_admin'});
      expect(await service.isCommercialAdmin('commercial_uid'), isTrue);
    });

    test('isDeliveryAgent يعيد true لـ delivery_agent/commercial_admin/admin', () async {
      await fs.collection('users').doc('driver_uid').set({'role': 'delivery_agent'});
      expect(await service.isDeliveryAgent('driver_uid'), isTrue);
    });

    test('getPendingNewsStream يعيد تدفق للأخبار المعلّقة', () async {
      await fs.collection('news').add({'isApproved': false, 'title': 'معلق 1'});
      await fs.collection('news').add({'isApproved': true, 'title': 'معتمد'});

      final stream = service.getPendingNewsStream();
      final docs = await stream.first;
      expect(docs.length, 1);
      expect(docs[0]['title'], 'معلق 1');
    });

    test('getApprovedNewsStream يعيد تدفق للأخبار المعتمدة فقط', () async {
      await fs.collection('news').add({'isApproved': false, 'title': 'معلق'});
      await fs.collection('news').add({'isApproved': true, 'title': 'معتمد'});

      final stream = service.getApprovedNewsStream();
      final docs = await stream.first;
      expect(docs.length, 1);
      expect(docs[0]['title'], 'معتمد');
    });

    test('allPendingStream يدمج عدة مجموعات مع وسم المصدر', () async {
      await fs.collection('buy_requests').add({
        'isApproved': false,
        'title': 'طلب معلق',
        'userId': 'user1',
      });
      await fs.collection('donations').add({
        'isApproved': false,
        'name': 'تبرع معلق',
        'userId': 'user1',
      });

      final stream = service.allPendingStream(['buy_requests', 'donations']);
      final docs = await stream.skipWhile((d) => d.isEmpty).first;
      expect(docs.isNotEmpty, isTrue);
      // التحقق من وجود وسم المصدر على الأقل لواحد من الوثائق
      final hasCollectionField = docs.any((d) => d.containsKey('_collection'));
      expect(hasCollectionField, isTrue);
    });

    test('إحصاءات المناسبات تعمل بشكل صحيح', () async {
      await fs.collection('occasions').add({
        'title': 'مناسبة 1',
        'isApproved': true,
        'createdAt': Timestamp.now(),
      });

      final stats = await service.getOccasionsStats();
      expect(stats.length, 1);
      expect(stats[0]['title'], 'مناسبة 1');
    });

    test('إحصاءات أفضل المنتجات تعمل بشكل صحيح', () async {
      await fs.collection('market_products').add({
        'name': 'منتج 1',
        'isApproved': true,
        'createdAt': Timestamp.now(),
      });

      final products = await service.getTopProducts();
      expect(products.length, 1);
      expect(products[0]['name'], 'منتج 1');
    });

    test('getAllUsersStream يعيد كل المستخدمين مرتبين', () async {
      await fs.collection('users').doc('u1').set({
        'name': 'أحمد',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(1000),
      });
      await fs.collection('users').doc('u2').set({
        'name': 'سارة',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(2000),
      });

      final stream = service.getAllUsersStream();
      final users = await stream.first;
      expect(users.length, 2);
      expect(users[0]['name'], 'سارة');
      expect(users[1]['name'], 'أحمد');
    });
  });

  group('AdminService — validation للبيانات المدخلة', () {
    late FakeFirebaseFirestore fs;
    late AdminService service;

    setUp(() {
      fs = FakeFirebaseFirestore();
      service = AdminService.withFirestore(fs);
    });

    test('approveItem يرمي استثناء عند معرف فارغ', () async {
      expect(() => service.approveItem('', 'doc1'), throwsA(isA<Exception>()));
      expect(() => service.approveItem('news', ''), throwsA(isA<Exception>()));
    });

    test('rejectItem يرمي استثناء عند معرف فارغ', () async {
      expect(() => service.rejectItem('', 'doc1'), throwsA(isA<Exception>()));
      expect(() => service.rejectItem('news', ''), throwsA(isA<Exception>()));
    });

    test('deleteItem يرمي استثناء عند معرف فارغ', () async {
      expect(() => service.deleteItem('', 'doc1'), throwsA(isA<Exception>()));
      expect(() => service.deleteItem('news', ''), throwsA(isA<Exception>()));
    });
  });
}
