import 'package:cloud_firestore/cloud_firestore.dart';

/// خدمة سجل التدقيق الإداري — تسجل كل إجراء إداري (موافقة/رفض/حذف/تعديل)
/// في مجموعة `admin_audit_log` مع أمر لا يمكن حذفه أو تحديثه.
class AuditService {
  final FirebaseFirestore _firestore;

  /// يُنشئ الخدمة مع مثيل Firestore معين (للاختبارات) أو يستخدم المثيل الافتراضي.
  AuditService([FirebaseFirestore? firestore])
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// تسجيل إجراء إداري في سجل التدقيق.
  /// [action] نوع الإجراء: approve / reject / delete / edit / publish / set_role / enable_user / disable_user
  /// [targetCollection] مجموعة الهدف في Firestore
  /// [targetDocId] معرّف الوثيقة المستهدفة
  /// [performedBy] معرّف المستخدم المنفذ
  /// [performedByName] اسم المستخدم المنفذ (للعرض)
  /// [details] تفاصيل إضافية كخريطة (مثل: الحقول التي تغيرت، القيمة القديمة/الجديدة)
  Future<void> log({
    required String action,
    required String targetCollection,
    required String targetDocId,
    required String performedBy,
    required String performedByName,
    Map<String, dynamic>? details,
  }) async {
    await _firestore.collection('admin_audit_log').add({
      'action': action,
      'targetCollection': targetCollection,
      'targetDocId': targetDocId,
      'performedBy': performedBy,
      'performedByName': performedByName,
      'performedAt': FieldValue.serverTimestamp(),
      'details': details ?? {},
    });
  }

  /// جلب سجل التدقيق مع إمكانية التصفية حسب الإجراء أو المجموعة أو المنفذ.
  /// [limit] عدد السجلات máxima (افتراضي 100).
  Stream<List<QueryDocumentSnapshot>> getAuditLog({
    String? action,
    String? targetCollection,
    String? performedBy,
    int limit = 100,
  }) {
    Query query = _firestore
        .collection('admin_audit_log')
        .orderBy('performedAt', descending: true)
        .limit(limit);

    if (action != null) {
      query = query.where('action', isEqualTo: action);
    }
    if (targetCollection != null) {
      query = query.where('targetCollection', isEqualTo: targetCollection);
    }
    if (performedBy != null) {
      query = query.where('performedBy', isEqualTo: performedBy);
    }

    return query.snapshots().map((snapshot) => snapshot.docs);
  }

  /// عدد سجلات التدقيق (لشارة العداد).
  Future<int> getAuditCount() async {
    final snapshot = await _firestore.collection('admin_audit_log').count().get();
    return snapshot.count ?? 0;
  }
}
