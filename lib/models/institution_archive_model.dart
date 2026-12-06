import 'package:cloud_firestore/cloud_firestore.dart';

/// تصنيفات أرشيف المدارس والمعاهد الدينية.
enum InstitutionArchiveCategory {
  memorial('memorial', 'صور تذكارية'),
  event('event', 'فاعليات وأنشطة'),
  honors('honors', 'تكريم وتفوق');

  const InstitutionArchiveCategory(this.code, this.labelArabic);
  final String code;
  final String labelArabic;

  static InstitutionArchiveCategory fromCode(String? code) {
    return InstitutionArchiveCategory.values.firstWhere(
      (c) => c.code == code,
      orElse: () => InstitutionArchiveCategory.memorial,
    );
  }
}

/// عنصر أرشيف (صورة تذكارية أو فعالية) تابع لمدرسة أو معهد ديني محدد.
class InstitutionArchiveItem {
  const InstitutionArchiveItem({
    this.id = '',
    required this.institutionId,
    required this.institutionName,
    required this.facilityType,
    required this.title,
    this.description = '',
    this.category = InstitutionArchiveCategory.memorial,
    this.itemType = '',
    this.eventDate = '',
    this.imageUrl = '',
    this.createdAt,
  });

  final String id;
  final String institutionId;
  final String institutionName;
  final String facilityType; // 'schools' or 'azhar'
  final String title;
  final String description;
  final InstitutionArchiveCategory category;
  final String itemType;
  final String eventDate;
  final String imageUrl;
  final DateTime? createdAt;

  factory InstitutionArchiveItem.fromJson(
      Map<String, dynamic> json, String docId) {
    return InstitutionArchiveItem(
      id: docId,
      institutionId: json['institutionId'] as String? ?? '',
      institutionName: json['institutionName'] as String? ?? '',
      facilityType: json['facilityType'] as String? ?? 'schools',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      category:
          InstitutionArchiveCategory.fromCode(json['category'] as String?),
      itemType: json['itemType'] as String? ?? '',
      eventDate: json['eventDate'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
        'institutionId': institutionId,
        'institutionName': institutionName,
        'facilityType': facilityType,
        'title': title,
        'description': description,
        'category': category.code,
        'itemType': itemType,
        'eventDate': eventDate,
        'imageUrl': imageUrl,
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
      };
}
