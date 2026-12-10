import 'package:flutter/material.dart';

import 'app_image_cache.dart';

/// تنسيق موحّد لنص التعليقات والمراجعات والتعازي في كل التطبيق.
///
/// كان كل موضع يمرّر `bodySmall`/`bodyMedium` من الثيم، وكلاهما يُحسب ~14 بكسل
/// بوزن w300/w400 هنا، فبدت التعليقات صغيرة وباهتة وبأحجام مختلفة بين الشاشات.
class CommentStyle {
  CommentStyle._();

  static const TextStyle _body = TextStyle(
    fontSize: 15.5,
    height: 1.6,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle _author = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w800,
  );

  /// الحبر يُقرأ من الثيم لا من ثابت: في الفاتح هو `textPrimary` نفسه وفي
  /// الداكن حبر فاتح، وإلا بقي النص الأسود غير مقروء على البطاقات الداكنة.
  static TextStyle body(BuildContext context) =>
      _body.copyWith(color: Theme.of(context).colorScheme.onSurface);

  static TextStyle author(BuildContext context) =>
      _author.copyWith(color: Theme.of(context).colorScheme.primary);

  static const double avatarRadius = 20;

  static const Color facebookBlue = Color(0xFF1877F2);

  /// خلفية فقاعة التعليق الواضحة على طريقة فيسبوك في الفاتح والداكن.
  static Color bubbleColor(BuildContext context, {bool isReply = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return isReply ? const Color(0xFF2F3031) : const Color(0xFF3A3B3C);
    }
    return isReply ? const Color(0xFFEBEEF3) : const Color(0xFFE4E6EB);
  }

  /// إطار خفيف يميّز فقاعة التعليق عن خلفية الصفحة بوضوح.
  static Color bubbleBorderColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF4E4F50) : const Color(0xFFD0D5DD);
  }

  /// لون خط الربط للردود المتفرعة على طريقة فيسبوك.
  static Color threadLineColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF4E4F50) : const Color(0xFFCED0D4);
  }

  /// صورة الكاتب من ملفه وقت العرض؛ لا صورة ⇒ null فترسم الواجهة حرف الاسم
  /// أو أيقونة الشخص (بلا محاولة تحميل رابط فارغ).
  static ImageProvider? photoProvider(String? url) {
    final trimmed = (url ?? '').trim();
    if (trimmed.isEmpty) return null;
    try {
      return AppImageCache.provider(trimmed);
    } catch (_) {
      return null;
    }
  }
}
