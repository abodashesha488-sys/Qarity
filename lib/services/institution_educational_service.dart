import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/institution_honor_model.dart';
import 'agent_application_service.dart';
import 'remote_push_service.dart';

/// خدمة لوحة المتفوقين الدائمة والتواصل المباشر (شكاوى / استفسارات / طلبات)
/// للمدارس والمعاهد الدينية بقرية أبودشيشة.
class InstitutionEducationalService {
  InstitutionEducationalService({FirebaseFirestore? firestore})
      : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  static const String honorsCollection = 'institution_honors';
  static const String inquiriesCollection = 'institution_inquiries';

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  // ───────────────────────── لوحة المتفوقين ─────────────────────────

  Stream<List<InstitutionHonorItem>> watchHonors(String institutionId) {
    final db = _db;
    if (db == null || institutionId.isEmpty) return Stream.value(const []);
    return db
        .collection(honorsCollection)
        .where('institutionId', isEqualTo: institutionId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => InstitutionHonorItem.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final yearCmp = b.academicYear.compareTo(a.academicYear);
          if (yearCmp != 0) return yearCmp;
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  Future<String> addHonor(InstitutionHonorItem item) async {
    final db = _db;
    if (db == null) throw StateError('Firestore غير مهيأ');
    final ref = await db.collection(honorsCollection).add(item.toJson());
    return ref.id;
  }

  Future<void> deleteHonor(String id) async {
    final db = _db;
    if (db == null || id.isEmpty) return;
    await db.collection(honorsCollection).doc(id).delete();
  }

  // ───────────────────────── الشكاوى والاستفسارات والطلبات ─────────────────────────

  Stream<List<InstitutionInquiryItem>> watchAllInquiries(
      String institutionId) {
    final db = _db;
    if (db == null || institutionId.isEmpty) return Stream.value(const []);
    return db
        .collection(inquiriesCollection)
        .where('institutionId', isEqualTo: institutionId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => InstitutionInquiryItem.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  Stream<List<InstitutionInquiryItem>> watchMyInquiries(
    String institutionId,
    String userId,
  ) {
    final db = _db;
    if (db == null || institutionId.isEmpty || userId.isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection(inquiriesCollection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => InstitutionInquiryItem.fromJson(d.data(), d.id))
          .where((item) => item.institutionId == institutionId)
          .toList()
        ..sort((a, b) {
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  Future<String> submitInquiry(InstitutionInquiryItem item) async {
    final db = _db;
    if (db == null) throw StateError('Firestore غير مهيأ');
    final ref = await db.collection(inquiriesCollection).add(item.toJson());
    unawaited(RemotePushService.notifyAdmins(inquiriesCollection));
    await _notifyInstitutionAdmins(db, item, ref.id);
    return ref.id;
  }

  Future<void> _notifyInstitutionAdmins(
    FirebaseFirestore db,
    InstitutionInquiryItem item,
    String inquiryId,
  ) async {
    try {
      final snap = await db
          .collection('users')
          .where('managedInstitutionIds', arrayContains: item.institutionId)
          .get();
      final title = '${item.inquiryType} جديد — ${item.institutionName}';
      final body = 'من ${item.userName}: ${item.message}';
      for (final doc in snap.docs) {
        if (doc.id == item.userId) continue;
        await db.collection('notifications').add({
          'userId': doc.id,
          'title': title,
          'body': body,
          'type': 'institution_inquiry',
          'institutionId': item.institutionId,
          'targetId': inquiryId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
        unawaited(AgentApplicationService.pushToUserDevice(
          firestore: db,
          userId: doc.id,
          title: title,
          body: body,
          collection: inquiriesCollection,
          itemId: inquiryId,
        ));
      }
    } catch (_) {}
  }

  Future<void> replyToInquiry({
    required InstitutionInquiryItem inquiry,
    required String replyText,
    required String repliedByUid,
  }) async {
    final db = _db;
    if (db == null) return;
    await db.collection(inquiriesCollection).doc(inquiry.id).update({
      'reply': replyText.trim(),
      'repliedBy': repliedByUid,
      'status': 'replied',
      'repliedAt': FieldValue.serverTimestamp(),
    });

    if (inquiry.userId.isNotEmpty) {
      final title = 'رد إدارة ${inquiry.institutionName} 💬';
      final body = replyText.trim();
      await db.collection('notifications').add({
        'userId': inquiry.userId,
        'title': title,
        'body': body,
        'type': 'institution_inquiry_reply',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await AgentApplicationService.pushToUserDevice(
        firestore: db,
        userId: inquiry.userId,
        title: title,
        body: body,
        collection: inquiriesCollection,
        itemId: inquiry.id,
      );
    }
  }
}
