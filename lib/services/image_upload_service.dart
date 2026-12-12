import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../core/constants/app_config.dart';

class ImageUploadService {
  /// يرفع صورة إلى Cloudinary ويعيد رابط الصورة الآمن.
  /// أي استجابة بلا رابط تُرمى كخطأ — لا يُقبل رابط فارغ إطلاقًا.
  Future<String> uploadImage(Uint8List bytes) async {
    final cloudName = AppConfig.cloudinaryCloudName.trim();
    final uploadPreset = AppConfig.cloudinaryUploadPreset.trim();

    // Cloudinary (سيرفرات فائقة السرعة مع ضغط تلقائي وتحويل WebP)
    if (cloudName.isNotEmpty && uploadPreset.isNotEmpty) {
      try {
        final uploadUrl =
            'https://api.cloudinary.com/v1_1/$cloudName/image/upload';
        final request = http.MultipartRequest('POST', Uri.parse(uploadUrl));
        request.fields['upload_preset'] = uploadPreset;
        request.files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: 'upload.jpg'),
        );

        final response = await request.send().timeout(
          const Duration(seconds: 40),
          onTimeout: () => throw Exception(
              'انتهت مهلة رفع الصورة — تحقق من الاتصال وأعد المحاولة'),
        );
        final responseBody = await response.stream.bytesToString();
        return parseUploadResponse(response.statusCode, responseBody);
      } catch (cloudinaryErr) {
        rethrow;
      }
    }

    throw Exception(
        'إعدادات رفع الصور غير مضبوطة — يلزم ضبط Cloudinary');
  }

  /// يفكّ استجابة السيرفر (يدعم Cloudinary):
  /// يرد الرابط فقط عند نجاح حقيقي، ويرمي رسالة مفهومة عند الفشل أو غياب الرابط.
  static String parseUploadResponse(int statusCode, String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      decoded = null;
    }

    if (statusCode == 200 && decoded is Map) {
      // استجابة Cloudinary: secure_url أو url
      final secureUrl = decoded['secure_url'] as String?;
      if (secureUrl != null && secureUrl.isNotEmpty) {
        return optimizeUrl(secureUrl);
      }
      final rawUrl = decoded['url'] as String?;
      if (rawUrl != null && rawUrl.isNotEmpty) {
        return optimizeUrl(rawUrl);
      }
    }

    // في حالة الخطأ، استخراج السبب من استجابة السيرفر
    var reason = '';
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['message'] is String) {
        reason = error['message'] as String;
      } else if (error is String) {
        reason = error;
      }
    }

    if (reason.isEmpty) {
      reason =
          statusCode == 200 ? 'لم يرجع الخدمة رابط الصورة' : 'رمز $statusCode';
    }
    throw Exception('تعذّر رفع الصورة ($reason) — أعد المحاولة');
  }

  /// يُحسن روابط Cloudinary تلقائياً عبر إضافة تحويلات السيرفر:
  /// - [width]: أقصى عرض مطلوب للصورة (مثلاً 800px لكروت القوائم).
  /// - `q_auto`: ضغط الجودة التلقائي الذكي بدون فقدان ملحوظ بالعين.
  /// - `f_auto`: تسليم الصورة بصيغة WebP أو AVIF الخفيفة جداً تلقائياً حسب المتصفح/النظام.
  /// في حال كان الرابط قديماً (ImgBB أو غيره)، يُعاد كما هو دون أي تغيير.
  static String optimizeUrl(String url, {int? width}) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return trimmed;

    if (trimmed.contains('res.cloudinary.com') &&
        trimmed.contains('/upload/')) {
      // تجنب تكرار التحويلات إذا كانت موجودة بالفعل
      if (trimmed.contains('/upload/w_') ||
          trimmed.contains('/upload/q_auto,f_auto/')) {
        return trimmed;
      }

      final transform =
          width != null ? 'w_$width,c_limit,q_auto,f_auto' : 'q_auto,f_auto';
      return trimmed.replaceFirst('/upload/', '/upload/$transform/');
    }

    return trimmed;
  }

  /// يحذف صورة من Cloudinary بأمان عبر سيرفر المشروع.
  Future<void> deleteImage(String imageUrl) async {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return;

    // حذف آمن من Cloudinary عبر سيرفر المشروع
    if (trimmed.contains('cloudinary.com')) {
      try {
        final token = await FirebaseAuth.instance.currentUser?.getIdToken();
        if (token != null) {
          final endpoint = AppConfig.pushEndpoint.trim();
          if (endpoint.isNotEmpty) {
            await http
                .post(
                  Uri.parse(endpoint),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $token',
                  },
                  body: jsonEncode({
                    'action': 'delete_image',
                    'url': trimmed,
                  }),
                )
                .timeout(const Duration(seconds: 8));
          }
        }
      } catch (_) {}
      return;
    }
  }
}