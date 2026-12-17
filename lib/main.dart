import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb, PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import './firebase_options.dart';
import 'core/constants/app_config.dart';
import 'core/network/connectivity_manager.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/navigator_key.dart';
import 'routes/app_routes.dart';
import 'services/notification_service.dart';
import 'services/promo_service.dart';
import 'services/theme_service.dart';
import 'widgets/connectivity_overlay.dart';
import 'widgets/global_nav_shell.dart';
import 'widgets/promo_host.dart';

/// whether Firebase initialized successfully at startup
bool _firebaseReady = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // معالجة مركزية لكافة الأخطاء والاستثناءات غير المتوقعة لتفادي الانهيار المفاجئ
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('[Qarity Error] Flutter: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[Qarity Error] Platform: $error\n$stack');
    return true;
  };

  _firebaseReady = false;
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
    // تفعيل التخزين المحلي الدائم: قراءة/كتابة بدون إنترنت + مزامنة تلقائية عند العودة.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    _firebaseReady = true;
  } catch (e) {
    debugPrint('[Qarity Error] Firebase initialization failed: $e');
    _firebaseReady = false;
  }

  // استهلاك نتيجة OAuth القادمة عبر إعادة التوجيه (وضع PWA المثبت على iOS)
  // مرة واحدة عند الإقلاع — المدخل الوحيد لـ getRedirectResult في التطبيق.
  // لا يعطّل الإقلاع: مهلة قصيرة ثم تجاهل، وصليان العلم يمنع أي حلقة توجيه.
  if (kIsWeb) {
    try {
      await firebase_auth.FirebaseAuth.instance
          .getRedirectResult()
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('getRedirectResult skipped: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AppConfig.googleRedirectFlagKey);
    } catch (_) {}
  }

  // تحميل السمة فقط ضروري قبل runApp (سريع ومحلي).
  await ThemeService().loadTheme();

  // بقية التهيئة في الخلفية حتى يفتح التطبيق فوراً دون انتظار الشبكة.
  unawaited(_backgroundInit());

  runApp(const QarityApp());
}

Future<void> _backgroundInit() async {
  try {
    await NotificationService.initialize();
  } catch (e) {
    debugPrint('Notification init failed: $e');
  }
  try {
    await ConnectivityManager.instance.init();
  } catch (e) {
    debugPrint('Connectivity init failed: $e');
  }
}

class QarityApp extends StatelessWidget {
  const QarityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ThemeService(),
      builder: (context, child) {
        return MaterialApp(
          title: 'قرية أبوديشيشة',
          debugShowCheckedModeBanner: false,
          // يُوصل الـNavigator للرسائل العامة وتنقّل ضغط الإشعارات.
          navigatorKey: navigatorKey,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeService().themeMode,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ar', 'EG')],
          locale: const Locale('ar', 'EG'),
          // الخلفية الموحّدة للتطبيق + الأساس الموحد للنصوص (Tajawal).
          // تُقرأ من الثيم نفسه فلا تنقلب إلى البيج عند الوضع الداكن
          // (السياق هنا أسفل `Theme` الذي يبنيه MaterialApp مباشرة).
          builder: (context, child) => ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: DefaultTextStyle(
              style: GoogleFonts.tajawal(),
              child: PromoHost(
                child: ConnectivityOverlay(
                  child: GlobalNavShell(
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
          navigatorObservers: [promoRouteObserver, appRouteTracker],
          initialRoute: _firebaseReady ? AppRoutes.splash : null,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: _firebaseReady ? null : const _FirebaseUnavailableScreen(),
        );
      },
    );
  }
}

/// شاشة تُعرض عند فشل تهيئة Firebase — تُحذّر المستخدم بوضوح
/// بدلاً من الاستمرار صامتاً والتسبب بأخطاء مربكة لاحقاً.
class _FirebaseUnavailableScreen extends StatelessWidget {
  const _FirebaseUnavailableScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, size: 64, color: Colors.redAccent),
            const SizedBox(height: 16),
            const Text(
              'تعذر تهيئة خدمات Firebase',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'يرجى التحقق من الاتصال بالإنترنت وإعادة فتح التطبيق.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                try {
                  SystemChannels.platform.invokeMethod('SystemNavigator.pop');
                } catch (_) {}
              },
              child: const Text('إنهاء التطبيق'),
            ),
          ],
        ),
      ),
    );
  }
}
