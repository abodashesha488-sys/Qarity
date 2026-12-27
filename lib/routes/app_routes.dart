import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_config.dart';
import '../features/admin/admin_dashboard.dart';
import '../features/admin/admin_detail.dart';
import '../features/admin/admin_edit.dart';
import '../features/admin/all_users_directory_screen.dart';
import '../features/admin/group_deals_admin_screen.dart';
import '../features/ads/village_ad_detail_screen.dart';
import '../features/ads/village_ads_screen.dart';
import '../features/auth/complete_profile.dart';
import '../features/auth/login.dart';
import '../features/children/children_screen.dart';
import '../features/emergency/contacts.dart';
import '../features/forum/create_post.dart';
import '../features/forum/post_detail.dart';
import '../features/forum/posts.dart';
import '../features/home/about_app.dart';
import '../features/home/global_search_screen.dart';
import '../features/home/home.dart';
import '../features/home/splash.dart';
import '../features/legal/lawyer_detail_screen.dart';
import '../features/legal/legal_advisor_screen.dart';
import '../features/market/add_product.dart';
import '../features/market/available_group_deals_screen.dart';
import '../features/market/market_tabs_screen.dart';
import '../features/market/product_detail.dart';
import '../features/market/seller_detail.dart';
import '../features/market/seller_gallery.dart';
import '../features/market/seller_profile.dart';
import '../features/market/seller_reviews.dart';
import '../features/market/sellers_list.dart';
import '../features/medical/clinic_detail_screen.dart';
import '../features/medical/medical_home_screen.dart';
import '../features/medical/optical_shop_detail_screen.dart';
import '../features/news/add.dart';
import '../features/news/list.dart';
import '../features/news/view.dart';
import '../features/notifications/notification_open_screen.dart';
import '../features/notifications/notifications_inbox_screen.dart';
import '../features/obituaries/add.dart';
import '../features/obituaries/detail.dart';
import '../features/obituaries/list.dart';
import '../features/occasions/add.dart';
import '../features/occasions/detail.dart';
import '../features/occasions/list.dart';
import '../features/phone/add_directory.dart';
import '../features/phone/directory.dart';
import '../features/profile/favorites_screen.dart';
import '../features/profile/main.dart';
import '../features/services/agricultural_advisor_screen.dart';
import '../features/services/crops_screen.dart';
import '../features/services/farmer_services_screen.dart';
import '../features/services/fertilizers_pesticides_screen.dart';
import '../features/services/lost_items_screen.dart';
import '../features/services/service_directory_screen.dart';
import '../features/services/service_provider_detail_screen.dart';
import '../features/services/weather_advisory_screen.dart';
import '../features/settings/index.dart';
import '../features/settings/notifications.dart';
import '../features/village/about.dart';
import '../features/village/educational_institution_screen.dart';
import '../features/village/village_achievements_screen.dart';
import '../features/village/village_agriculture_history_screen.dart';
import '../features/village/village_archive_list_screen.dart';
import '../features/village/village_archive_screen.dart';
import '../features/village/village_before_after_screen.dart';
import '../features/village/village_contribution_screen.dart';
import '../features/village/village_contributions_review_screen.dart';
import '../features/village/village_development_timeline_screen.dart';
import '../features/village/village_digital_archive_screen.dart';
import '../features/village/village_education_history_screen.dart';
import '../features/village/village_facilities_screen.dart';
import '../features/village/village_family_screen.dart';
import '../features/village/village_heritage_screen.dart';
import '../features/village/village_history_screen.dart';
import '../features/village/village_landmarks_screen.dart';
import '../features/village/village_life_screen.dart';
import '../features/village/village_map_screen.dart';
import '../features/village/village_memorial_screen.dart';
import '../features/village/village_memory_screen.dart';
import '../features/village/village_notable_people_screen.dart';
import '../features/village/village_people_screen.dart';
import '../features/village/village_profile_screen.dart';
import '../features/weather/weather_detail_screen.dart';
import '../models/service_provider_model.dart';
import '../services/admin_service.dart';
import '../widgets/eshterili_order_sheet.dart';
import '../widgets/etsawaqli_market_sheet.dart';
import '../widgets/wassalni_ride_sheet.dart';

/// 🛣️ Qarity App Routes
///
/// Centralized routing with beautiful page transitions.
class AppRoutes {
  AppRoutes._();

  static const String splash = '/splash';
  static const String home = '/';
  static const String login = '/login';
  static const String aboutApp = '/about-app';
  static const String about = '/about';
  static const String villageHistory = '/village/history';
  static const String villageArchive = '/village/archive';
  static const String villageInstitutions = '/village/institutions';
  static const String villageFacilities = '/village/facilities';
  static const String villageProfile = '/village/profile';
  static const String villageMemory = '/village/memory';
  static const String villageMemoryList = '/village/memory/list';
  static const String villagePeople = '/village/people';
  static const String villageFamily = '/village/family';
  static const String villageNotablePeople = '/village/notable-people';
  static const String villageMemorial = '/village/memorial';
  static const String villageHeritage = '/village/heritage';
  static const String villageLife = '/village/life';
  static const String villageLandmarks = '/village/landmarks';
  static const String villageMap = '/village/map';
  static const String villageBeforeAfter = '/village/before-after';
  static const String villageAgricultureHistory =
      '/village/agriculture-history';
  static const String villageEducationHistory = '/village/education-history';
  static const String villageDevelopment = '/village/development';
  static const String villageAchievements = '/village/achievements';
  static const String villageDigitalArchive = '/village/digital-archive';
  static const String villageContribute = '/village/contribute';
  static const String villageContributionsReview =
      '/village/contributions-review';
  static const String obituariesList = '/obituaries';
  static const String obituariesDetail = '/obituaries/detail';
  static const String obituariesAdd = '/obituaries/add';
  static const String occasionsList = '/occasions';
  static const String occasionsDetail = '/occasions/detail';
  static const String occasionsAdd = '/occasions/add';
  static const String newsList = '/news';
  static const String newsView = '/news/view';
  static const String newsAdd = '/news/add';
  static const String admin = '/admin';
  static const String adminEdit = '/admin/edit';
  static const String adminDetail = '/admin/detail';
  static const String adminAllUsers = '/admin/all-users';
  static const String adminGroupDeals = '/admin/group-deals';
  static const String groupDeals = '/group-deals';
  static const String eshterili = '/eshterili';
  static const String etsawaqli = '/etsawaqli';
  static const String wassalni = '/wassalni';
  static const String marketProducts = '/market';
  static const String marketAdd = '/market/add';
  static const String marketProductDetail = '/market/product';
  static const String marketSellerDetail = '/market/seller';
  static const String marketSellerProfile = '/market/seller/profile';
  static const String marketSellers = '/market/sellers';
  static const String marketSellerGallery = '/market/seller/gallery';
  static const String marketSellerReviews = '/market/seller/reviews';
  static const String marketTabs = '/market/tabs';
  static const String forumPosts = '/forum';
  static const String forumCreatePost = '/forum/create';
  static const String forumPostDetail = '/forum/detail';
  static const String emergencyContacts = '/emergency';
  static const String phoneDirectory = '/phone-directory';
  static const String educationalBranch = '/educational-branch';
  static const String phoneDirectoryAdd = '/phone-directory-add';
  static const String profileMain = '/profile';
  static const String favorites = '/profile/favorites';
  static const String completeProfile = '/complete-profile';
  static const String settingsIndex = '/settings';
  static const String notificationsSettings = '/settings/notifications';

  /// صفحات مستقلة — كل فئة خدمة لها مسارها الخاص بلا وسائط (مثل بقية صفحات
  /// الشاشة الرئيسية)، فبوّابة «دليل الخدمات» الجامعة أُلغيت.
  static const String techniciansDirectory = '/services/technicians';
  static const String agriculturalServices = '/services/agricultural';
  static const String educationalServices = '/services/educational';
  static const String farmerServices = '/services/farmer';
  static const String farmerAdvisor = '/services/farmer/advisor';
  static const String farmerCrops = '/services/farmer/crops';
  static const String farmerFertilizersPesticides =
      '/services/farmer/fertilizers-pesticides';
  static const String farmerWeather = '/services/farmer/weather';
  static const String serviceProviderDetail = '/services/detail';
  static const String lostItems = '/services/lost-items';
  static const String lostItemDetail = '/services/lost-item-detail';

  /// إعلانات القرية (تجارية/خدمية/إنشائية) — صفحة مستقلة بمسار ثابت.
  static const String villageAds = '/ads';
  static const String villageAdDetail = '/ads/detail';

  /// مستشار القرية: سجل المحامين + الاستشارات القانونية + المعلومات القانونية.
  static const String legalAdvisor = '/legal';
  static const String lawyerDetail = '/legal/lawyer';
  static const String medicalClinicDetail = '/medical/clinic-detail';
  static const String medicalPharmacyDetail = '/medical/pharmacy-detail';
  static const String medicalLabDetail = '/medical/lab-detail';
  static const String medicalOpticalDetail = '/medical/optical-detail';
  static const String medical = '/medical';
  static const String medicalSection = '/medical/section';
  static const String notificationsInbox = '/notifications';
  static const String notificationOpen = '/open';
  static const String weather = '/weather';
  static const String children = '/children';
  static const String globalSearch = '/search';

  /// مسار صفحة الخدمة المستقلة حسب فئة السجل — تُستعمل في إشعارات لوحة
  /// التحكم حتى يفتح النقر الصفحة الصحيحة بدل بوّابة ملغاة.
  static String routeForProviderCategory(Object? category) =>
      switch ('${category ?? ''}') {
        ServiceCategory.agricultural => agriculturalServices,
        ServiceCategory.educational => educationalServices,
        _ => techniciansDirectory,
      };

  static final routes = <String, Widget Function(BuildContext)>{
    splash: (_) => const SplashScreen(),
    home: (_) => const HomeScreen(),
    login: (_) => const LoginScreen(),
    aboutApp: (_) => const AboutScreen(),
    about: (_) => const VillageScreen(),
    villageHistory: (_) => const VillageHistoryScreen(),
    villageArchive: (_) => const VillageArchiveScreen(),
    // Keep the legacy route as an alias so every entry point opens the same
    // maintained facilities experience.
    villageInstitutions: (_) => const VillageFacilitiesScreen(),
    villageFacilities: (_) => const VillageFacilitiesScreen(),
    villageProfile: (_) => const VillageProfileScreen(),
    villageMemory: (_) => const VillageMemoryScreen(),
    villagePeople: (_) => const VillagePeopleScreen(),
    villageFamily: (_) => const VillageFamilyScreen(),
    villageNotablePeople: (_) => const VillageNotablePeopleScreen(),
    villageMemorial: (_) => const VillageMemorialScreen(),
    villageHeritage: (_) => const VillageHeritageScreen(),
    villageLife: (_) => const VillageLifeScreen(),
    villageLandmarks: (_) => const VillageLandmarksScreen(),
    villageMap: (_) => const VillageMapScreen(),
    villageBeforeAfter: (_) => const VillageBeforeAfterScreen(),
    villageAgricultureHistory: (_) => const VillageAgricultureHistoryScreen(),
    villageEducationHistory: (_) => const VillageEducationHistoryScreen(),
    villageDevelopment: (_) => const VillageDevelopmentTimelineScreen(),
    villageAchievements: (_) => const VillageAchievementsScreen(),
    villageDigitalArchive: (_) => const VillageDigitalArchiveScreen(),
    villageContribute: (_) => const VillageContributionScreen(),
    villageContributionsReview: (_) => const VillageContributionsReviewScreen(),
    obituariesList: (_) => const ObituariesListScreen(),
    obituariesDetail: (_) => const ObituaryDetailScreen(),
    obituariesAdd: (_) => const AddObituaryScreen(),
    occasionsList: (_) => const OccasionsListScreen(),
    occasionsDetail: (_) => const OccasionDetailScreen(),
    occasionsAdd: (_) => const AddOccasionScreen(),
    newsList: (_) => const NewsScreen(),
    newsView: (_) => const NewsViewScreen(),
    newsAdd: (_) => const AddNewsScreen(),
    marketProducts: (_) => const MarketTabsScreen(),
    marketAdd: (_) => const AddMarketProductScreen(),
    marketProductDetail: (_) => const ProductDetailScreen(),
    marketSellerDetail: (_) => const SellerDetailScreen(),
    marketSellerProfile: (_) => const SellerProfileScreen(sellerId: ''),
    marketSellers: (_) => const MarketSellersScreen(),
    marketSellerGallery: (_) => const SellerGalleryScreen(),
    marketSellerReviews: (_) => const SellerReviewsScreen(),
    marketTabs: (_) => const MarketTabsScreen(),
    forumPosts: (_) => const ForumPostsScreen(),
    forumCreatePost: (_) => const CreatePostScreen(),
    forumPostDetail: (_) => const ForumPostDetailScreen(),
    emergencyContacts: (_) => const EmergencyContactsScreen(),
    phoneDirectory: (_) => const PhoneDirectoryScreen(),
    phoneDirectoryAdd: (_) => const AddPhoneDirectoryScreen(),
    profileMain: (_) => const ProfileScreen(),
    favorites: (_) => const FavoritesScreen(),
    settingsIndex: (_) => const SettingsScreen(),
    notificationsSettings: (_) => const NotificationsSettingsScreen(),
    serviceProviderDetail: (_) => const ServiceProviderDetailScreen(),
    techniciansDirectory: (_) =>
        const ProviderCategoryScreen(category: ServiceCategory.technicians),
    agriculturalServices: (_) =>
        const ProviderCategoryScreen(category: ServiceCategory.agricultural),
    educationalServices: (_) =>
        const ProviderCategoryScreen(category: ServiceCategory.educational),
    lostItems: (_) => const LostItemsScreen(),
    lostItemDetail: (_) => const LostItemDetailScreen(),
    villageAds: (_) => const VillageAdsScreen(),
    villageAdDetail: (_) => const VillageAdDetailScreen(),
    legalAdvisor: (_) => const LegalAdvisorScreen(),
    lawyerDetail: (_) => const LawyerDetailScreen(),
    farmerServices: (_) => const FarmerServicesScreen(),
    farmerAdvisor: (_) => const AgriculturalAdvisorScreen(),
    farmerCrops: (_) => const CropsScreen(),
    farmerFertilizersPesticides: (_) => const FertilizersPesticidesScreen(),
    farmerWeather: (_) => const WeatherAdvisoryScreen(),
    medicalClinicDetail: (_) => const VillageClinicDetailScreen(),
    medicalPharmacyDetail: (_) => const PharmacyDetailScreen(),
    medicalLabDetail: (_) => const MedicalLabDetailScreen(),
    medicalOpticalDetail: (_) => const OpticalShopDetailScreen(),
    medical: (_) => const MedicalHomeScreen(),
    notificationsInbox: (_) => const NotificationsInboxScreen(),
    notificationOpen: (_) => const NotificationOpenScreen(),
    weather: (_) => const WeatherDetailScreen(),
    children: (_) => const ChildrenScreen(),
    globalSearch: (_) => const GlobalSearchScreen(),
    groupDeals: (_) => const AvailableGroupDealsScreen(),
    eshterili: (_) => const Scaffold(
          body: SafeArea(child: EshteriliOrderSheet()),
        ),
    etsawaqli: (_) => const Scaffold(
          body: SafeArea(child: EtsawaqliMarketSheet()),
        ),
    wassalni: (_) => const Scaffold(
          body: SafeArea(child: WassalniRideSheet()),
        ),
  };

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    if (settings.name == admin) {
      return _buildFadeRoute(
        (_) => const AdminScreenWrapper(),
        settings,
      );
    }
    if (settings.name == adminEdit) {
      final args = settings.arguments as Map<String, dynamic>? ?? {};
      final collection = args['collection'] as String? ?? '';
      final docId = args['docId'] as String? ?? '';
      final item = args['item'] as Map<String, dynamic>? ?? <String, dynamic>{};
      return _buildSlideRoute(
        (_) => AdminGuard(
          child:
              AdminEditScreen(collection: collection, docId: docId, item: item),
        ),
        settings,
      );
    }
    if (settings.name == adminAllUsers) {
      return _buildSlideRoute(
        (_) => const AdminGuard(
          child: AllUsersDirectoryScreen(),
        ),
        settings,
      );
    }
    if (settings.name == adminGroupDeals) {
      return _buildSlideRoute(
        (_) => const AdminGuard(
          child: GroupDealsAdminScreen(),
        ),
        settings,
      );
    }
    if (settings.name == groupDeals) {
      final args = settings.arguments as Map<String, dynamic>? ?? {};
      final initialDealId = args['initialDealId'] as String?;
      return _buildSlideRoute(
        (_) => AvailableGroupDealsScreen(initialHighlightDealId: initialDealId),
        settings,
      );
    }
    if (settings.name == eshterili) {
      return _buildSlideRoute(
        (_) => const Scaffold(
          body: SafeArea(child: EshteriliOrderSheet()),
        ),
        settings,
      );
    }
    if (settings.name == etsawaqli) {
      return _buildSlideRoute(
        (_) => const Scaffold(
          body: SafeArea(child: EtsawaqliMarketSheet()),
        ),
        settings,
      );
    }
    if (settings.name == wassalni) {
      return _buildSlideRoute(
        (_) => const Scaffold(
          body: SafeArea(child: WassalniRideSheet()),
        ),
        settings,
      );
    }
    if (settings.name == adminDetail) {
      final args = settings.arguments as Map<String, dynamic>? ?? {};
      final collection = args['collection'] as String? ?? '';
      final docId = args['docId'] as String? ?? '';
      final item = args['item'] as Map<String, dynamic>? ?? <String, dynamic>{};
      return _buildSlideRoute(
        (_) => AdminGuard(
          child: AdminDetailScreen(
              collection: collection, docId: docId, item: item),
        ),
        settings,
      );
    }
    if (settings.name == completeProfile) {
      final userId = settings.arguments as String? ?? '';
      return _buildSlideRoute(
        (_) => CompleteProfileScreen(userId: userId),
        settings,
      );
    }
    if (settings.name == marketSellerProfile) {
      final sellerId = settings.arguments as String? ?? '';
      return _buildSlideRoute(
        (_) => SellerProfileScreen(sellerId: sellerId),
        settings,
      );
    }
    if (settings.name == marketProducts || settings.name == marketTabs) {
      final args = settings.arguments as Map<String, dynamic>? ?? {};
      final raw = args['tab'];
      final tab = raw is int ? raw : int.tryParse('$raw') ?? 0;
      return _buildSlideRoute(
        (_) => MarketTabsScreen(initialIndex: tab >= 0 && tab <= 3 ? tab : 0),
        settings,
      );
    }
    if (settings.name == medicalSection) {
      final index = settings.arguments is int ? settings.arguments as int : 0;
      return _buildSlideRoute(
        (_) => MedicalSectionScreen(index: index),
        settings,
      );
    }
    if (settings.name == villageMemoryList) {
      final category = settings.arguments as String? ?? 'photos';
      return _buildSlideRoute(
        (_) => VillageArchiveListScreen(category: category),
        settings,
      );
    }
    if (settings.name == farmerServices) {
      return _buildSlideRoute(
        (_) => const FarmerServicesScreen(),
        settings,
      );
    }
    if (settings.name == farmerAdvisor) {
      return _buildSlideRoute(
        (_) => const AgriculturalAdvisorScreen(),
        settings,
      );
    }
    if (settings.name == farmerCrops) {
      return _buildSlideRoute(
        (_) => const CropsScreen(),
        settings,
      );
    }
    if (settings.name == farmerFertilizersPesticides) {
      return _buildSlideRoute(
        (_) => const FertilizersPesticidesScreen(),
        settings,
      );
    }
    if (settings.name == farmerWeather) {
      return _buildSlideRoute(
        (_) => const WeatherAdvisoryScreen(),
        settings,
      );
    }
    if (settings.name == villageFacilities) {
      return _buildSlideRoute(
        (_) => const VillageFacilitiesScreen(),
        settings,
      );
    }
    if (settings.name != null &&
        (settings.name == educationalBranch ||
            settings.name!.startsWith('$educationalBranch?'))) {
      final uri = Uri.tryParse(settings.name!);
      final args = settings.arguments is Map<String, dynamic>
          ? settings.arguments as Map<String, dynamic>
          : const <String, dynamic>{};
      final branchId =
          uri?.queryParameters['id'] ?? (args['id'] as String? ?? '');
      final facilityType = uri?.queryParameters['type'] ??
          (args['type'] as String? ?? 'schools');
      return _buildSlideRoute(
        (_) => EducationalBranchDeepLinkScreen(
          branchId: branchId,
          facilityType: facilityType,
        ),
        settings,
      );
    }
    final builder = routes[settings.name];
    if (builder != null) {
      return _buildSlideRoute(builder, settings);
    }
    return _buildSlideRoute((_) => const HomeScreen(), settings);
  }

  static PageRouteBuilder<dynamic> _buildSlideRoute(
    Widget Function(BuildContext) builder,
    RouteSettings settings,
  ) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeInOutCubic;
        final tween = Tween(begin: begin, end: end).chain(
          CurveTween(curve: curve),
        );
        return SlideTransition(
          position: animation.drive(tween),
          child: FadeTransition(
            opacity: animation,
            child: child,
          ),
        );
      },
    );
  }

  static PageRouteBuilder<dynamic> _buildFadeRoute(
    Widget Function(BuildContext) builder,
    RouteSettings settings,
  ) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }
}

/// 🔐 بوابة صلاحية موحّدة لكل مسارات الإدارة.
///
/// تتحقق من تسجيل الدخول ثم من دور المستخدم (المدير العام عبر Firestore، أو
/// بريد المالك الاختياري عبر dart-define). تُغلّف أي شاشة إدارية حتى لا يصل
/// إليها مستخدم عادي بإدراج المسار مباشرةً — القواعد في Firestore هي خط
/// الدفاع الأخير، لكن لا داعي لعرض واجهات الإدارة وأزرارها لغير المخوّلين.
class AdminGuard extends StatelessWidget {
  const AdminGuard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final adminService = AdminService();

    return StreamBuilder<firebase_auth.User?>(
      stream: adminService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) return const LoginScreen();

        return FutureBuilder<bool>(
          future: adminService.isAdminUser(user.uid),
          builder: (context, adminSnapshot) {
            if (adminSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            // بريد المالك للاختصار عبر dart-define (اختياري). بدون ضبطه،
            // الوصول للأدمن يتطلب users/{uid}.role == 'admin' في Firestore.
            final bootstrapEmail =
                AppConfig.bootstrapAdminEmail.trim().toLowerCase();
            final isAdminByEmail = bootstrapEmail.isNotEmpty &&
                user.email != null &&
                user.email!.toLowerCase().trim() == bootstrapEmail;

            final isAdmin = isAdminByEmail || adminSnapshot.data == true;

            if (!isAdmin) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) {
                  Navigator.of(context).pushReplacementNamed(AppRoutes.home);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      // الأحمر الهادئ الموثّق للحالات الفاشلة بدل `Colors.red`
                      // الساطع، وحبر الشريط مثبّت بياضًا لأن الأرضية لون ثابت في
                      // السمتين بينما حبره الافتراضي في الداكن داكن.
                      content: Text('غير مصرح لك بالوصول إلى لوحة الإدارة',
                          style: TextStyle(color: Colors.white)),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              });
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            return child;
          },
        );
      },
    );
  }
}

/// 🔐 Admin Authentication Wrapper
///
/// Protects admin routes with authentication and role verification.
class AdminScreenWrapper extends StatelessWidget {
  const AdminScreenWrapper({super.key});

  @override
  Widget build(BuildContext context) =>
      const AdminGuard(child: AdminDashboardScreen());
}
