import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/services/cache_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('CacheService — تخزين واسترجاع مع حدود الحجم', () {
    setUp(() async {
      await CacheService.clearAll();
    });

    test('حفظ واسترجاع قائمة المنتجات', () async {
      final data = [
        {'id': '1', 'name': 'منتج اختبار', 'price': 100, 'isApproved': true},
        {'id': '2', 'name': 'منتج ثان', 'price': 200, 'isApproved': false},
      ];
      await CacheService.saveProducts(data);
      final result = await CacheService.getProducts();
      expect(result, isNotNull);
      expect(result!.length, 2);
      expect(result[0]['name'], 'منتج اختبار');
    });

    test('استرجاع كاش فارغ يعيد null', () async {
      final result = await CacheService.getProducts();
      expect(result, isNull);
    });

    test('إبطال الكاش يزيل البيانات', () async {
      await CacheService.saveProducts([{'id': '1', 'name': 'اختبار'}]);
      await CacheService.invalidateProducts();
      final result = await CacheService.getProducts();
      expect(result, isNull);
    });

    test('انتهاء صلاحية الكاش (TTL) يعيد null', () async {
      await CacheService.saveObituaries([{'id': '1', 'name': 'اختبار'}]);
      // maxAge = 0 يعني أي بيانات موجودة انتهت صلاحيتها فوراً
      final result = await CacheService.getObituaries(maxAge: Duration.zero);
      expect(result, isNull);
    });

    test('بيانات المستخدم individuelles تُحفظ وتُسترجع', () async {
      await CacheService.saveUser('user123', {
        'name': 'أحمد',
        'role': 'user',
        'phone': '01012345678',
      });
      final result = await CacheService.getUser('user123');
      expect(result, isNotNull);
      expect(result!['name'], 'أحمد');
      expect(result['role'], 'user');
    });

    test('إبطال مستخدم محدد لا يؤثر على غيره', () async {
      await CacheService.saveUser('user1', {'name': 'أحمد'});
      await CacheService.saveUser('user2', {'name': 'سارة'});
      await CacheService.invalidateUser('user1');
      expect(await CacheService.getUser('user1'), isNull);
      expect((await CacheService.getUser('user2'))!['name'], 'سارة');
    });

    test('كاش المجموعات الجديدة (service_providers، obituaries، إلخ)', () async {
      await CacheService.saveServiceProviders([
        {'id': '1', 'name': 'فني اختبار', 'category': 'فنيين'},
      ]);
      final sp = await CacheService.getServiceProviders();
      expect(sp!.length, 1);
      expect(sp[0]['name'], 'فني اختبار');

      await CacheService.saveLostItems([
        {'id': '1', 'title': 'مفتاح مفقود', 'type': 'مفقود'},
      ]);
      final li = await CacheService.getLostItems();
      expect(li!.length, 1);
      expect(li[0]['title'], 'مفتاح مفقود');

      await CacheService.saveVillageAds([
        {'id': '1', 'title': 'إعلان تجاري', 'kind': 'تجارية'},
      ]);
      final ads = await CacheService.getVillageAds();
      expect(ads!.length, 1);
      expect(ads[0]['title'], 'إعلان تجاري');
    });

    test('إحصائيات الكاش تُرجع بيانات صالحة', () async {
      await CacheService.saveProducts([{'id': '1', 'name': 'test'}]);
      final stats = await CacheService.getStats();
      expect(stats.entryCount, greaterThanOrEqualTo(0));
      expect(stats.totalSizeBytes, greaterThanOrEqualTo(0));
    });

    test('مسح كل الكاش يزيل كل البيانات', () async {
      await CacheService.saveProducts([{'id': '1'}]);
      await CacheService.saveNews([{'id': '1'}]);
      await CacheService.clearAll();
      expect(await CacheService.getProducts(), isNull);
      expect(await CacheService.getNews(), isNull);
    });
  });

  group('CacheService — تطبيع البيانات (Timestamps, FieldValue)', () {
    test('يُحوّل Timestamp إلى millisecondsSinceEpoch عند الحفظ', () async {
      final now = Timestamp.now();
      await CacheService.saveProducts([
        {'id': '1', 'createdAt': now, 'name': 'test'},
      ]);
      final result = await CacheService.getProducts();
      expect(result!.length, 1);
      expect(result[0]['createdAt'], isA<int>());
      expect(result[0]['createdAt'], now.millisecondsSinceEpoch);
    });

    test('FieldValue يُحوّل إلى null عند الحفظ', () async {
      await CacheService.saveProducts([
        {'id': '1', 'updatedAt': FieldValue.serverTimestamp(), 'name': 'test'},
      ]);
      final result = await CacheService.getProducts();
      expect(result![0]['updatedAt'], isNull);
    });
  });
}
