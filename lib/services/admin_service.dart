import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart';

import '../core/utils/firebase_ts.dart';
import '../core/utils/notification_deeplink.dart';
import 'cache_service.dart';
import 'content_cleanup_service.dart';
import 'image_upload_service.dart';
import 'notification_inbox_service.dart';
import 'notification_service.dart';
import 'remote_push_service.dart';
import 'user_presence_service.dart';

class AdminService {
  static final AdminService _instance = AdminService._internal();
  factory AdminService() => _instance;
  AdminService._internal() : _firestore = FirebaseFirestore.instance;

  /// نسخة بحقن Firestore — لاختبارات تدفّقات المراجعة دون تهيئة Firebase.
  AdminService.withFirestore(FirebaseFirestore firestore)
      : _firestore = firestore;

  final FirebaseFirestore _firestore;

  firebase_auth.FirebaseAuth? _authCache;
  firebase_auth.FirebaseAuth get _auth =>
      _authCache ??= firebase_auth.FirebaseAuth.instance;

  Stream<firebase_auth.User?> get authStateChanges => _auth.authStateChanges();

  /// إذاعة «تغيّر عدد معلّقات هذه المجموعة»: تَنشرها كل قرارات الإدارة
  /// (موافقة/رفض/حذف/نشر وقرارات طلبات المتاجر)، وكل شاشة إدارية تشترك فيه
  /// وتُلغي اشتراكها في `dispose`. بدونها يبقى قرارٌ أُخذ في شاشة التفاصيل أو
  /// في إجراء جماعي غيرَ معلوم للوحة، فتعرض شارة «بانتظار المراجعة» وترويسة
  /// اللوحة ورقائق التبويب عدًّا قدمه قرار واحد أمام المراجع.
  static final StreamController<String> _pendingCountEvents =
      StreamController<String>.broadcast();

  /// اسم المجموعة التي تغيّر عدد معلّقاتها.
  static Stream<String> get pendingCountEvents => _pendingCountEvents.stream;

  static void _emitPendingCountEvent(String collection) {
    if (collection.isEmpty || _pendingCountEvents.isClosed) return;
    _pendingCountEvents.add(collection);
  }

  /// عدّ مجموعة واحدة — المسار الرخيص الذي تستعمله الشاشات المشترِكة بدل
  /// `fetchPendingCounts` الكاملة (عشرون عدًّا لكل ضغطة). طلبات المتاجر هي
  /// الوحيدة التي تُعدّ بـ`status` لا بـ`isApproved`.
  ///
  /// `strict`: هنا يُرمي الفشل ولا يُبدَّل بصفر، لأن المتلقي سيكتب الرقم في
  /// شارة حيّة؛ صفر زائف يعني «لا معلّقات» فيمضي المراجع دون أن ينظر. يترك
  /// المشترِك الرقم القديم كما هو ويستعيد بالسحب للتحديث.
  Future<int> recountPending(String collection) =>
      (collection == 'seller_requests' ||
              collection == 'upgrade_requests' ||
              collection == 'reports')
          ? _statusPendingCount(collection, strict: true)
          : _pendingCountOnce(collection, strict: true);

  /// هل هذا المستخدم «المدير العام» فقط (role == 'admin')؟
  /// الصلاحية الحصرية: تعديل الأدوار ومنح الصلاحيات وترقية الحسابات.
  Future<bool> isGeneralAdminUser(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      return role == 'admin';
    } catch (e) {
      debugPrint('isGeneralAdminUser error: $e');
      return false;
    }
  }

  Future<bool> isAdminUser(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      // المدير العام أو الأدمن المساعد — لوحة التحكم متاحة لكليهما
      // (البوابة AdminGuard)، مع تقييد حذف المدير العام في القواعد والواجهة.
      return role == 'admin' || role == 'assistant_admin';
    } catch (e) {
      debugPrint('isAdminUser error: $e');
      return false;
    }
  }

  /// هل هذا المستخدم «مدير المركز الطبي الخيري» أو أي مدير (عام/مساعد)؟
  /// البوابة الوحيدة لهذا الدور: إدارة عيادات المركز الخيري في شاشة الطبية.
  /// لا يراجع بقية المحتوى الطبي (عيادات القرية/الصيدليات/المعامل/النظارات/الدم)
  /// — تلك للمدير العام وأدمنه المساعد عبر لوحة التحكم وحدهما.
  Future<bool> isMedicalAdmin(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      return role == 'medical_admin' ||
          role == 'admin' ||
          role == 'assistant_admin';
    } catch (e) {
      debugPrint('isMedicalAdmin error: $e');
      return false;
    }
  }

  /// هل هذا المستخدم «أدمن الاستشارات القانونية» أو أي مدير (عام/مساعد)؟
  /// مهمته الوحيدة: الرد على الاستشارات القانونية في مستشار القرية.
  Future<bool> isLegalAdmin(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      return role == 'legal_admin' ||
          role == 'admin' ||
          role == 'assistant_admin';
    } catch (e) {
      debugPrint('isLegalAdmin error: $e');
      return false;
    }
  }

  /// هل هذا المستخدم «أدمن الزراعة» أو أي مدير (عام/مساعد)؟
  /// مهمته: الرد على الاستشارات الزراعية وإدارة المحتوى الزراعي.
  Future<bool> isAgriculturalAdmin(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      return role == 'agricultural_admin' ||
          role == 'admin' ||
          role == 'assistant_admin';
    } catch (e) {
      debugPrint('isAgriculturalAdmin error: $e');
      return false;
    }
  }

  /// هل هذا المستخدم «أدمن التراث» أو أي مدير (عام/مساعد)؟
  /// مهمته: إدارة وتعديل وحذف كل محتوى وتاريخ ومعالم وفيديوهات وذكريات القرية.
  Future<bool> isHeritageAdmin(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      return role == 'heritage_admin' ||
          role == 'admin' ||
          role == 'assistant_admin';
    } catch (e) {
      debugPrint('isHeritageAdmin error: $e');
      return false;
    }
  }

  /// هل هذا المستخدم «أدمن التجارة والتسويق» أو أي مدير (عام/مساعد)؟
  /// مهمته: إدارة صفقات الجملة وخدمة إشتريلي وخدمة إتسوقلي وقبول الطلبات والتسعير.
  Future<bool> isCommercialAdmin(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      return role == 'commercial_admin' ||
          role == 'admin' ||
          role == 'assistant_admin';
    } catch (e) {
      debugPrint('isCommercialAdmin error: $e');
      return false;
    }
  }

  /// هل هذا المستخدم «مندوب توصيل» أو أدمن تجاري أو مدير (عام/مساعد)؟
  /// مهمته: إدخال كود الاستلام وتأكيد تسليم البضائع والطلبات للمشتركين.
  Future<bool> isDeliveryAgent(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = doc.data()?['role'] as String?;
      return role == 'delivery_agent' ||
          role == 'commercial_admin' ||
          role == 'admin' ||
          role == 'assistant_admin';
    } catch (e) {
      debugPrint('isDeliveryAgent error: $e');
      return false;
    }
  }

  Future<int> getPendingCountFuture(String collection) =>
      _pendingCountOnce(collection);

  /// مجموعتان قد تحمل سجلاتهما القديمة `isApproved` **غائبًا** لا `false`:
  /// الإنشاء قبل بوابة الاعتماد لم يكن يكتبه إطلاقًا. وقراءة الخادم
  /// `where('isApproved', isEqualTo: false)` تُسقط صامتًا كل وثيقة بلا الحقل،
  /// فتبقى معلّقة أبدًا لا في قائمة المراجعة ولا في الشارة، بينما تعرضها
  /// واجهة السوق عامةً لأن النموذج يقرأ الغائب `true`. تُقرأ المجموعتان
  /// كاملتين ويُفرَز في الكلاينت (وهما الأصغر في اللوحة)، فيصير لكل سجلّ
  /// معلّق قرارٌ متاح.
  static const Set<String> _clientFilteredPending = {
    'buy_requests',
    'donations',
  };

  /// الوثيقة معلّقة ما لم تحمل `isApproved == true` صراحةً. الفرق عن بوابة
  /// العرض مقصود: السوق يُظهر السجل القديم الذي بلا حقل (حتى لا تختفي
  /// إضافات القرية دفعةً واحدة)، واللوحة تطلب له قرارًا — فالحذف أو الرفض
  /// بيد الإدارة هو من يحسمه، لا غياب الحقل.
  static bool _isPendingDoc(Map<String, dynamic> data) =>
      data['isApproved'] != true;

  /// عدّ لحظي رخيص عبر count() aggregation (يقرأ مداخل الفهرس فقط ولا
  /// يحمّل المستندات) — كان كل عدّ يحمّل كل مستندات المجموعة المؤجلة.
  Future<int> _pendingCountOnce(String collection,
      {bool strict = false}) async {
    try {
      if (_clientFilteredPending.contains(collection)) {
        final snap = await _firestore
            .collection(collection)
            .limit(200)
            .get();
        return snap.docs.where((d) => _isPendingDoc(d.data())).length;
      }
      final snap = await _firestore
          .collection(collection)
          .where('isApproved', isEqualTo: false)
          .count()
          .get();
      return snap.count ?? 0;
    } catch (_) {
      if (strict) rethrow;
      return 0;
    }
  }

  Stream<List<Map<String, dynamic>>> getPendingNewsStream() =>
      _pendingStream('news');
  Stream<List<Map<String, dynamic>>> getApprovedNewsStream() =>
      _approvedStream('news');
  Stream<List<Map<String, dynamic>>> getAllNewsStream() => _allStream('news');
  Stream<List<Map<String, dynamic>>> getPendingProductsStream() =>
      _pendingStream('market_products');
  Stream<List<Map<String, dynamic>>> getApprovedProductsStream() =>
      _approvedStream('market_products');
  Stream<List<Map<String, dynamic>>> getAllProductsStream() =>
      _allStream('market_products');
  Stream<List<Map<String, dynamic>>> getPendingObituariesStream() =>
      _pendingStream('obituaries');
  Stream<List<Map<String, dynamic>>> getPendingOccasionsStream() =>
      _pendingStream('occasions');
  Stream<List<Map<String, dynamic>>> getPendingForumPostsStream() =>
      _pendingStream('forum_posts');

  Future<void> approveNews(String docId) => approveItem('news', docId);
  Future<void> rejectNews(String docId) => rejectItem('news', docId);
  Future<void> deleteNews(String docId) => deleteItem('news', docId);

  Future<void> approveProduct(String docId) =>
      approveItem('market_products', docId);
  Future<void> rejectProduct(String docId) =>
      rejectItem('market_products', docId);
  Future<void> deleteProduct(String docId) =>
      deleteItem('market_products', docId);

  Future<void> approveObituary(String docId) =>
      approveItem('obituaries', docId);
  Future<void> rejectObituary(String docId) => rejectItem('obituaries', docId);
  Future<void> deleteObituary(String docId) => deleteItem('obituaries', docId);

  Future<void> approveOccasion(String docId) => approveItem('occasions', docId);
  Future<void> rejectOccasion(String docId) => rejectItem('occasions', docId);
  Future<void> deleteOccasion(String docId) => deleteItem('occasions', docId);

  Future<void> approveForumPost(String docId) =>
      approveItem('forum_posts', docId);
  Future<void> rejectForumPost(String docId) =>
      rejectItem('forum_posts', docId);
  Future<void> deleteForumPost(String docId) =>
      deleteItem('forum_posts', docId);

  Stream<List<Map<String, dynamic>>> getActivityLogStream({int limit = 100}) {
    return _firestore
        .collection('activity_log')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map((d) => d.data()).toList());
  }

  Future<Map<String, int>> getStatistics() async {
    final counts = <String, int>{};
    final collections = [
      'users',
      'news',
      'market_products',
      'obituaries',
      'occasions',
      'forum_posts',
      'seller_requests',
      'upgrade_requests',
      'shops',
      'buy_requests',
      'donations',
      'phone_directory',
      'service_providers',
      'lost_items',
      'village_ads',
      'lawyers',
      'legal_consultations',
      'agriculture_consultations',
      'medical_center_clinics',
      'village_clinics',
      'pharmacies',
      'medical_labs',
      'optical_shops',
      'blood_requests',
      'blood_donors',
      'service_requests',
      'promos',
      'emergency_contacts',
      'notifications',
      'village_info',
      'activity_log',
    ];
    for (final collection in collections) {
      try {
        final snapshot = await _firestore.collection(collection).count().get();
        counts[collection] = snapshot.count ?? 0;
      } catch (e) {
        counts[collection] = 0;
      }
    }
    return counts;
  }

  Future<int> getActiveUsersCount() async {
    try {
      final snapshot = await _firestore.collection('users').count().get();
      final c = snapshot.count ?? 0;
      // مزامنة العداد دائماً مع عدد المستندات الفعلية في Firestore
      unawaited(UserPresenceService.instance.syncTotalUsersFromAdmin());
      return c;
    } catch (_) {
      return 0;
    }
  }

  Future<List<Map<String, dynamic>>> getTopProducts({int limit = 5}) async {
    try {
      final snapshot = await _firestore
          .collection('market_products')
          .where('isApproved', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return snapshot.docs.map((d) => {...d.data(), 'id': d.id}).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getServiceRequestsStats() async {
    try {
      final snapshot = await _firestore
          .collection('service_requests')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();
      return snapshot.docs.map((d) => {...d.data(), 'id': d.id}).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getOccasionsStats() async {
    try {
      final snapshot = await _firestore
          .collection('occasions')
          .where('isApproved', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(10)
          .get();
      return snapshot.docs.map((d) => {...d.data(), 'id': d.id}).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getAdmins() async {
    final snapshot = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'admin')
        .get();
    return snapshot.docs.map((d) => d.data()).toList();
  }

  /// قائمة كل المستخدمين لإدارتهم من لوحة التحكم (تغيير الأدوار / الحذف).
  /// بلا `orderBy` في Firestore لتجنّب إخفاء من لا يملك `createdAt`؛ الفرز
  /// يتم من جهة العميل عبر `signupAt()` التي تقرأ `joinDate` (الحقل الفعلي)
  /// مع عودة إلى `createdAt` إن وُجد.
  Stream<List<Map<String, dynamic>>> getAllUsersStream() {
    return _firestore.collection('users').snapshots().map((s) {
      final list = s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
      // الفرز من جهة العميل حسب تاريخ التسجيل الفعلي (joinDate)، الأحدث أولاً.
      list.sort((a, b) {
        final da = signupAt(a);
        final db = signupAt(b);
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
      return list;
    });
  }

  /// نشر عنصر مباشرة من الأدمن (متجاوزاً المراجعة) عبر إضافة مع isApproved=true.
  Future<String> publishContent(
      String collection, Map<String, dynamic> data) async {
    final ref = await _firestore.collection(collection).add({
      ...data,
      'isApproved': true,
      'approvedAt': FieldValue.serverTimestamp(),
      'approvedBy': _auth.currentUser?.uid,
    });
    _invalidateContentCache(collection);
    _emitPendingCountEvent(collection);
    final title = (data['title'] ?? data['name'] ?? ref.id).toString();
    await _logActivity(
      action: 'publish',
      targetCollection: collection,
      targetDocId: ref.id,
      targetTitle: title,
    );
    _announceApproval(collection, title, itemId: ref.id);
    return ref.id;
  }

  static const List<String> _rolePriority = [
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
    'user',
  ];

  static String _pickPrimaryRole(List<String> roles) {
    for (final p in _rolePriority) {
      if (roles.contains(p)) return p;
    }
    return roles.isNotEmpty ? roles.first : 'user';
  }

  Future<void> setUserRole(String uid, String role) async {
    await setUserRoles(uid, [role]);
  }

  /// تعيين أدوار متعددة للمستخدم (أكثر من دور إداري + بائع + مندوب + سائق + أدمن مدرسة/معهد)
  Future<void> setUserRoles(
    String uid,
    List<String> roles, {
    List<String>? managedInstitutionIds,
  }) async {
    final rawSet =
        roles.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
    final hasDriver = rawSet.contains('wassalni_driver');
    final hasCourier = rawSet.contains('delivery_agent');

    // ضمان وجود 'delivery_agent' عند اختيار سائق وصّلني لتوافق قواعد الأمان
    if (hasDriver) {
      rawSet.add('delivery_agent');
    }

    final cleanRoles = rawSet.toList();
    if (cleanRoles.isEmpty) cleanRoles.add('user');
    if (cleanRoles.length > 1) {
      cleanRoles.remove('user');
    }
    final primaryRole = _pickPrimaryRole(cleanRoles);

    final updates = <String, dynamic>{
      'role': primaryRole,
      'roles': cleanRoles,
    };
    if (cleanRoles.contains('institution_admin')) {
      if (managedInstitutionIds != null) {
        updates['managedInstitutionIds'] = managedInstitutionIds
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList();
      }
    } else {
      updates['managedInstitutionIds'] = <String>[];
    }
    if (hasDriver && hasCourier) {
      updates['agentType'] = 'both';
    } else if (hasDriver) {
      updates['agentType'] = 'driver';
    } else if (hasCourier) {
      updates['agentType'] = 'courier';
    } else {
      updates['agentType'] = '';
    }

    await _firestore.collection('users').doc(uid).set(
          updates,
          SetOptions(merge: true),
        );
    await CacheService.invalidateUser(uid);
    await _logActivity(
      action: 'set_role',
      targetCollection: 'users',
      targetDocId: uid,
      targetTitle: cleanRoles.join(' + '),
    );
    if (cleanRoles.contains('seller')) {
      final udoc = await _firestore.collection('users').doc(uid).get();
      final st = udoc.data()?['sellerType'] as String?;
      if (st != null) await _syncSellerTypeToContent(uid, st);
    }
  }

  /// تحويل ميسر وسريع لمستخدم إلى مندوب توصيل أو إلغائه دون مسح أدواره الأخرى
  Future<void> toggleDeliveryAgent(String uid, {required bool enable}) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    final data = doc.data() ?? {};
    final primary = (data['role'] as String? ?? 'user').trim();
    final existingRoles = (data['roles'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet() ??
        <String>{if (primary.isNotEmpty) primary};

    if (enable) {
      existingRoles.add('delivery_agent');
      await _firestore.collection('users').doc(uid).set(
        {'isAvailable': data['isAvailable'] ?? true},
        SetOptions(merge: true),
      );
    } else {
      existingRoles.remove('delivery_agent');
    }
    await setUserRoles(uid, existingRoles.toList());
  }

  /// تعيين الدور + نوع البائع معاً من لوحة التحكم.
  Future<void> updateUserAccess(String uid,
      {String? role, String? sellerType}) async {
    final updates = <String, dynamic>{};
    if (role != null) updates['role'] = role;
    if (sellerType != null) updates['sellerType'] = sellerType;
    if (updates.isEmpty) return;
    await _firestore
        .collection('users')
        .doc(uid)
        .set(updates, SetOptions(merge: true));
    await CacheService.invalidateUser(uid);
    await _logActivity(
      action: 'set_role',
      targetCollection: 'users',
      targetDocId: uid,
      targetTitle: [role, sellerType].where((e) => e != null).join(' / '),
    );
    if (sellerType != null) {
      await _syncSellerTypeToContent(uid, sellerType);
    }
  }

  /// يفعّل لون البائع الجديد فوراً على كل منتجاته ومحلاته (بدون انتظار إعادة نشر).
  Future<void> _syncSellerTypeToContent(String uid, String sellerType) async {
    try {
      final products = await _firestore
          .collection('market_products')
          .where('sellerId', isEqualTo: uid)
          .get();
      final shops = await _firestore
          .collection('shops')
          .where('ownerUid', isEqualTo: uid)
          .get();
      final ops = products.docs.length + shops.docs.length;
      final batch = _firestore.batch();
      for (final d in products.docs) {
        batch.update(d.reference, {'sellerType': sellerType});
      }
      for (final d in shops.docs) {
        batch.update(d.reference, {'ownerSellerType': sellerType});
      }
      // ملف البائع نفسه (يظهر في قائمة البائعين)
      final profile =
          await _firestore.collection('seller_profiles').doc(uid).get();
      if (profile.exists) {
        batch.update(profile.reference, {'sellerType': sellerType});
      }
      if (ops == 0 && !profile.exists) return;
      await batch.commit();
    } catch (e) {
      debugPrint('syncSellerTypeToContent failed: $e');
    }
  }

  /// إصلاح تأسيسي: المنتجات القديمة أُنشئت قبل وجود sellerType.
  /// تُستدعى مرة واحدة لكل جهاز (بوابة SharedPreferences في لوحة الأدمن) —
  /// كانت تُمسح 3 مجموعات كاملة عند **كل** فتح للوحة.
  /// تُرجع true عند النجاح الكامل ليُختم الجهاز.
  Future<bool> backfillSellerTypes() async {
    try {
      final sellerTypeCache = <String, String?>{};
      Future<String?> typeFor(String uid) async {
        if (sellerTypeCache.containsKey(uid)) return sellerTypeCache[uid];
        final udoc = await _firestore.collection('users').doc(uid).get();
        final t = udoc.data()?['sellerType'] as String?;
        sellerTypeCache[uid] = t;
        return t;
      }

      Future<void> backfillCol(
          String collection, String ownerField, String targetField) async {
        final snap = await _firestore.collection(collection).get();
        final missing = snap.docs
            .where((d) =>
                (d.data()[targetField] as String?) == null &&
                (d.data()[ownerField] ?? '').toString().isNotEmpty)
            .toList();
        if (missing.isEmpty) return;
        final batch = _firestore.batch();
        for (final d in missing) {
          final t = await typeFor((d.data()[ownerField] ?? '').toString());
          if (t != null) batch.update(d.reference, {targetField: t});
        }
        await batch.commit();
      }

      await backfillCol('market_products', 'sellerId', 'sellerType');
      await backfillCol('shops', 'ownerUid', 'ownerSellerType');
      await backfillCol('seller_profiles', 'userId', 'sellerType');
      return true;
    } catch (e) {
      debugPrint('backfillSellerTypes failed: $e');
      return false;
    }
  }

  Future<void> removeAdmin(String uid) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .set({'role': 'user'}, SetOptions(merge: true));
    await _logActivity(
        action: 'remove_admin', targetCollection: 'users', targetDocId: uid);
  }

  /// تعطيل/تفعيل حساب مستخدم من لوحة التحكم (المعطّل يفقد واجهة الأدمن).
  Future<void> setUserActive(String uid, bool active) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .set({'isActive': active}, SetOptions(merge: true));
    await CacheService.invalidateUser(uid);
    await _logActivity(
      action: active ? 'enable_user' : 'disable_user',
      targetCollection: 'users',
      targetDocId: uid,
    );
  }

  Future<void> updateItem(
          String collection, String docId, Map<String, dynamic> data) =>
      _update(collection, docId, data);
  Future<void> updateNews(String docId, Map<String, dynamic> data) =>
      _update('news', docId, data);
  Future<void> updateProduct(String docId, Map<String, dynamic> data) =>
      _update('market_products', docId, data);
  Future<void> updateObituary(String docId, Map<String, dynamic> data) =>
      _update('obituaries', docId, data);
  Future<void> updateOccasion(String docId, Map<String, dynamic> data) =>
      _update('occasions', docId, data);
  Future<void> updateForumPost(String docId, Map<String, dynamic> data) =>
      _update('forum_posts', docId, data);

  Future<void> _update(
      String collection, String docId, Map<String, dynamic> data) async {
    final docRef = _firestore.collection(collection).doc(docId);
    DocumentSnapshot<Map<String, dynamic>>? existingDoc;
    try {
      existingDoc = await docRef.get();
    } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }

    final existingData = existingDoc?.data() ?? {};
    final wasPending = existingDoc != null &&
        existingDoc.exists &&
        existingData['isApproved'] != true;

    // تعديلات الأدمن تعتمد البيان مباشرة للنشر ما لم يُحدّد خلاف ذلك صراحة
    final updates = Map<String, dynamic>.from(data);
    if (!updates.containsKey('isApproved')) {
      updates['isApproved'] = true;
    }
    if (updates['isApproved'] == true && wasPending) {
      updates['approvedAt'] ??= FieldValue.serverTimestamp();
      try {
        updates['approvedBy'] ??= _auth.currentUser?.uid;
      } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
    }
    updates['updatedAt'] ??= FieldValue.serverTimestamp();

    try {
      await docRef.update(updates);
    } catch (e) {
      if (e.toString().contains('MethodChannelFieldValue') ||
          e.toString().contains('MockFieldValuePlatform')) {
        final sanitized = <String, dynamic>{};
        for (final entry in updates.entries) {
          if (entry.value is FieldValue) {
            sanitized[entry.key] = Timestamp.now();
          } else {
            sanitized[entry.key] = entry.value;
          }
        }
        await docRef.update(sanitized);
      } else {
        rethrow;
      }
    }
    _invalidateContentCache(collection);
    _emitPendingCountEvent(collection);

    if (wasPending && updates['isApproved'] == true) {
      final mergedData = {...existingData, ...updates};
      final title = mergedData['title'] as String? ??
          mergedData['name'] as String? ??
          mergedData['content'] as String? ??
          docId;
      try {
        await _logActivity(
          action: 'approve_on_edit',
          targetCollection: collection,
          targetDocId: docId,
          targetTitle: title.toString(),
        );
      } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
      try {
        _announceApproval(collection, title.toString(),
            itemId: docId, data: mergedData);
      } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
      try {
        _notifySubmitter(collection, mergedData, approved: true, itemId: docId);
      } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
    }
  }

  Stream<List<Map<String, dynamic>>> _allStream(String collection) {
    return _firestore
        .collection(collection)
        .snapshots()
        .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  /// تدفقات عامة تُستخدم في لوحة التحكم المعاد تصميمها.
  Stream<List<Map<String, dynamic>>> itemsStream(String collection,
      {bool pendingOnly = false}) {
    if (!pendingOnly) return _allStream(collection);
    if (collection == 'seller_requests') {
      return getPendingSellerRequestsStream();
    }
    if (collection == 'upgrade_requests') {
      return getPendingUpgradeRequestsStream();
    }
    if (collection == 'reports') {
      return getPendingReportsStream();
    }
    return _pendingStream(collection);
  }

  /// قائمة موحّدة بكل العناصر المعلّقة عبر مجموعات المراجعة: تدمج تدفّقات
  /// كل مجموعة، وتضيف `_collection` لكل عنصر حتى يعرف التبويب المصدري
  /// اسمه ويوجَّه الإجراء (موافقة/رفض/حذف/تفاصيل) لمجموعته الصحيحة.
  /// مجموعة فاشلة تُترك فارغة بدل أن تُسقط القائمة كلها.
  Stream<List<Map<String, dynamic>>> allPendingStream(
      List<String> collections) {
    final controller = StreamController<List<Map<String, dynamic>>>();
    final buckets = <String, List<Map<String, dynamic>>>{};
    final subscriptions = <StreamSubscription<dynamic>>[];

    void emit() {
      final merged = <Map<String, dynamic>>[];
      for (final list in buckets.values) {
        merged.addAll(list);
      }
      merged.sort((a, b) {
        final da = tsToDateTime(a['createdAt']);
        final db = tsToDateTime(b['createdAt']);
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
      if (!controller.isClosed) controller.add(merged);
    }

    for (final collection in collections) {
      subscriptions.add(itemsStream(collection, pendingOnly: true).listen(
        (docs) {
          buckets[collection] =
              docs.map((d) => {...d, '_collection': collection}).toList();
          emit();
        },
        onError: (Object error, StackTrace stackTrace) {
          buckets[collection] = const [];
          emit();
        },
      ));
    }

    controller.onCancel = () async {
      for (final sub in subscriptions) {
        await sub.cancel();
      }
      await controller.close();
    };
    return controller.stream;
  }

  Stream<List<Map<String, dynamic>>> _pendingStream(String collection) {
    if (_clientFilteredPending.contains(collection)) {
      return _allStream(collection)
          .map((docs) => docs.where(_isPendingDoc).toList());
    }
    return _firestore
        .collection(collection)
        .where('isApproved', isEqualTo: false)
        .snapshots()
        .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  Stream<List<Map<String, dynamic>>> _approvedStream(String collection) {
    return _firestore
        .collection(collection)
        .where('isApproved', isEqualTo: true)
        .snapshots()
        .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  Future<void> approveItem(String collection, String docId) async {
    if (collection.isEmpty || docId.isEmpty) {
      throw Exception('بيانات غير صالحة: معرّف العنصر أو المجموعة فارغ');
    }
    final doc = await _firestore.collection(collection).doc(docId).get();
    final docData = doc.data() ?? {};
    final title = docData['title'] as String? ??
        docData['name'] as String? ??
        docData['content'] as String? ??
        doc.id;

    if (collection == 'reports') {
      await _firestore.collection('reports').doc(docId).update({
        'status': 'resolved',
        'resolvedAt': FieldValue.serverTimestamp(),
        'resolvedBy': _auth.currentUser?.uid,
      });
    } else if (collection == 'phone_directory' &&
        docData['isDispute'] == true) {
      final oldEntryId = docData['oldEntryId'] as String?;
      final newName = docData['name'] as String?;
      final job = docData['job'] as String?;
      final photoUrl = docData['photoUrl'] as String?;
      if (oldEntryId != null && oldEntryId.isNotEmpty) {
        final updates = <String, dynamic>{
          if (newName != null && newName.isNotEmpty) 'name': newName,
          if (job != null) 'job': job,
          if (job != null) 'title': job,
          if (photoUrl != null) 'photoUrl': photoUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        await _firestore
            .collection('phone_directory')
            .doc(oldEntryId)
            .update(updates);
        await _firestore.collection('phone_directory').doc(docId).delete();
      }
    } else {
      await _firestore.collection(collection).doc(docId).update({
        'isApproved': true,
        'approvedAt': FieldValue.serverTimestamp(),
        'approvedBy': _auth.currentUser?.uid,
      });
    }
    _invalidateContentCache(collection);
    _emitPendingCountEvent(collection);
    try {
      await _logActivity(
        action: 'approve',
        targetCollection: collection,
        targetDocId: docId,
        targetTitle: title,
      );
    } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
    _announceApproval(collection, title.toString(),
        itemId: docId, data: doc.data());
    // إشعار شخصي لمقدم المحتوى: تمت الموافقة على منشورك.
    _notifySubmitter(collection, doc.data(), approved: true, itemId: docId);
  }

  /// حقل المالك/المقدم لكل مجموعة (لإشعاره شخصياً ولcascade الاسم).
  static const Map<String, String> _submitterFieldByCollection = {
    'news': 'authorId',
    'market_products': 'sellerId',
    'obituaries': 'submittedBy',
    'occasions': 'submittedBy',
    'forum_posts': 'userId',
    'shops': 'ownerUid',
    'buy_requests': 'userId',
    'donations': 'userId',
    'phone_directory': 'submittedBy',
    'village_clinics': 'submittedBy',
    'pharmacies': 'submittedBy',
    'medical_labs': 'submittedBy',
    'optical_shops': 'submittedBy',
    'service_providers': 'submittedBy',
    'lost_items': 'userId',
    'village_ads': 'userId',
    'lawyers': 'submittedBy',
    'legal_consultations': 'userId',
    'agriculture_consultations': 'userId',
    'blood_requests': 'userId',
    'blood_donors': 'userId',
    'service_requests': 'userId',
  };

  Future<void> _notifySubmitter(String collection, Map<String, dynamic>? data,
      {required bool approved, String? itemId}) async {
    try {
      final field = _submitterFieldByCollection[collection];
      if (field == null || data == null) return;
      final uid = (data[field] ?? '').toString();
      if (uid.isEmpty) return;
      final label = _labelForCollection(collection);
      final title = approved ? '✅ تمت الموافقة' : '⚠️ ملاحظة من الإدارة';
      final body = approved
          ? 'تمت الموافقة على $label الخاص بك وهو منشور الآن'
          : 'لم يُقبل $label الخاص بك بعد المراجعة — يمكنك التعديل وإعادة الإرسال';
      final route = _routeForCollection(collection, data);
      // مسارك الخاص بالعنصر: صندوق الإشعارات يحوّله لتفاصيل البيان نفسه.
      final inboxRoute = (itemId != null && itemId.isNotEmpty)
          ? NotificationDeepLink.encode(route, collection, itemId)
          : route;
      // 1) صندوق الإشعارات داخل التطبيق (يعمل على كل المنصات)
      await NotificationInboxService.instance.push(
        userId: uid,
        title: title,
        body: body,
        route: inboxRoute,
        kind: approved ? 'approve' : 'reject',
      );
      // 2) FCM مباشر لجهاز المستخدم إن وُجد توكن (أندرويد غالباً)
      final udoc = await _firestore.collection('users').doc(uid).get();
      final token = udoc.data()?['fcmToken'] as String?;
      if (token != null && token.isNotEmpty) {
        RemotePushService.sendToDevice(
          fcmToken: token,
          title: title,
          body: body,
          route: route,
          collection: collection,
          itemId: itemId,
        );
      }
    } catch (e) {
      debugPrint('notifySubmitter failed: $e');
    }
  }

  /// مسار القائمة/الصفحة الذي يفتح النقر عليه. `data` تُستعمل لاختيار صفحة
  /// الخدمة **المستقلة** الصحيحة (فنيون / زراعية / تعليمية) بدل بوّابة ملغاة.
  static String _routeForCollection(String c, [Map<String, dynamic>? data]) {
    switch (c) {
      case 'news':
        return '/news';
      case 'market_products':
      case 'shops':
      case 'buy_requests':
      case 'donations':
        return '/market';
      case 'obituaries':
        return '/obituaries';
      case 'occasions':
        return '/occasions';
      case 'forum_posts':
        return '/forum';
      case 'service_providers':
        return _routeForProviderCategory(data?['category']);
      case 'service_requests':
        return '/services/technicians';
      case 'lost_items':
        return '/services/lost-items';
      case 'upgrade_requests':
        return '/profile';
      case 'village_ads':
        return '/ads';
      case 'lawyers':
      case 'legal_consultations':
        return '/legal';
      case 'agriculture_consultations':
        return '/services/agricultural-advisor';
      case 'phone_directory':
        return '/phone-directory';
      case 'village_clinics':
      case 'pharmacies':
      case 'medical_labs':
      case 'optical_shops':
      case 'medical_center_clinics':
      case 'blood_requests':
      case 'blood_donors':
        return '/medical';
      default:
        return '/';
    }
  }

  /// كل فئة خدمة لها صفحتها المستقلة بمسارها الخاص — النقر على إشعار يفتح
  /// صفحتها هي، لا بوّابة جامعة أُلغيت.
  static String _routeForProviderCategory(Object? category) =>
      switch ('${category ?? ''}') {
        'agricultural' => '/services/agricultural',
        'educational' => '/services/educational',
        _ => '/services/technicians',
      };

  static String _labelForCollection(String c) {
    switch (c) {
      case 'news':
        return 'الخبر';
      case 'market_products':
        return 'المنتج';
      case 'obituaries':
        return 'النعي';
      case 'occasions':
        return 'المناسبة';
      case 'forum_posts':
        return 'المنشور';
      case 'shops':
        return 'المحل';
      case 'village_clinics':
        return 'العيادة';
      case 'medical_labs':
        return 'المعمل';
      case 'optical_shops':
        return 'محل النظارات';
      case 'medical_center_clinics':
        return 'عيادة المركز الخيري';
      case 'service_providers':
        return 'الإضافة في دليل الخدمات';
      case 'lost_items':
        return 'إعلان المفقودات';
      case 'village_ads':
        return 'إعلان القرية';
      case 'lawyers':
        return 'تسجيل المحامي';
      case 'legal_consultations':
        return 'الاستشارة القانونية';
      case 'agriculture_consultations':
        return 'الاستشارة الزراعية';
      case 'phone_directory':
        return 'رقم دليل الهاتف';
      case 'pharmacies':
        return 'الصيدلية';
      case 'blood_requests':
        return 'طلب التبرع';
      case 'blood_donors':
        return 'تسجيل المتبرع';
      case 'donations':
        return 'التبرع';
      case 'buy_requests':
        return 'الطلب';
      case 'upgrade_requests':
        return 'طلب الترقية';
      default:
        return 'المحتوى';
    }
  }

  /// إشعار عام بعد الموافقة/النشر — Push للمواضيع + محلي على جهاز الأدمن.
  /// عند تمرير itemId يصبح النقر موجهاً لتفاصيل العنصر نفسه لا قائمته.
  void _announceApproval(String collection, String itemTitle,
      {String? itemId, Map<String, dynamic>? data}) {
    final topic = kPushTopicForCollection[collection];
    final (title, body, route) = _pushMessageFor(collection, itemTitle, data);
    if (topic != null) {
      RemotePushService.send(
        topic: topic,
        title: title,
        body: body,
        route: route,
        collection: collection,
        itemId: itemId,
      );
    }
    final payload = (itemId != null && itemId.isNotEmpty)
        ? NotificationDeepLink.encode(route, collection, itemId)
        : route;
    NotificationService.showLocalNotification(
      title: title,
      body: body,
      payload: payload,
    );
  }

  static (String title, String body, String route) _pushMessageFor(
      String collection, String item,
      [Map<String, dynamic>? data]) {
    final preview = item.length > 60 ? '${item.substring(0, 60)}…' : item;
    return switch (collection) {
      'news' => ('📰 خبر جديد', preview, '/news'),
      'obituaries' => ('⚰️ تعزية', preview, '/obituaries'),
      'occasions' => ('🎉 مناسبة جديدة', preview, '/occasions'),
      'market_products' => ('🛒 منتج جديد', preview, '/market'),
      'forum_posts' => ('💬 منشور جديد', preview, '/forum'),
      'service_requests' => ('🔔 طلب خدمة', preview, '/services/technicians'),
      'service_providers' => (
          '🧰 خدمة جديدة في الدليل',
          preview,
          _routeForProviderCategory(data?['category'])
        ),
      'lost_items' => (
          '🔎 إعلان مفقودات جديد',
          preview,
          '/services/lost-items'
        ),
      'shops' => ('🏬 محل جديد في السوق', preview, '/market'),
      // «مطلوب» و«تبرعات»: عنوان صحيح ومسار صحيح في جرس الأدمن وصندوق
      // إشعاراته، **بلا موضوع قرية** — لم يطلب المستخدم بثّ كل إضافة إلى
      // آلاف الأجهزة، فبقي الظهور في تبويب السوق كما هو الحال مع
      // `legal_consultations` (المرجع في `kPushTopicForCollection`).
      'buy_requests' => ('🛍️ طلب شراء جديد (مطلوب)', preview, '/market'),
      'donations' => ('🎁 تبرع جديد في السوق', preview, '/market'),
      'village_ads' => ('📢 إعلان جديد في القرية', preview, '/ads'),
      'lawyers' => ('⚖️ محامٍ جديد في السجل', preview, '/legal'),
      'legal_consultations' => ('⚖️ استشارة قانونية جديدة', preview, '/legal'),
      'agriculture_consultations' => (
          '🌱 استشارة زراعية جديدة',
          preview,
          '/services/agricultural-advisor'
        ),
      'medical_center_clinics' => (
          '🏥 عيادة جديدة بالمركز الطبي الخيري',
          preview,
          '/medical'
        ),
      'medical_labs' => ('🧪 معمل تحاليل جديد', preview, '/medical'),
      'optical_shops' => ('👓 محل نظارات جديد', preview, '/medical'),
      'village_clinics' ||
      'pharmacies' ||
      'blood_requests' ||
      'blood_donors' =>
        ('🩺 خدمات طبية', preview, '/medical'),
      _ => ('محتوى جديد', preview, '/'),
    };
  }

  Future<void> rejectItem(String collection, String docId) async {
    if (collection.isEmpty || docId.isEmpty) {
      throw Exception('بيانات غير صالحة: معرّف العنصر أو المجموعة فارغ');
    }
    final snapshot = await _firestore.collection(collection).doc(docId).get();
    if (collection == 'reports') {
      await _firestore.collection('reports').doc(docId).update({
        'status': 'dismissed',
        'dismissedAt': FieldValue.serverTimestamp(),
        'dismissedBy': _auth.currentUser?.uid,
      });
    } else {
      await _firestore.collection(collection).doc(docId).update({
        'isApproved': false,
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectedBy': _auth.currentUser?.uid,
      });
    }
    _invalidateContentCache(collection);
    _emitPendingCountEvent(collection);
    try {
      await _logActivity(
        action: 'reject',
        targetCollection: collection,
        targetDocId: docId,
      );
    } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
    _notifySubmitter(collection, snapshot.data(),
        approved: false, itemId: docId);
  }

  Future<void> deleteItem(String collection, String docId) async {
    if (collection.isEmpty || docId.isEmpty) {
      throw Exception('بيانات غير صالحة: معرّف العنصر أو المجموعة فارغ');
    }
    final doc = await _firestore.collection(collection).doc(docId).get();
    final title = doc.data()?['title'] as String? ??
        doc.data()?['name'] as String? ??
        doc.data()?['content'] as String? ??
        doc.id;
    // تنظيف الأيتام أولاً (تعليقات/إعجابات/تقييمات/تنبيهات مخزون/تعازي/حضور)
    // ثم حذف الوثيقة نفسها، فصور ImgBB للمنتجات.
    await ContentCleanupService.cleanupForDeleted(
        _firestore, collection, docId);
    await _firestore.collection(collection).doc(docId).delete();
    if (collection == 'users') {
      unawaited(UserPresenceService.instance.decrementTotalUsers());
    }
    if (collection == 'market_products') {
      final urls = <String>[
        ...((doc.data()?['imageUrls'] as List?)?.whereType<String>() ??
            const <String>[]),
        if ((doc.data()?['imageUrl'] ?? '') is String &&
            (doc.data()?['imageUrl'] as String?)?.isNotEmpty == true)
          doc.data()!['imageUrl'] as String,
      ];
      final uploader = ImageUploadService();
      for (final url in urls.toSet()) {
        try {
          await uploader.deleteImage(url);
        } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
      }
    }
    _invalidateContentCache(collection);
    if (collection == 'shops') {
      _invalidateContentCache('market_products');
      unawaited(CacheService.invalidateProducts());
      unawaited(CacheService.invalidateShops());
    }
    _emitPendingCountEvent(collection);
    try {
      await _logActivity(
        action: 'delete',
        targetCollection: collection,
        targetDocId: docId,
        targetTitle: title,
      );
    } catch (e) {
      debugPrint('[AdminService] ignored error: $e');
    }
  }

  void _invalidateContentCache(String collection) {
    switch (collection) {
      case 'market_products':
        CacheService.invalidateProducts();
        break;
      case 'news':
        CacheService.invalidateNews();
        break;
      case 'forum_posts':
        CacheService.invalidateForumPosts();
        break;
      case 'obituaries':
        CacheService.invalidateObituaries();
        break;
      case 'occasions':
        CacheService.invalidateOccasions();
        break;
      case 'phone_directory':
        CacheService.invalidatePhoneDirectory();
        break;
      case 'service_providers':
        CacheService.invalidateServiceProviders();
        break;
      case 'lost_items':
        CacheService.invalidateLostItems();
        break;
      case 'village_ads':
        CacheService.invalidateVillageAds();
        break;
      case 'lawyers':
        CacheService.invalidateLawyers();
        break;
      case 'legal_consultations':
        CacheService.invalidateLegalConsultations();
        break;
      case 'village_clinics':
        CacheService.invalidateVillageClinics();
        break;
      case 'pharmacies':
        CacheService.invalidatePharmacies();
        break;
      case 'medical_labs':
        CacheService.invalidateMedicalLabs();
        break;
      case 'optical_shops':
        CacheService.invalidateOpticalShops();
        break;
      case 'medical_center_clinics':
        CacheService.invalidateMedicalCenterClinics();
        break;
      case 'blood_requests':
        CacheService.invalidateBloodRequests();
        break;
      case 'blood_donors':
        CacheService.invalidateBloodDonors();
        break;
      case 'shops':
        CacheService.invalidateShops();
        break;
      case 'buy_requests':
        CacheService.invalidateBuyRequests();
        break;
      case 'donations':
        CacheService.invalidateDonations();
        break;
      case 'medical':
        CacheService.invalidateMedical();
        break;
      default:
        // Collections without a dedicated cache key — no invalidation needed.
        break;
    }
  }

  Future<void> _logActivity({
    required String action,
    required String targetCollection,
    required String targetDocId,
    String? targetTitle,
  }) async {
    final uid = _auth.currentUser?.uid ?? 'unknown';
    await _firestore.collection('activity_log').add({
      'adminId': uid,
      'action': action,
      'targetCollection': targetCollection,
      'targetDocId': targetDocId,
      if (targetTitle != null) 'targetTitle': targetTitle,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, int>> fetchPendingCounts() async {
    final results = await Future.wait([
      _pendingCountOnce('news'),
      _pendingCountOnce('market_products'),
      _pendingCountOnce('obituaries'),
      _pendingCountOnce('occasions'),
      _pendingCountOnce('forum_posts'),
      _statusPendingCount('seller_requests'),
      _pendingCountOnce('phone_directory'),
      _pendingCountOnce('village_clinics'),
      _pendingCountOnce('pharmacies'),
      _pendingCountOnce('blood_requests'),
      _pendingCountOnce('blood_donors'),
      _pendingCountOnce('shops'),
      _pendingCountOnce('service_providers'),
      _pendingCountOnce('medical_center_clinics'),
      _pendingCountOnce('medical_labs'),
      _pendingCountOnce('lost_items'),
      _pendingCountOnce('optical_shops'),
      _pendingCountOnce('village_ads'),
      _pendingCountOnce('lawyers'),
      _pendingCountOnce('legal_consultations'),
      _pendingCountOnce('agriculture_consultations'),
      _pendingCountOnce('buy_requests'),
      _pendingCountOnce('donations'),
      _statusPendingCount('upgrade_requests'),
      _statusPendingCount('reports'),
    ]);
    return {
      'news': results[0],
      'market_products': results[1],
      'obituaries': results[2],
      'occasions': results[3],
      'forum_posts': results[4],
      'seller_requests': results[5],
      'phone_directory': results[6],
      'village_clinics': results[7],
      'pharmacies': results[8],
      'blood_requests': results[9],
      'blood_donors': results[10],
      'shops': results[11],
      'service_providers': results[12],
      'medical_center_clinics': results[13],
      'medical_labs': results[14],
      'lost_items': results[15],
      'optical_shops': results[16],
      'village_ads': results[17],
      'lawyers': results[18],
      'legal_consultations': results[19],
      'agriculture_consultations': results[20],
      'buy_requests': results[21],
      'donations': results[22],
      'upgrade_requests': results[23],
      'reports': results[24],
    };
  }

  /// عدّ معلّقات مجموعة واحدة موزَّعًا على قيم حقل تصنيف: لكل قيمة عدّها
  /// المستقل، ومفتاح `'*'` هو الباقي (إجمالي المعلّقات ناقص ما أخذته القيم).
  ///
  /// لا يُقرأ أي مستند: كل عدٍّ `count()` على مساواتين فقط، فلا فهرس مركّب
  /// جديد. والباقي يُحسب بالطرح لا باستعلام «ليس كذلك»، لأن Firestore يُسقِط
  /// من `not-in` الوثائق التي لا تملك الحقل أصلًا — وهي السجلات القديمة التي
  /// يجب أن تبقى قابلة للمراجعة.
  Future<Map<String, int>> fetchGroupPendingCounts(
      String collection, String field, List<String> values,
      {bool strict = false}) async {
    final out = <String, int>{};
    final total = collection == 'seller_requests'
        ? await _statusPendingCount(collection, strict: strict)
        : await _pendingCountOnce(collection, strict: strict);
    var claimed = 0;
    for (final value in values) {
      final count =
          await _pendingCountWhere(collection, field, value, strict: strict);
      out[value] = count;
      claimed += count;
    }
    out['*'] = claimed > total ? 0 : total - claimed;
    return out;
  }

  Future<int> _pendingCountWhere(String collection, String field, String value,
      {bool strict = false}) async {
    try {
      final snap = await _firestore
          .collection(collection)
          .where('isApproved', isEqualTo: false)
          .where(field, isEqualTo: value)
          .count()
          .get();
      return snap.count ?? 0;
    } catch (_) {
      if (strict) rethrow;
      return 0;
    }
  }

  Future<int> _statusPendingCount(String collection,
      {bool strict = false}) async {
    try {
      final snap = await _firestore
          .collection(collection)
          .where('status', isEqualTo: 'pending')
          .count()
          .get();
      return snap.count ?? 0;
    } catch (_) {
      if (strict) rethrow;
      return 0;
    }
  }

  Stream<List<Map<String, dynamic>>> getPendingSellerRequestsStream() {
    return _firestore
        .collection('seller_requests')
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  Stream<List<Map<String, dynamic>>> getAllSellerRequestsStream() {
    return _firestore
        .collection('seller_requests')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  Future<void> approveSellerRequest(String docId, {String? notes}) async {
    final adminId = _auth.currentUser?.uid ?? 'unknown';
    await _firestore.collection('seller_requests').doc(docId).update({
      'status': 'approved',
      'adminNotes': notes,
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': adminId,
    });

    // Create seller profile
    final requestDoc =
        await _firestore.collection('seller_requests').doc(docId).get();
    if (requestDoc.exists) {
      final data = requestDoc.data()!;
      final reqType = (data['requestedSellerType'] as String?) ?? 'regular';
      final profile = {
        'userId': data['userId'],
        'name': data['shopName'],
        'bio': data['shopDescription'],
        'phone': data['userPhone'],
        'address': data['shopAddress'],
        'categories': data['categories'] ?? [],
        'sellerType': reqType,
        'rating': 0.0,
        'reviewCount': 0,
        'totalProducts': 0,
        'totalSales': 0,
        'isVerified': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await _firestore
          .collection('seller_profiles')
          .doc(data['userId'])
          .set(profile);

      // Apply the requested seller type + promote user to seller
      await _firestore.collection('users').doc(data['userId']).set(
          {'role': 'seller', 'sellerType': reqType}, SetOptions(merge: true));
      await CacheService.invalidateUser(data['userId'] as String);
      _notifySellerRequest(data['userId'] as String?, approved: true);
    }

    await _logActivity(
      action: 'approve',
      targetCollection: 'seller_requests',
      targetDocId: docId,
      targetTitle: 'طلب متجر',
    );
    _emitPendingCountEvent('seller_requests');
  }

  Future<void> rejectSellerRequest(String docId, {String? notes}) async {
    final adminId = _auth.currentUser?.uid ?? 'unknown';
    final reqSnap =
        await _firestore.collection('seller_requests').doc(docId).get();
    await _firestore.collection('seller_requests').doc(docId).update({
      'status': 'rejected',
      'adminNotes': notes,
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': adminId,
    });

    await _logActivity(
      action: 'reject',
      targetCollection: 'seller_requests',
      targetDocId: docId,
      targetTitle: 'طلب متجر',
    );
    _emitPendingCountEvent('seller_requests');
    _notifySellerRequest(reqSnap.data()?['userId'] as String?, approved: false);
  }

  /// إشعار شخصي لصاحب طلب البائعية عند القبول/الرفض.
  Future<void> _notifySellerRequest(String? uid,
      {required bool approved}) async {
    if (uid == null || uid.isEmpty) return;
    try {
      final title =
          approved ? '🎉 مبروك، أصبحت بائعاً' : '⚠️ بخصوص طلب البائعية';
      final body = approved
          ? 'تمت الموافقة على طلبك لفتح متجر — أصبحت الآن قادراً على إضافة منتجاتك ومحلك'
          : 'لم يُقبل طلب فتح المتجر — راجع السبب في ملفك الشخصي وأعد المحاولة';
      await NotificationInboxService.instance.push(
        userId: uid,
        title: title,
        body: body,
        route: '/profile',
        kind: approved ? 'approve' : 'reject',
      );
      final udoc = await _firestore.collection('users').doc(uid).get();
      final token = udoc.data()?['fcmToken'] as String?;
      if (token == null || token.isEmpty) return;
      await RemotePushService.sendToDevice(
        fcmToken: token,
        title: title,
        body: body,
        route: '/profile',
      );
    } catch (e) {
      debugPrint('notifySellerRequest failed: $e');
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // Upgrade Requests (ترقية الحساب)
  // ═══════════════════════════════════════════════════════════════
  Stream<List<Map<String, dynamic>>> getPendingUpgradeRequestsStream() {
    return _firestore
        .collection('upgrade_requests')
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  Stream<List<Map<String, dynamic>>> getAllUpgradeRequestsStream() {
    return _firestore
        .collection('upgrade_requests')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  // ═══════════════════════════════════════════════════════════════
  // Content Moderation Reports (بلاغات المحتوى المسيء)
  // ═══════════════════════════════════════════════════════════════
  Stream<List<Map<String, dynamic>>> getPendingReportsStream() {
    return _firestore
        .collection('reports')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  Stream<List<Map<String, dynamic>>> getAllReportsStream() {
    return _firestore.collection('reports').snapshots().map((snapshot) =>
        snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  Future<void> approveUpgradeRequest(String docId, {String? notes}) async {
    final adminUid = _auth.currentUser?.uid ?? 'unknown';
    final reqSnap =
        await _firestore.collection('upgrade_requests').doc(docId).get();
    if (!reqSnap.exists) return;
    final data = reqSnap.data()!;
    final userId = data['userId'] as String;
    final type = (data['type'] as String?) ?? 'seller';
    final targetType = (data['targetType'] as String?) ?? 'regular';
    final targetTitle = (data['targetTitle'] as String?) ?? '';

    await _firestore.collection('upgrade_requests').doc(docId).update({
      'status': 'approved',
      'adminNotes': notes,
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': adminUid,
    });

    if (type == 'seller') {
      final sType = switch (targetType) {
        'superSeller' || 'super_seller' => 'super_seller',
        'goldSeller' || 'gold' => 'gold',
        'premiumSeller' || 'premium' => 'premium',
        _ => 'regular',
      };
      await _firestore.collection('users').doc(userId).set({
        'role': 'seller',
        'sellerType': sType,
      }, SetOptions(merge: true));

      final spRef = _firestore.collection('seller_profiles').doc(userId);
      final spSnap = await spRef.get();
      if (spSnap.exists) {
        await spRef.update({
          'sellerType': sType,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await spRef.set({
          'userId': userId,
          'name': data['userName'] ?? '',
          'phone': data['userPhone'] ?? '',
          'sellerType': sType,
          'rating': 0.0,
          'reviewCount': 0,
          'totalProducts': 0,
          'totalSales': 0,
          'isVerified': true,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await _syncSellerTypeToContent(userId, sType);
    } else {
      await _firestore.collection('users').doc(userId).set({
        'role': targetType,
      }, SetOptions(merge: true));
    }

    await CacheService.invalidateUser(userId);

    try {
      final notifTitle = 'تهانينا! تمت الموافقة على طلب ترقية حسابك 🎉';
      final notifBody = 'تمت ترقية حسابك إلى: $targetTitle بنجاح.';
      await NotificationInboxService.instance.push(
        userId: userId,
        title: notifTitle,
        body: notifBody,
        route: '/profile',
        kind: 'approve',
      );
      final udoc = await _firestore.collection('users').doc(userId).get();
      final token = udoc.data()?['fcmToken'] as String?;
      if (token != null && token.isNotEmpty) {
        await RemotePushService.sendToDevice(
          fcmToken: token,
          title: notifTitle,
          body: notifBody,
          route: '/profile',
        );
      }
    } catch (e) {
      debugPrint('notify upgrade approval failed: $e');
    }

    await _logActivity(
      action: 'approve',
      targetCollection: 'upgrade_requests',
      targetDocId: docId,
      targetTitle:
          'ترقية: $targetTitle للمستخدم: ${data['userName'] ?? userId}',
    );
    _emitPendingCountEvent('upgrade_requests');
  }

  Future<void> rejectUpgradeRequest(String docId, {String? notes}) async {
    final adminUid = _auth.currentUser?.uid ?? 'unknown';
    final reqSnap =
        await _firestore.collection('upgrade_requests').doc(docId).get();
    if (!reqSnap.exists) return;
    final data = reqSnap.data()!;
    final userId = data['userId'] as String;
    final targetTitle = (data['targetTitle'] as String?) ?? '';

    await _firestore.collection('upgrade_requests').doc(docId).update({
      'status': 'rejected',
      'adminNotes': notes,
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': adminUid,
    });

    try {
      final notifTitle = 'بخصوص طلب ترقية الحساب';
      final notifBody = notes != null && notes.isNotEmpty
          ? 'تم رفض طلب الترقية إلى $targetTitle. السبب: $notes'
          : 'نعتذر، لم تتم الموافقة على طلب ترقية حسابك إلى $targetTitle حالياً.';
      await NotificationInboxService.instance.push(
        userId: userId,
        title: notifTitle,
        body: notifBody,
        route: '/profile',
        kind: 'reject',
      );
    } catch (e) {
      debugPrint('notify upgrade rejection failed: $e');
    }

    await _logActivity(
      action: 'reject',
      targetCollection: 'upgrade_requests',
      targetDocId: docId,
      targetTitle:
          'رفض ترقية: $targetTitle للمستخدم: ${data['userName'] ?? userId}',
    );
    _emitPendingCountEvent('upgrade_requests');
  }

  // Seller Profiles
  Stream<List<Map<String, dynamic>>> getAllSellerProfilesStream() {
    return _firestore
        .collection('seller_profiles')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  // Product Reviews
  Stream<List<Map<String, dynamic>>> getAllReviewsStream() {
    return _firestore
        .collection('product_reviews')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }
}
