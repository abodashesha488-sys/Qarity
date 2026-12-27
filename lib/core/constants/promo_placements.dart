import '../../routes/app_routes.dart';
import '../utils/contact_links.dart';

/// ─── الإعلانات الدعائية المنبثقة ───
/// سجل أماكن العرض المعتمدة: إضافة شاشة جديدة مستقبلًا = سطر واحد هنا،
/// وقائمة الأدمن المنسدلة تُبنى من هذا السجل تلقائيًا.
class PromoPlacement {
  const PromoPlacement(this.key, this.label, this.group);
  final String key;
  final String label;
  final String group;
}

const List<PromoPlacement> kPromoPlacements = [
  PromoPlacement('all_screens', 'كافة الشاشات (عام في كل مكان)', 'شامل'),
  PromoPlacement('home', 'الشاشة الرئيسية', 'عام'),
  PromoPlacement('news', 'أخبار القرية', 'عام'),
  PromoPlacement('market', 'سوق القرية', 'عام'),
  PromoPlacement('forum', 'مندرة القرية', 'عام'),
  PromoPlacement('obituaries', 'سجل العزاء', 'عام'),
  PromoPlacement('occasions', 'المناسبات', 'عام'),
  PromoPlacement('about', 'تعرف على القرية', 'عام'),
  PromoPlacement('village_history', 'تعرف على القرية — التاريخ', 'التراث'),
  PromoPlacement('village_archive', 'تعرف على القرية — الأرشيف', 'التراث'),
  PromoPlacement('village_institutions', 'تعرف على القرية — المنشآت', 'التراث'),
  PromoPlacement('svc_technicians', 'دليل الحرفيين', 'الأقسام الخدمية'),
  PromoPlacement('svc_agricultural', 'خدمات زراعية', 'الأقسام الخدمية'),
  PromoPlacement('svc_educational', 'خدمات تعليمية', 'الأقسام الخدمية'),
  PromoPlacement('phone_directory', 'دليل الهاتف', 'الأقسام الخدمية'),
  PromoPlacement('lost_items', 'المفقودات', 'الأقسام الخدمية'),
  PromoPlacement('village_ads', 'إعلانات القرية', 'الأقسام الخدمية'),
  PromoPlacement('legal', 'مستشار القرية', 'الأقسام الخدمية'),
  PromoPlacement('emergency', 'أرقام الطوارئ', 'الأقسام الخدمية'),
  PromoPlacement('weather', 'حالة الطقس', 'الأقسام الخدمية'),
  PromoPlacement('farmer_services', 'خدمات المزارع — البوابة', 'خدمات المزارع'),
  PromoPlacement('farmer_crops', 'خدمات المزارع — المحاصيل', 'خدمات المزارع'),
  PromoPlacement('farmer_advisor', 'خدمات المزارع — المرشد', 'خدمات المزارع'),
  PromoPlacement(
      'agri_fertilizers', 'خدمات المزارع — الأسمدة', 'خدمات المزارع'),
  PromoPlacement(
      'agri_pesticides', 'خدمات المزارع — المبيدات', 'خدمات المزارع'),
  PromoPlacement(
      'agri_both', 'خدمات المزارع — الأسمدة والمبيدات', 'خدمات المزارع'),
  PromoPlacement('medical', 'المركز الطبي — الصفحة الرئيسية', 'المركز الطبي'),
  PromoPlacement('med_center', 'المركز الطبي — المركز الخيري', 'المركز الطبي'),
  PromoPlacement('med_blood', 'المركز الطبي — بنك الدم', 'المركز الطبي'),
  PromoPlacement('med_clinics', 'المركز الطبي — عيادات القرية', 'المركز الطبي'),
  PromoPlacement('med_pharmacies', 'المركز الطبي — الصيدليات', 'المركز الطبي'),
  PromoPlacement('med_labs', 'المركز الطبي — معامل التحاليل', 'المركز الطبي'),
  PromoPlacement('med_optical', 'المركز الطبي — نظارات طبية', 'المركز الطبي'),
  PromoPlacement(
      'med_supplies', 'المركز الطبي — مستلزمات طبية', 'المركز الطبي'),
  PromoPlacement('profile', 'الملف الشخصي', 'حسابي'),
  PromoPlacement('favorites', 'قائمة المفضلة', 'حسابي'),
  PromoPlacement('notifications', 'صندوق الإشعارات', 'حسابي'),
  PromoPlacement('settings', 'إعدادات التطبيق', 'حسابي'),
  PromoPlacement('children', 'عالم الطفل', 'عام'),
  PromoPlacement('search', 'البحث الشامل', 'عام'),
];

String promoPlacementLabel(String key) => kPromoPlacements
    .firstWhere((p) => p.key == key,
        orElse: () => const PromoPlacement('', 'غير محدد', ''))
    .label;

/// تحويل اسم المسار +وسيطاته إلى مفتاح مكان الإعلان ('' = مكان غير مستهدف).
String promoKeyForRoute(String name, Object? args) {
  switch (name) {
    case AppRoutes.home:
      return 'home';
    case AppRoutes.newsList:
      return 'news';
    case AppRoutes.marketProducts:
    case AppRoutes.marketTabs:
      return 'market';
    case AppRoutes.forumPosts:
      return 'forum';
    case AppRoutes.obituariesList:
      return 'obituaries';
    case AppRoutes.occasionsList:
      return 'occasions';
    case AppRoutes.about:
      return 'about';
    case AppRoutes.villageHistory:
      return 'village_history';
    case AppRoutes.villageArchive:
      return 'village_archive';
    case AppRoutes.villageInstitutions:
    case AppRoutes.villageFacilities:
      return 'village_facilities';
    case AppRoutes.techniciansDirectory:
      return 'svc_technicians';
    case AppRoutes.agriculturalServices:
      return 'svc_agricultural';
    case AppRoutes.educationalServices:
      return 'svc_educational';
    case AppRoutes.lostItems:
      return 'lost_items';
    case AppRoutes.phoneDirectory:
      return 'phone_directory';
    case AppRoutes.villageAds:
      return 'village_ads';
    case AppRoutes.legalAdvisor:
      return 'legal';
    case AppRoutes.emergencyContacts:
      return 'emergency';
    case AppRoutes.weather:
      return 'weather';
    case AppRoutes.farmerServices:
      return 'farmer_services';
    case AppRoutes.farmerCrops:
      return 'farmer_crops';
    case AppRoutes.farmerAdvisor:
      return 'farmer_advisor';
    case AppRoutes.profileMain:
      return 'profile';
    case AppRoutes.favorites:
      return 'favorites';
    case AppRoutes.notificationsInbox:
      return 'notifications';
    case AppRoutes.settingsIndex:
      return 'settings';
    case AppRoutes.children:
      return 'children';
    case AppRoutes.globalSearch:
      return 'search';
    case AppRoutes.medical:
      return 'medical';
    case AppRoutes.medicalSection:
      return switch (args) {
        0 => 'med_center',
        1 => 'med_blood',
        2 => 'med_clinics',
        3 => 'med_pharmacies',
        4 => 'med_labs',
        5 => 'med_optical',
        6 => 'med_supplies',
        _ => 'medical',
      };
    default:
      return '';
  }
}

/// وجهات الروابط الداخلية (داخل التطبيق) — تُعرض بالأسماء في لوحة الأدمن.
class PromoInternalLink {
  const PromoInternalLink(this.label, this.route, [this.arg]);
  final String label;
  final String route;
  final String? arg;

  /// ترميز القيمة المخزّنة في Firestore: `route|arg`
  String get encoded => arg == null ? route : '$route|$arg';

  static (String route, Object? args) decode(String value) {
    final i = value.indexOf('|');
    if (i < 0) return (value, null);
    final route = value.substring(0, i);
    final arg = value.substring(i + 1);
    if (route == AppRoutes.medicalSection) {
      return (route, int.tryParse(arg) ?? 0);
    }
    return (route, arg);
  }
}

const List<PromoInternalLink> kPromoInternalLinks = [
  PromoInternalLink('الشاشة الرئيسية', AppRoutes.home),
  PromoInternalLink('أخبار القرية', AppRoutes.newsList),
  PromoInternalLink('سوق القرية', AppRoutes.marketProducts),
  PromoInternalLink('مندرة القرية', AppRoutes.forumPosts),
  PromoInternalLink('سجل العزاء', AppRoutes.obituariesList),
  PromoInternalLink('المناسبات', AppRoutes.occasionsList),
  PromoInternalLink('تعرف على القرية', AppRoutes.about),
  PromoInternalLink('تاريخ القرية', AppRoutes.villageHistory),
  PromoInternalLink('أرشيف القرية', AppRoutes.villageArchive),
  PromoInternalLink('منشآت القرية', AppRoutes.villageFacilities),
  PromoInternalLink('دليل الحرفيين', AppRoutes.techniciansDirectory),
  PromoInternalLink('خدمات زراعية', AppRoutes.agriculturalServices),
  PromoInternalLink('خدمات تعليمية', AppRoutes.educationalServices),
  PromoInternalLink('دليل الهاتف', AppRoutes.phoneDirectory),
  PromoInternalLink('المفقودات', AppRoutes.lostItems),
  PromoInternalLink('المركز الطبي', AppRoutes.medical),
  PromoInternalLink('إعلانات القرية', AppRoutes.villageAds),
  PromoInternalLink('مستشار القرية', AppRoutes.legalAdvisor),
  PromoInternalLink(
      'المركز الطبي — المركز الخيري', AppRoutes.medicalSection, '0'),
  PromoInternalLink('المركز الطبي — بنك الدم', AppRoutes.medicalSection, '1'),
  PromoInternalLink(
      'المركز الطبي — عيادات القرية', AppRoutes.medicalSection, '2'),
  PromoInternalLink('المركز الطبي — الصيدليات', AppRoutes.medicalSection, '3'),
  PromoInternalLink(
      'المركز الطبي — معامل التحاليل', AppRoutes.medicalSection, '4'),
  PromoInternalLink(
      'المركز الطبي — نظارات طبية', AppRoutes.medicalSection, '5'),
  PromoInternalLink(
      'المركز الطبي — مستلزمات طبية', AppRoutes.medicalSection, '6'),
  PromoInternalLink('حالة الطقس', AppRoutes.weather),
  PromoInternalLink('ملفي الشخصي', AppRoutes.profileMain),
  PromoInternalLink('الإعدادات', AppRoutes.settingsIndex),
];

/// أنواع الروابط الخارجية مع خصائص الربط لكل نوع.
class PromoLinkKind {
  const PromoLinkKind(this.key, this.label, this.hint, this.prefix);
  final String key;
  final String label;

  /// نص إرشادي لحقل القيمة في نموذج الأدمن.
  final String hint;

  /// بادئة تُبنى منها النتيجة إن كتب الأدمن معرّفًا فقط (واتساب/معرفات).
  final String prefix;
}

const List<PromoLinkKind> kPromoExternalKinds = [
  PromoLinkKind('url', 'رابط موقع (URL)', 'https://example.com/page', ''),
  PromoLinkKind('whatsapp', 'واتساب', '01001234567 أو رقم كامل بالتشفيع الدولي',
      'https://wa.me/'),
  PromoLinkKind('facebook', 'فيسبوك', 'اسم الصفحة أو رابط كامل',
      'https://www.facebook.com/'),
  PromoLinkKind('instagram', 'إنستجرام', 'المعرف (username) أو رابط كامل',
      'https://www.instagram.com/'),
  PromoLinkKind('youtube', 'يوتيوب', 'اسم القناة أو رابط كامل',
      'https://www.youtube.com/@'),
  PromoLinkKind('telegram', 'تيليجرام', 'المعرف أو رابط كامل', 'https://t.me/'),
  PromoLinkKind(
      'tiktok', 'تيك توك', 'المعرف أو رابط كامل', 'https://www.tiktok.com/@'),
];

/// تحويل قيمة الرابط المخزّنة إلى URL قابل للتشغيل حسب النوع (خصائص الربط).
String? buildExternalUrl(String? kindKey, String rawValue) {
  final value = rawValue.trim();
  if (value.isEmpty) return null;
  if (value.startsWith('http://') || value.startsWith('https://')) return value;
  final kind = kPromoExternalKinds.firstWhere(
    (k) => k.key == kindKey,
    orElse: () => const PromoLinkKind('url', '', '', ''),
  );
  if (kind.key == 'whatsapp') {
    return egyptianWhatsAppUrl(value);
  }
  if (kind.prefix.isEmpty) return 'https://$value';
  final handle = value.replaceFirst('@', '').replaceAll('/', '');
  return '${kind.prefix}$handle';
}
