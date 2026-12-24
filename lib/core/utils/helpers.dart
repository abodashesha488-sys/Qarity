import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import 'navigator_key.dart';

class AppHelpers {
  AppHelpers._();

  /// أرضية شريط الإشعارات هنا ألوان ثابتة داكنة في السمتين (`primary` و
  /// `success` و`error` والرمادي المحايد)، بينما حبر الشريط الافتراضي يُقرأ من
  /// `onInverseSurface` وهو في الوضع الداكن حبرٌ داكن ⇒ يُثبَّت البياض وإلا صار
  /// النص شبه أسودَ على أرضيته. في الفاتح البياض هو الحبر نفسه عمليًا.
  static const TextStyle _snackInk =
      TextStyle(color: Colors.white, fontWeight: FontWeight.w600);

  /// إشعار عائم صادق — يُستخدم عند نجاح/فشل أي عملية في أي شاشة.
  static void showToast(String message, {bool isError = false}) {
    final ctx = navigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text(message, style: _snackInk),
          backgroundColor: isError ? AppColors.error : const Color(0xFF323232),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  /// شريط إشعارات في سياق محدد مع لون حسب النوع.
  static void showSnackBar(BuildContext context, String message,
      {bool isError = false, bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: _snackInk),
        backgroundColor: isError ? AppColors.error : isSuccess ? AppColors.success : AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  /// إشعار نجاح صادق.
  static void showSuccess(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: _snackInk),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  /// إشعار خطأ صادق مع النص الحرفي من الاستثناء.
  static void showError(BuildContext context, Object error,
      {String? fallbackMessage}) {
    final message = fallbackMessage ??
        (error is Exception ? error.toString() : 'حدث خطأ غير متوقع.');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: _snackInk),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  /// إشعار تحذير صادق.
  static void showWarning(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: _snackInk),
        backgroundColor: AppColors.warning,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  /// إظهار نتيجة عملية غير متزامنة الصادقة — ينادي [onSuccess] عند النجاح،
  /// أو [showError] عند الفشل مع النص الصادق.
  static Future<void> handleAsyncResult<T>({
    required BuildContext context,
    required Future<T> Function() action,
    required String successMessage,
    String? errorFallback,
    VoidCallback? onSuccess,
  }) async {
    final ctx = context;
    try {
      await action();
      // ignore: use_build_context_synchronously
      showSuccess(ctx, successMessage);
      onSuccess?.call();
    } catch (e) {
      // ignore: use_build_context_synchronously
      showError(ctx, e, fallbackMessage: errorFallback);
    }
  }

  static void hapticLight() => HapticFeedback.lightImpact();
  static void hapticMedium() => HapticFeedback.mediumImpact();

  static String formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  static String formatRelativeDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.isNegative || diff.inSeconds < 60) return 'الآن';
    if (diff.inMinutes == 1) return 'منذ دقيقة';
    if (diff.inMinutes == 2) return 'منذ دقيقتين';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours == 1) return 'منذ ساعة';
    if (diff.inHours == 2) return 'منذ ساعتين';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays == 1) return 'أمس';
    if (diff.inDays == 2) return 'منذ يومين';
    if (diff.inDays < 7) return 'منذ ${diff.inDays} أيام';
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  static Color colorFromString(String text) {
    int hash = 0;
    for (int i = 0; i < text.length; i++) {
      hash = text.codeUnitAt(i) + ((hash << 5) - hash);
    }
    final hue = (hash.abs() % 360).toDouble();
    return HSLColor.fromAHSL(1.0, hue, 0.6, 0.45).toColor();
  }

  static Color darken(Color color, [double amount = 0.1]) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0)).toColor();
  }
}

extension BuildContextExtension on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
  Size get screenSize => MediaQuery.sizeOf(this);
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}