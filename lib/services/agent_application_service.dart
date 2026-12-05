import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/agent_application_model.dart';
import 'remote_push_service.dart';

/// خدمة التقدم للعمل كسائق أو مندوب توصيل ومراجعتها من لوحة التحكم مع الإشعارات.
class AgentApplicationService {
  AgentApplicationService({FirebaseFirestore? firestore})
      : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  static const String collection = 'agent_applications';

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  /// تقديم طلب جديد للعمل كسائق أو مندوب مع إخطار الإدارة وصاحب الطلب.
  Future<String> submitApplication({
    required String userId,
    required String userName,
    required String userPhone,
    required AgentJobRole desiredRole,
    String vehicleType = 'توك توك',
    String vehicleInfo = '',
    String notes = '',
  }) async {
    final db = _db;
    if (db == null) throw StateError('Firestore غير مهيأ');

    // منع تكرار الطلبات المعلقة لنفس المستخدم
    final existing = await db
        .collection(collection)
        .where('userId', isEqualTo: userId)
        .get();
    final hasPending = existing.docs.any(
      (d) => (d.data()['status'] as String?) == AgentApplicationStatus.pending.code,
    );
    if (hasPending) {
      throw StateError('لديك طلب انضمام قيد المراجعة بالفعل — انتظر رد الإدارة.');
    }

    final docRef = db.collection(collection).doc();
    final app = AgentApplication(
      id: docRef.id,
      userId: userId,
      userName: userName.trim(),
      userPhone: userPhone.trim(),
      desiredRole: desiredRole,
      vehicleType: vehicleType.trim(),
      vehicleInfo: vehicleInfo.trim(),
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );

    await docRef.set(app.toJson());

    // إشعار داخلي لصاحب الطلب بتأكيد التقديم
    await _writeInAppNotification(
      db: db,
      userId: userId,
      title: 'تم استلام طلب الانضمام 📩',
      body:
          'تم إرسال طلبك للعمل بصفة «${desiredRole.labelArabic}» إلى الإدارة للمراجعة.',
      type: 'agent_application_submitted',
    );

    // إخطار الإدارة بوجود طلب توظيف جديد
    unawaited(RemotePushService.notifyAdmins(collection));
    return docRef.id;
  }

  Stream<List<AgentApplication>> watchMyApplications(String userId) {
    final db = _db;
    if (db == null || userId.isEmpty) return Stream.value(const []);
    return db
        .collection(collection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => AgentApplication.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<AgentApplication>> watchAllApplications() {
    final db = _db;
    if (db == null) return Stream.value(const []);
    return db.collection(collection).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => AgentApplication.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// موافقة الإدارة على الطلب وتعيين المستخدم رسمياً كسائق/مندوب مع إرسال إشعار له.
  Future<void> approveApplication(
    AgentApplication app, {
    required String adminUid,
  }) async {
    final db = _db;
    if (db == null) return;

    final appRef = db.collection(collection).doc(app.id);
    final userRef = db.collection('users').doc(app.userId);

    await db.runTransaction((tx) async {
      final userSnap = await tx.get(userRef);
      final userData = userSnap.data() ?? const <String, dynamic>{};
      final existingPrimary = (userData['role'] as String? ?? '').trim();
      final existingRoles = (userData['roles'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet() ??
          <String>{};
      if (existingPrimary.isNotEmpty) existingRoles.add(existingPrimary);
      existingRoles.remove('user');
      existingRoles.add('delivery_agent');
      if (app.desiredRole == AgentJobRole.driver ||
          app.desiredRole == AgentJobRole.both) {
        existingRoles.add('wassalni_driver');
      }

      final prevType = (userData['agentType'] as String? ?? '').trim();
      String mergedAgentType = app.desiredRole.code;
      if (prevType.isNotEmpty && prevType != app.desiredRole.code) {
        if ((prevType == 'driver' && app.desiredRole == AgentJobRole.courier) ||
            (prevType == 'courier' && app.desiredRole == AgentJobRole.driver) ||
            prevType == 'both') {
          mergedAgentType = 'both';
        }
      }

      const priority = [
        'admin',
        'assistant_admin',
        'commercial_admin',
        'medical_admin',
        'agricultural_admin',
        'legal_admin',
        'heritage_admin',
        'delivery_agent',
        'wassalni_driver',
        'moderator',
        'seller',
      ];
      final primaryRole = priority.firstWhere(
        (r) => existingRoles.contains(r),
        orElse: () => 'delivery_agent',
      );

      tx.update(appRef, {
        'status': AgentApplicationStatus.approved.code,
        'reviewedBy': adminUid,
        'reviewedAt': FieldValue.serverTimestamp(),
      });
      tx.set(
        userRef,
        {
          'role': primaryRole,
          'roles': existingRoles.toList(),
          'agentType': mergedAgentType,
          'vehicleInfo': app.vehicleInfo.isNotEmpty
              ? '${app.vehicleType} - ${app.vehicleInfo}'
              : app.vehicleType,
          'isAgentAvailable': true,
          'isAdminPaused': false,
        },
        SetOptions(merge: true),
      );
    });

    final title = 'تهانينا! تمت الموافقة على تعيينك 🎉';
    final body =
        'أصبحت الآن معتمداً بصفة «${app.desiredRole.labelArabic}» ويمكنك استقبال المهام من لوحة المندوب والسائق.';
    await _writeInAppNotification(
      db: db,
      userId: app.userId,
      title: title,
      body: body,
      type: 'agent_application_approved',
    );
    await pushToUserDevice(
      firestore: db,
      userId: app.userId,
      title: title,
      body: body,
      collection: collection,
      itemId: app.id,
    );
  }

  /// رفض الطلب مع توضيح السبب وإرسال إشعار للمتقدم.
  Future<void> rejectApplication(
    AgentApplication app, {
    required String adminUid,
    String reason = '',
  }) async {
    final db = _db;
    if (db == null) return;

    await db.collection(collection).doc(app.id).update({
      'status': AgentApplicationStatus.rejected.code,
      'reviewedBy': adminUid,
      'rejectionReason': reason.trim(),
      'reviewedAt': FieldValue.serverTimestamp(),
    });

    final title = 'تحديث بخصوص طلب الانضمام';
    final body = reason.trim().isNotEmpty
        ? 'نعتذر، لم يتم قبول طلبك حالياً (${reason.trim()}).'
        : 'نعتذر، لم يتم قبول طلبك حالياً.';
    await _writeInAppNotification(
      db: db,
      userId: app.userId,
      title: title,
      body: body,
      type: 'agent_application_rejected',
    );
    await pushToUserDevice(
      firestore: db,
      userId: app.userId,
      title: title,
      body: body,
      collection: collection,
      itemId: app.id,
    );
  }

  static Future<void> _writeInAppNotification({
    required FirebaseFirestore db,
    required String userId,
    required String title,
    required String body,
    required String type,
  }) async {
    if (userId.isEmpty) return;
    await db.collection('notifications').add({
      'userId': userId,
      'title': title,
      'body': body,
      'type': type,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// إرسال إشعار FCM مباشر لجهاز المندوب/السائق أو المتقدم (أفضل جهد).
  static Future<void> pushToUserDevice({
    required FirebaseFirestore firestore,
    required String userId,
    required String title,
    required String body,
    String? collection,
    String? itemId,
  }) async {
    if (userId.isEmpty) return;
    try {
      final snap = await firestore.collection('users').doc(userId).get();
      final token = (snap.data()?['fcmToken'] as String? ?? '').trim();
      if (token.isNotEmpty) {
        unawaited(
          RemotePushService.sendToDevice(
            fcmToken: token,
            title: title,
            body: body,
            collection: collection,
            itemId: itemId,
          ),
        );
      }
    } catch (_) {}
  }
}
