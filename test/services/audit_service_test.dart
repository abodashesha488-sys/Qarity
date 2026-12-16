import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/services/audit_service.dart';

void main() {
  group('AuditService - هيكلية تسجيل وقراءة سجلات التدقيق', () {
    late FakeFirebaseFirestore fs;
    late AuditService service;

    setUp(() {
      fs = FakeFirebaseFirestore();
      service = AuditService(fs);
    });

    test('service يُنشأ مع Firestore مزيف بدون أخطاء', () {
      // when
      expect(service, isNotNull);
    });

    test('getAuditLog يعيد Stream يمكن الاشتراك فيه', () {
      // when
      final stream = service.getAuditLog();

      // then
      expect(stream, isA<Stream>());
    });

    test('getAuditCount يعيد Future<int>', () {
      // when
      final future = service.getAuditCount();

      // then
      expect(future, isA<Future<int>>());
    });
  });
}
