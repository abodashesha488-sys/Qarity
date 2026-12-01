import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/institution_archive_model.dart';

/// خدمة أرشيف الصور التذكارية والفاعليات للمدارس والمعاهد الدينية.
/// تعتمد القراءة بدون `orderBy` والفرز الكلاينتي لتجنب أي فهرس مركب أو إسقاط وثائق.
class InstitutionArchiveService {
  InstitutionArchiveService({FirebaseFirestore? firestore})
      : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  static const String collection = 'institution_archives';

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  /// بث أرشيف قسم تعليمي كامل ('schools' أو 'azhar').
  Stream<List<InstitutionArchiveItem>> watchByFacilityType(
      String facilityType) {
    final db = _db;
    if (db == null) return Stream.value(const []);
    return db
        .collection(collection)
        .where('facilityType', isEqualTo: facilityType)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => InstitutionArchiveItem.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  /// بث أرشيف منشأة فرعية محددة (مدرسة أو معهد معين).
  Stream<List<InstitutionArchiveItem>> watchByInstitution(
      String institutionId) {
    final db = _db;
    if (db == null || institutionId.isEmpty) return Stream.value(const []);
    return db
        .collection(collection)
        .where('institutionId', isEqualTo: institutionId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => InstitutionArchiveItem.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final aT = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bT = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bT.compareTo(aT);
        });
      return list;
    });
  }

  Future<String> addArchiveItem(InstitutionArchiveItem item) async {
    final db = _db;
    if (db == null) throw StateError('Firestore غير مهيأ');
    final ref = await db.collection(collection).add(item.toJson());
    return ref.id;
  }

  Future<void> deleteArchiveItem(String id) async {
    final db = _db;
    if (db == null || id.isEmpty) return;
    await db.collection(collection).doc(id).delete();
  }
}
