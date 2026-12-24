import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CacheKeys {
  static const products = 'cache_products';
  static const news = 'cache_news';
  static const forumPosts = 'cache_posts';
  static const obituaries = 'cache_obituaries';
  static const occasions = 'cache_occasions';
  static const emergency = 'cache_emergency';
  static const phone = 'cache_phone';
  static const village = 'cache_village';
  static const shops = 'cache_shops';
  static const donations = 'cache_donations';
  static const buyRequests = 'cache_buy_requests';
  static const medical = 'cache_medical';
  static const serviceProviders = 'cache_service_providers';
  static const lostItems = 'cache_lost_items';
  static const villageAds = 'cache_village_ads';
  static const lawyers = 'cache_lawyers';
  static const legalConsultations = 'cache_legal_consultations';
  static const bloodRequests = 'cache_blood_requests';
  static const bloodDonors = 'cache_blood_donors';
  static const medicalCenterClinics = 'cache_medical_center_clinics';
  static const villageClinics = 'cache_village_clinics';
  static const pharmacies = 'cache_pharmacies';
  static const medicalLabs = 'cache_medical_labs';
  static const opticalShops = 'cache_optical_shops';
}

class CacheStats {
  final int hits;
  final int misses;
  final int totalSizeBytes;
  final int entryCount;

  const CacheStats({
    this.hits = 0,
    this.misses = 0,
    this.totalSizeBytes = 0,
    this.entryCount = 0,
  });

  double get hitRate {
    final total = hits + misses;
    if (total == 0) return 0.0;
    return hits / total;
  }
}

class CacheService {
  static const _prefsTsSuffix = '_ts';
  static const _prefsSizeSuffix = '_size';
  static const _prefsKeyUser = 'cache_user_';

  /// الحد الأقصى للحجم بالبايت لكل مفتاح كاش (تقريبي حسب حجم JSON المخزّن).
  /// SharedPreferences له حد عمليumen يبلغ بضعة ميغابايتes لكل مفتاح.
  static final Map<String, int> _maxSizeBytes = {
    CacheKeys.products: 500 * 1024, // 500KB
    CacheKeys.news: 300 * 1024, // 300KB
    CacheKeys.forumPosts: 300 * 1024, // 300KB
    CacheKeys.obituaries: 200 * 1024, // 200KB
    CacheKeys.occasions: 200 * 1024, // 200KB
    CacheKeys.emergency: 100 * 1024, // 100KB
    CacheKeys.phone: 200 * 1024, // 200KB
    CacheKeys.village: 100 * 1024, // 100KB
    CacheKeys.shops: 300 * 1024, // 300KB
    CacheKeys.donations: 200 * 1024, // 200KB
    CacheKeys.buyRequests: 200 * 1024, // 200KB
    CacheKeys.medical: 300 * 1024, // 300KB
    CacheKeys.serviceProviders: 300 * 1024, // 300KB
    CacheKeys.lostItems: 200 * 1024, // 200KB
    CacheKeys.villageAds: 200 * 1024, // 200KB
    CacheKeys.lawyers: 150 * 1024, // 150KB
    CacheKeys.legalConsultations: 150 * 1024, // 150KB
    CacheKeys.bloodRequests: 150 * 1024, // 150KB
    CacheKeys.bloodDonors: 150 * 1024, // 150KB
    CacheKeys.medicalCenterClinics: 150 * 1024, // 150KB
    CacheKeys.villageClinics: 150 * 1024, // 150KB
    CacheKeys.pharmacies: 150 * 1024, // 150KB
    CacheKeys.medicalLabs: 150 * 1024, // 150KB
    CacheKeys.opticalShops: 150 * 1024, // 150KB
  };

  static final Map<String, Duration> _ttls = {
    CacheKeys.products: const Duration(hours: 2),
    CacheKeys.news: const Duration(hours: 2),
    CacheKeys.forumPosts: const Duration(hours: 2),
    CacheKeys.obituaries: const Duration(minutes: 30),
    CacheKeys.occasions: const Duration(hours: 1),
    CacheKeys.emergency: const Duration(hours: 24),
    CacheKeys.phone: const Duration(hours: 4),
    CacheKeys.village: const Duration(hours: 24),
    CacheKeys.shops: const Duration(hours: 4),
    CacheKeys.donations: const Duration(hours: 1),
    CacheKeys.buyRequests: const Duration(minutes: 30),
    CacheKeys.medical: const Duration(hours: 4),
    CacheKeys.serviceProviders: const Duration(hours: 4),
    CacheKeys.lostItems: const Duration(hours: 2),
    CacheKeys.villageAds: const Duration(hours: 2),
    CacheKeys.lawyers: const Duration(hours: 6),
    CacheKeys.legalConsultations: const Duration(hours: 6),
    CacheKeys.bloodRequests: const Duration(hours: 4),
    CacheKeys.bloodDonors: const Duration(hours: 4),
    CacheKeys.medicalCenterClinics: const Duration(hours: 6),
    CacheKeys.villageClinics: const Duration(hours: 4),
    CacheKeys.pharmacies: const Duration(hours: 4),
    CacheKeys.medicalLabs: const Duration(hours: 4),
    CacheKeys.opticalShops: const Duration(hours: 4),
  };

  // عدادات الإصابات والفشل للإحصاء (تُعاد عند كل تشغيل للتطبيق).
  static int _hits = 0;
  static int _misses = 0;

  static Future<SharedPreferences> get _instance => SharedPreferences.getInstance();

  static Duration _ttlFor(String key) => _ttls[key] ?? const Duration(hours: 2);
  static int _maxSizeFor(String key) => _maxSizeBytes[key] ?? 500 * 1024;

  // ════════════════════════════════════════════════════════════════════
  // دوال الحفظ والاسترجاع للقوائم
  // ════════════════════════════════════════════════════════════════════

  static Future<void> saveProducts(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.products, data);
  static Future<List<Map<String, dynamic>>?> getProducts({
    Duration maxAge = const Duration(hours: 2),
  }) => getList(CacheKeys.products, maxAge: maxAge);

  static Future<void> saveNews(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.news, data);
  static Future<List<Map<String, dynamic>>?> getNews({
    Duration maxAge = const Duration(hours: 2),
  }) => getList(CacheKeys.news, maxAge: maxAge);

  static Future<void> saveForumPosts(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.forumPosts, data);
  static Future<List<Map<String, dynamic>>?> getForumPosts({
    Duration maxAge = const Duration(hours: 2),
  }) => getList(CacheKeys.forumPosts, maxAge: maxAge);

  static Future<void> saveObituaries(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.obituaries, data);
  static Future<List<Map<String, dynamic>>?> getObituaries({
    Duration maxAge = const Duration(minutes: 30),
  }) => getList(CacheKeys.obituaries, maxAge: maxAge);

  static Future<void> saveOccasions(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.occasions, data);
  static Future<List<Map<String, dynamic>>?> getOccasions({
    Duration maxAge = const Duration(hours: 1),
  }) => getList(CacheKeys.occasions, maxAge: maxAge);

  static Future<void> saveEmergencyContacts(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.emergency, data);
  static Future<List<Map<String, dynamic>>?> getEmergencyContacts({
    Duration maxAge = const Duration(hours: 24),
  }) => getList(CacheKeys.emergency, maxAge: maxAge);

  static Future<void> savePhoneDirectory(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.phone, data);
  static Future<List<Map<String, dynamic>>?> getPhoneDirectory({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.phone, maxAge: maxAge);

  static Future<void> saveVillageInfo(Map<String, dynamic> data) =>
      saveSingle(CacheKeys.village, data);
  static Future<Map<String, dynamic>?> getVillageInfo({
    Duration maxAge = const Duration(hours: 24),
  }) => getSingle(CacheKeys.village, maxAge: maxAge);

  static Future<void> saveShops(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.shops, data);
  static Future<List<Map<String, dynamic>>?> getShops({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.shops, maxAge: maxAge);

  static Future<void> saveDonations(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.donations, data);
  static Future<List<Map<String, dynamic>>?> getDonations({
    Duration maxAge = const Duration(hours: 1),
  }) => getList(CacheKeys.donations, maxAge: maxAge);

  static Future<void> saveBuyRequests(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.buyRequests, data);
  static Future<List<Map<String, dynamic>>?> getBuyRequests({
    Duration maxAge = const Duration(minutes: 30),
  }) => getList(CacheKeys.buyRequests, maxAge: maxAge);

  static Future<void> saveMedical(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.medical, data);
  static Future<List<Map<String, dynamic>>?> getMedical({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.medical, maxAge: maxAge);

  static Future<void> saveServiceProviders(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.serviceProviders, data);
  static Future<List<Map<String, dynamic>>?> getServiceProviders({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.serviceProviders, maxAge: maxAge);

  static Future<void> saveLostItems(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.lostItems, data);
  static Future<List<Map<String, dynamic>>?> getLostItems({
    Duration maxAge = const Duration(hours: 2),
  }) => getList(CacheKeys.lostItems, maxAge: maxAge);

  static Future<void> saveVillageAds(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.villageAds, data);
  static Future<List<Map<String, dynamic>>?> getVillageAds({
    Duration maxAge = const Duration(hours: 2),
  }) => getList(CacheKeys.villageAds, maxAge: maxAge);

  static Future<void> saveLawyers(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.lawyers, data);
  static Future<List<Map<String, dynamic>>?> getLawyers({
    Duration maxAge = const Duration(hours: 6),
  }) => getList(CacheKeys.lawyers, maxAge: maxAge);

  static Future<void> saveLegalConsultations(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.legalConsultations, data);
  static Future<List<Map<String, dynamic>>?> getLegalConsultations({
    Duration maxAge = const Duration(hours: 6),
  }) => getList(CacheKeys.legalConsultations, maxAge: maxAge);

  static Future<void> saveBloodRequests(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.bloodRequests, data);
  static Future<List<Map<String, dynamic>>?> getBloodRequests({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.bloodRequests, maxAge: maxAge);

  static Future<void> saveBloodDonors(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.bloodDonors, data);
  static Future<List<Map<String, dynamic>>?> getBloodDonors({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.bloodDonors, maxAge: maxAge);

  static Future<void> saveMedicalCenterClinics(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.medicalCenterClinics, data);
  static Future<List<Map<String, dynamic>>?> getMedicalCenterClinics({
    Duration maxAge = const Duration(hours: 6),
  }) => getList(CacheKeys.medicalCenterClinics, maxAge: maxAge);

  static Future<void> saveVillageClinics(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.villageClinics, data);
  static Future<List<Map<String, dynamic>>?> getVillageClinics({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.villageClinics, maxAge: maxAge);

  static Future<void> savePharmacies(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.pharmacies, data);
  static Future<List<Map<String, dynamic>>?> getPharmacies({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.pharmacies, maxAge: maxAge);

  static Future<void> saveMedicalLabs(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.medicalLabs, data);
  static Future<List<Map<String, dynamic>>?> getMedicalLabs({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.medicalLabs, maxAge: maxAge);

  static Future<void> saveOpticalShops(List<Map<String, dynamic>> data) =>
      saveList(CacheKeys.opticalShops, data);
  static Future<List<Map<String, dynamic>>?> getOpticalShops({
    Duration maxAge = const Duration(hours: 4),
  }) => getList(CacheKeys.opticalShops, maxAge: maxAge);

  // ════════════════════════════════════════════════════════════════════
  // بيانات المستخدم الفردية
  // ════════════════════════════════════════════════════════════════════

  static Future<void> saveUser(String uid, Map<String, dynamic> data) =>
      saveSingle('$_prefsKeyUser$uid', data);

  static Future<Map<String, dynamic>?> getUser(String uid) async {
    final raw = await _readRaw('$_prefsKeyUser$uid');
    if (raw == null) return null;
    try {
      final decoded = json.decode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  // ════════════════════════════════════════════════════════════════════
  // إبطال الكاش
  // ════════════════════════════════════════════════════════════════════

  static Future<void> invalidateProducts() => _invalidate(CacheKeys.products);
  static Future<void> invalidateNews() => _invalidate(CacheKeys.news);
  static Future<void> invalidateForumPosts() => _invalidate(CacheKeys.forumPosts);
  static Future<void> invalidateObituaries() => _invalidate(CacheKeys.obituaries);
  static Future<void> invalidateOccasions() => _invalidate(CacheKeys.occasions);
  static Future<void> invalidateEmergencyContacts() =>
      _invalidate(CacheKeys.emergency);
  static Future<void> invalidatePhoneDirectory() => _invalidate(CacheKeys.phone);
  static Future<void> invalidateVillageInfo() => _invalidate(CacheKeys.village);
  static Future<void> invalidateShops() => _invalidate(CacheKeys.shops);
  static Future<void> invalidateDonations() => _invalidate(CacheKeys.donations);
  static Future<void> invalidateBuyRequests() => _invalidate(CacheKeys.buyRequests);
  static Future<void> invalidateMedical() => _invalidate(CacheKeys.medical);
  static Future<void> invalidateServiceProviders() =>
      _invalidate(CacheKeys.serviceProviders);
  static Future<void> invalidateLostItems() => _invalidate(CacheKeys.lostItems);
  static Future<void> invalidateVillageAds() => _invalidate(CacheKeys.villageAds);
  static Future<void> invalidateLawyers() => _invalidate(CacheKeys.lawyers);
  static Future<void> invalidateLegalConsultations() =>
      _invalidate(CacheKeys.legalConsultations);
  static Future<void> invalidateBloodRequests() =>
      _invalidate(CacheKeys.bloodRequests);
  static Future<void> invalidateBloodDonors() => _invalidate(CacheKeys.bloodDonors);
  static Future<void> invalidateMedicalCenterClinics() =>
      _invalidate(CacheKeys.medicalCenterClinics);
  static Future<void> invalidateVillageClinics() =>
      _invalidate(CacheKeys.villageClinics);
  static Future<void> invalidatePharmacies() => _invalidate(CacheKeys.pharmacies);
  static Future<void> invalidateMedicalLabs() => _invalidate(CacheKeys.medicalLabs);
  static Future<void> invalidateOpticalShops() =>
      _invalidate(CacheKeys.opticalShops);
  static Future<void> invalidateUser(String uid) => _invalidate('$_prefsKeyUser$uid');

  // ════════════════════════════════════════════════════════════════════
  // منطق التخزين interno
  // ════════════════════════════════════════════════════════════════════

  static Future<void> saveList(String key, List<Map<String, dynamic>> data) async {
    final prefs = await _instance;
    final normalized = _normalizeListForCache(data);
    final encoded = json.encode(normalized);
    final sizeBytes = encoded.length;

    // التحقق من حد الحجم
    final maxSize = _maxSizeFor(key);
    if (sizeBytes > maxSize) {
      // محاولة تقطيع البيانات إلى أجزاء أصغر إذا كانت كبيرة جدًا
      // في هذه الحالة نعيد المحاولة مع تقطيع
      _saveListChunked(prefs, key, normalized, sizeBytes);
    } else {
      await prefs.setString(key, encoded);
      await prefs.setInt('$key$_prefsTsSuffix', DateTime.now().millisecondsSinceEpoch);
      await prefs.setInt('$key$_prefsSizeSuffix', sizeBytes);
    }
  }

  static Future<void> _saveListChunked(
      SharedPreferences prefs,
      String key,
      List<Map<String, dynamic>> normalized,
      int totalSize,
  ) async {
    // إذا كانت البيانات تتجاوز الحد، نحفظ جزءًا منها مع إشارة للتقطيع
    final chunkSize = (_maxSizeFor(key) * 0.8).round(); // 80% من الحد كمساحة آمنة
    final chunk = normalized.takeWhile((item) {
      final itemSize = json.encode(item).length;
      return chunkSize > itemSize;
    }).toList();

    final encoded = json.encode(chunk);
    await prefs.setString(key, encoded);
    await prefs.setInt('$key$_prefsTsSuffix', DateTime.now().millisecondsSinceEpoch);
    await prefs.setInt('$key$_prefsSizeSuffix', encoded.length);
    await prefs.setBool('${key}_truncated', true);
  }

  static Future<List<Map<String, dynamic>>?> getList(
      String key, {
        Duration? maxAge,
      }) async {
    final raw = await _readRaw(key, maxAge ?? _ttlFor(key));
    if (raw == null) {
      _misses++;
      return null;
    }
    _hits++;
    try {
      final decoded = List<Map<String, dynamic>>.from(json.decode(raw));
      return decoded;
    } catch (_) {
      _misses++;
      return null;
    }
  }

  static Future<void> saveSingle(String key, Map<String, dynamic> data) async {
    final prefs = await _instance;
    final normalized = _normalizeMapForCache(data);
    final encoded = json.encode(normalized);
    final sizeBytes = encoded.length;

    final maxSize = _maxSizeFor(key);
    if (sizeBytes > maxSize) {
      await prefs.setString(key, encoded); // لا نمنع الحفظ بالكامل، فقط نسجّل الحجم
    }
    await prefs.setString(key, encoded);
    await prefs.setInt('$key$_prefsTsSuffix', DateTime.now().millisecondsSinceEpoch);
    await prefs.setInt('$key$_prefsSizeSuffix', sizeBytes);
  }

  static Future<Map<String, dynamic>?> getSingle(
      String key, {
        Duration? maxAge,
      }) async {
    final raw = await _readRaw(key, maxAge ?? _ttlFor(key));
    if (raw == null) {
      _misses++;
      return null;
    }
    _hits++;
    try {
      final decoded = json.decode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      _misses++;
      return null;
    } catch (_) {
      _misses++;
      return null;
    }
  }

  static Future<void> invalidate(String key) => _invalidate(key);

  static Future<void> clearAll() async {
    final prefs = await _instance;
    final keys = prefs.getKeys();
    final cacheKeys = keys.where((k) => k.startsWith('cache_')).toList();
    for (final key in cacheKeys) {
      await prefs.remove(key);
      await prefs.remove('${key}_ts');
      await prefs.remove('${key}_size');
      await prefs.remove('${key}_truncated');
    }
    _hits = 0;
    _misses = 0;
  }

  /// إحصائيات الكاش الحالية للمراقبة والتصحيح.
  static Future<CacheStats> getStats() async {
    final prefs = await _instance;
    final keys = prefs.getKeys();
    int totalSize = 0;
    int count = 0;
    for (final key in keys) {
      if (key.endsWith('_ts') || key.endsWith('_size') || key.endsWith('_truncated')) {
        continue;
      }
      if (key.startsWith('cache_') || key.startsWith('cache_user_')) {
        count++;
        final size = prefs.getInt('${key}_size') ?? 0;
        totalSize += size;
      }
    }
    return CacheStats(
      hits: _hits,
      misses: _misses,
      totalSizeBytes: totalSize,
      entryCount: count,
    );
  }

  /// تنظيف الكاشات المنتهية الصلاحية عند بدء التطبيق.
  static Future<void> cleanupExpired() async {
    final prefs = await _instance;
    final keys = prefs.getKeys();
    final cacheKeys = keys.where((k) => k.endsWith('_ts')).toList();
    for (final tsKey in cacheKeys) {
      final baseKey = tsKey.substring(0, tsKey.length - 3);
      final ts = prefs.getInt(tsKey);
      if (ts == null) continue;
      final ttl = _ttlFor(baseKey);
      final age = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ts));
      if (age > ttl) {
        await prefs.remove(baseKey);
        await prefs.remove(tsKey);
        await prefs.remove('${baseKey}_size');
        await prefs.remove('${baseKey}_truncated');
      }
    }
  }

  static dynamic _normalizeValue(dynamic value) {
    if (value is Timestamp) {
      return value.millisecondsSinceEpoch;
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    if (value is FieldValue) {
      return null;
    }
    if (value is Map) {
      return _normalizeMapForCache(Map<String, dynamic>.from(value));
    }
    if (value is List) {
      return value.map(_normalizeValue).toList();
    }
    return value;
  }

  static List<Map<String, dynamic>> _normalizeListForCache(
      List<Map<String, dynamic>> list) {
    return list.map(_normalizeMapForCache).toList();
  }

  static Map<String, dynamic> _normalizeMapForCache(Map<String, dynamic> map) {
    final result = <String, dynamic>{};
    for (final entry in map.entries) {
      result[entry.key] = _normalizeValue(entry.value);
    }
    return result;
  }

  static Future<String?> _readRaw(
      String key, [
        Duration maxAge = const Duration(hours: 2),
      ]) async {
    final prefs = await _instance;
    final ts = prefs.getInt('$key$_prefsTsSuffix');
    if (ts != null) {
      final age = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ts));
      if (age > maxAge) {
        await prefs.remove(key);
        await prefs.remove('$key$_prefsTsSuffix');
        await prefs.remove('$key$_prefsSizeSuffix');
        await prefs.remove('${key}_truncated');
        return null;
      }
    }
    return prefs.getString(key);
  }

  static Future<void> _invalidate(String key) async {
    final prefs = await _instance;
    await prefs.remove(key);
    await prefs.remove('$key$_prefsTsSuffix');
    await prefs.remove('$key$_prefsSizeSuffix');
    await prefs.remove('${key}_truncated');
  }
}
