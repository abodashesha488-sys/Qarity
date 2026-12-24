import 'package:flutter_test/flutter_test.dart';
import 'package:qurity/services/remote_push_service.dart';

void main() {
  group('PushSendResult — حامل نتيجة الإرسال', () {
    test('يُنشأ مع الحالة والرمز ونص الخطأ', () {
      final result = const PushSendResult(PushSendStatus.sent,
          statusCode: 200);
      expect(result.status, PushSendStatus.sent);
      expect(result.statusCode, 200);
      expect(result.workerError, isNull);
      expect(result.isSent, isTrue);
    });

    test('isSent يعيد true فقط للحالة sent', () {
      final sent = const PushSendResult(PushSendStatus.sent);
      final failed = const PushSendResult(PushSendStatus.serverFailed);
      expect(sent.isSent, isTrue);
      expect(failed.isSent, isFalse);
    });

    test('حالة serverFailed تحمل رمز الخطأ من العامل', () {
      final result = const PushSendResult(PushSendStatus.serverFailed,
          statusCode: 200, workerError: 'fcm_failed');
      expect(result.workerError, 'fcm_failed');
      expect(result.isSent, isFalse);
    });

    test('حالة rejected carry 401/403', () {
      final result = const PushSendResult(PushSendStatus.rejected,
          statusCode: 403, workerError: 'forbidden_role');
      expect(result.statusCode, 403);
      expect(result.workerError, 'forbidden_role');
    });

    test('حالة badRequest carry 400', () {
      final result = const PushSendResult(PushSendStatus.badRequest,
          statusCode: 400, workerError: 'invalid_topic');
      expect(result.statusCode, 400);
      expect(result.workerError, 'invalid_topic');
    });
  });

  group('PushSendStatus — جميع الحالات معرفة', () {
    test('sent case معرفة', () {
      expect(PushSendStatus.sent, PushSendStatus.sent);
    });

    test('noEndpoint case معرفة', () {
      expect(PushSendStatus.noEndpoint, PushSendStatus.noEndpoint);
    });

    test('noSession case معرفة', () {
      expect(PushSendStatus.noSession, PushSendStatus.noSession);
    });

    test('timeout case معرفة', () {
      expect(PushSendStatus.timeout, PushSendStatus.timeout);
    });

    test('network case معرفة', () {
      expect(PushSendStatus.network, PushSendStatus.network);
    });

    test('rejected case معرفة', () {
      expect(PushSendStatus.rejected, PushSendStatus.rejected);
    });

    test('badRequest case معرفة', () {
      expect(PushSendStatus.badRequest, PushSendStatus.badRequest);
    });

    test('serverFailed case معرفة', () {
      expect(PushSendStatus.serverFailed, PushSendStatus.serverFailed);
    });

    test('badResponse case معرفة', () {
      expect(PushSendStatus.badResponse, PushSendStatus.badResponse);
    });
  });

  group('RemotePushService — الثوابت والتكوينات العامة', () {
    test('نقطة النهاية الافتراضية مضبوطة', () {
      expect(RemotePushService.endpoint, isNotEmpty);
      expect(RemotePushService.endpoint, contains('api/push'));
    });
  });
}
