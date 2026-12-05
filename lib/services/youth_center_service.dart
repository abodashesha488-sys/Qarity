import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/youth_center_models.dart';
import 'agent_application_service.dart';
import 'remote_push_service.dart';

/// خدمة أرشيف البطولات والفعاليات والتواصل مع مجلس إدارة مركز الشباب.
class YouthCenterService {
  YouthCenterService({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  static const String archiveCollection = 'youth_center_archive';
  static const String inquiriesCollection = 'youth_center_inquiries';

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  // ───────────────────────── أرشيف مركز الشباب ─────────────────────────

  Stream<List<YouthCenterArchiveItem>> watchArchive() {
    final db = _db;
    if (db == null) return Stream.value(const []);
    return db.collection(archiveCollection).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => YouthCenterArchiveItem.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  Future<String> addArchiveItem(YouthCenterArchiveItem item) async {
    final db = _db;
    if (db == null) throw StateError('Firestore غير مهيأ');
    final ref = await db.collection(archiveCollection).add(item.toJson());
    return ref.id;
  }

  Future<void> deleteArchiveItem(String id) async {
    final db = _db;
    if (db == null || id.isEmpty) return;
    await db.collection(archiveCollection).doc(id).delete();
  }

  // ───────────────────────── التواصل مع مجلس الإدارة ─────────────────────────

  Stream<List<YouthCenterInquiryItem>> watchAllInquiries() {
    final db = _db;
    if (db == null) return Stream.value(const []);
    return db.collection(inquiriesCollection).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => YouthCenterInquiryItem.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  Stream<List<YouthCenterInquiryItem>> watchMyInquiries(String userId) {
    final db = _db;
    if (db == null || userId.isEmpty) return Stream.value(const []);
    return db
        .collection(inquiriesCollection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => YouthCenterInquiryItem.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  Future<String> submitInquiry(YouthCenterInquiryItem item) async {
    final db = _db;
    if (db == null) throw StateError('Firestore غير مهيأ');
    final ref = await db.collection(inquiriesCollection).add(item.toJson());
    unawaited(RemotePushService.notifyAdmins(inquiriesCollection));
    await _notifySportsAdmins(db, item, ref.id);
    return ref.id;
  }

  Future<void> _notifySportsAdmins(
    FirebaseFirestore db,
    YouthCenterInquiryItem item,
    String inquiryId,
  ) async {
    try {
      final snap = await db
          .collection('users')
          .where('roles', arrayContains: 'sports_admin')
          .get();
      final title = '${item.inquiryType} جديد لمجلس إدارة مركز الشباب 🏛️';
      final body = 'من ${item.userName}: ${item.message}';
      for (final doc in snap.docs) {
        if (doc.id == item.userId) continue;
        await db.collection('notifications').add({
          'userId': doc.id,
          'title': title,
          'body': body,
          'type': 'youth_center_inquiry',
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
    required YouthCenterInquiryItem inquiry,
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
      const title = 'رد مجلس إدارة مركز الشباب 💬';
      final body = replyText.trim();
      await db.collection('notifications').add({
        'userId': inquiry.userId,
        'title': title,
        'body': body,
        'type': 'youth_center_inquiry_reply',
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
