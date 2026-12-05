import 'package:cloud_firestore/cloud_firestore.dart';

/// تصنيفات أرشيف مركز الشباب.
enum YouthCenterArchiveCategory {
  championship('championship', 'بطولات'),
  achievement('achievement', 'إنجازات'),
  event('event', 'فعاليات'),
  memorial('memorial', 'صور تذكارية');

  const YouthCenterArchiveCategory(this.code, this.labelArabic);
  final String code;
  final String labelArabic;

  static YouthCenterArchiveCategory fromCode(String? code) {
    return YouthCenterArchiveCategory.values.firstWhere(
      (c) => c.code == code,
      orElse: () => YouthCenterArchiveCategory.championship,
    );
  }
}

/// عنصر أرشيف مركز الشباب (بطولة / إنجاز / فعالية / صورة تذكارية).
class YouthCenterArchiveItem {
  const YouthCenterArchiveItem({
    this.id = '',
    required this.title,
    this.description = '',
    this.imageUrl = '',
    this.category = YouthCenterArchiveCategory.championship,
    this.eventDate = '',
    this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final YouthCenterArchiveCategory category;
  final String eventDate;
  final DateTime? createdAt;

  factory YouthCenterArchiveItem.fromJson(
      Map<String, dynamic> json, String id) {
    return YouthCenterArchiveItem(
      id: id,
      title: (json['title'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      imageUrl: (json['imageUrl'] as String? ?? '').trim(),
      category:
          YouthCenterArchiveCategory.fromCode(json['category'] as String?),
      eventDate: (json['eventDate'] as String? ?? '').trim(),
      createdAt: (json['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'imageUrl': imageUrl,
        'category': category.code,
        'eventDate': eventDate,
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
      };
}

/// رسالة / شكوى / مقترح موجه لمجلس إدارة مركز الشباب.
class YouthCenterInquiryItem {
  const YouthCenterInquiryItem({
    this.id = '',
    required this.userId,
    required this.userName,
    this.userPhone = '',
    this.inquiryType = 'استفسار',
    required this.message,
    this.reply = '',
    this.repliedBy = '',
    this.status = 'pending',
    this.createdAt,
    this.repliedAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final String inquiryType;
  final String message;
  final String reply;
  final String repliedBy;
  final String status;
  final DateTime? createdAt;
  final DateTime? repliedAt;

  bool get isReplied => status == 'replied' && reply.trim().isNotEmpty;

  factory YouthCenterInquiryItem.fromJson(
      Map<String, dynamic> json, String id) {
    return YouthCenterInquiryItem(
      id: id,
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      userPhone: json['userPhone'] as String? ?? '',
      inquiryType: json['inquiryType'] as String? ?? 'استفسار',
      message: json['message'] as String? ?? '',
      reply: json['reply'] as String? ?? '',
      repliedBy: json['repliedBy'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate(),
      repliedAt: (json['repliedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'userName': userName,
        'userPhone': userPhone,
        'inquiryType': inquiryType,
        'message': message,
        'reply': reply,
        'repliedBy': repliedBy,
        'status': status,
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
        if (repliedAt != null) 'repliedAt': Timestamp.fromDate(repliedAt!),
      };
}
