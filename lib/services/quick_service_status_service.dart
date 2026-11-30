import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

class QuickServiceDisabledException implements Exception {
  final String message;
  QuickServiceDisabledException(this.message);
  @override
  String toString() => message;
}

class QuickServiceKeys {
  static const String groupDeals = 'group_deals';
  static const String eshterili = 'eshterili';
  static const String etsawaqli = 'etsawaqli';
  static const String wassalni = 'wassalni';

  static const Map<String, String> labels = {
    groupDeals: 'صفقة اليوم 🔥',
    eshterili: 'إشتريلي 🛒',
    etsawaqli: 'إتسوقلي 🧺',
    wassalni: 'وصّلني 🚖',
  };

  static const List<String> allKeys = [
    groupDeals,
    eshterili,
    etsawaqli,
    wassalni,
  ];
}

class QuickServiceStatusModel {
  final String serviceKey;
  final bool isEnabled;
  final String statusMessage;
  final DateTime? updatedAt;

  const QuickServiceStatusModel({
    required this.serviceKey,
    this.isEnabled = true,
    this.statusMessage = 'الخدمة متوقفة حالياً',
    this.updatedAt,
  });

  const QuickServiceStatusModel.enabled({this.serviceKey = ''})
      : isEnabled = true,
        statusMessage = 'الخدمة متوقفة حالياً',
        updatedAt = null;

  static const List<String> presetMessages = [
    'الخدمة متوقفة حالياً',
    'الخدمة تحت الصيانة',
    'الخدمة ستعمل قريباً',
  ];

  factory QuickServiceStatusModel.fromJson(
      Map<String, dynamic> json, String key) {
    final msg = (json['statusMessage'] as String? ?? '').trim();
    return QuickServiceStatusModel(
      serviceKey: key,
      isEnabled: json['isEnabled'] as bool? ?? true,
      statusMessage: msg.isNotEmpty ? msg : 'الخدمة متوقفة حالياً',
      updatedAt: (json['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class QuickServiceStatusService {
  QuickServiceStatusService({FirebaseFirestore? firestore})
      : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  Stream<QuickServiceStatusModel> watchStatus(String serviceKey) {
    final db = _db;
    if (db == null) {
      return Stream.value(
          QuickServiceStatusModel.enabled(serviceKey: serviceKey));
    }
    return db
        .collection('quick_services_status')
        .doc(serviceKey)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) {
        return QuickServiceStatusModel.enabled(serviceKey: serviceKey);
      }
      return QuickServiceStatusModel.fromJson(snap.data()!, serviceKey);
    });
  }

  Stream<Map<String, QuickServiceStatusModel>> watchAllStatuses() {
    final db = _db;
    if (db == null) {
      return Stream.value({
        for (final k in QuickServiceKeys.allKeys)
          k: QuickServiceStatusModel.enabled(serviceKey: k),
      });
    }
    return db.collection('quick_services_status').snapshots().map((snap) {
      final result = <String, QuickServiceStatusModel>{
        for (final k in QuickServiceKeys.allKeys)
          k: QuickServiceStatusModel.enabled(serviceKey: k),
      };
      for (final doc in snap.docs) {
        result[doc.id] = QuickServiceStatusModel.fromJson(doc.data(), doc.id);
      }
      return result;
    });
  }

  Future<void> setStatus({
    required String serviceKey,
    required bool isEnabled,
    required String statusMessage,
  }) async {
    final db = _db;
    if (db == null) return;
    final cleanMsg = statusMessage.trim().isEmpty
        ? 'الخدمة متوقفة حالياً'
        : statusMessage.trim();
    await db.collection('quick_services_status').doc(serviceKey).set({
      'isEnabled': isEnabled,
      'statusMessage': cleanMsg,
      'updatedAt': Timestamp.now(),
    }, SetOptions(merge: true));
  }

  /// التحقق قبل إنشاء أي طلب من أن الخدمة غير متوقفة من لوحة التحكم
  Future<void> ensureEnabled(String serviceKey) async {
    final db = _db;
    if (db == null) return;
    try {
      final snap =
          await db.collection('quick_services_status').doc(serviceKey).get();
      if (snap.exists && snap.data() != null) {
        final status =
            QuickServiceStatusModel.fromJson(snap.data()!, serviceKey);
        if (!status.isEnabled) {
          throw QuickServiceDisabledException(status.statusMessage);
        }
      }
    } on QuickServiceDisabledException {
      rethrow;
    } on FirebaseException {
      // في حال عدم نشر قواعد قراءة quick_services_status بعد أو انقطاع الشبكة، لا نعطل الطلبات
      return;
    }
  }
}
