import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/services/admin_service.dart';

void main() {
  group('AdminService - هيكلية أمان الإجراءات الإدارية', () {
    late FakeFirebaseFirestore fs;
    late AdminService service;

    setUp(() {
      fs = FakeFirebaseFirestore();
      service = AdminService.withFirestore(fs);
    });

    test('service يُنشأ مع Firestore مزيف بدون أخطاء', () {
      // when
      expect(service, isNotNull);
    });

    test('getStatistics يعيد Future<Map<String, dynamic>>', () {
      // when
      final future = service.getStatistics();

      // then
      expect(future, isA<Future<Map<String, dynamic>>>());
    });

    test('fetchPendingCounts يعيد Future<Map<String, int>>', () {
      // when
      final future = service.fetchPendingCounts();

      // then
      expect(future, isA<Future<Map<String, int>>>());
    });

    test('isGeneralAdminUser يعيد Future<bool>', () {
      // given
      final uid = 'test_uid_123';

      // when
      final future = service.isGeneralAdminUser(uid);

      // then
      expect(future, isA<Future<bool>>());
    });

    test('isAdminUser يعيد Future<bool>', () {
      // given
      final uid = 'test_uid_123';

      // when
      final future = service.isAdminUser(uid);

      // then
      expect(future, isA<Future<bool>>());
    });
  });
}
