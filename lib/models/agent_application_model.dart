import 'package:cloud_firestore/cloud_firestore.dart';

/// نوع الوظيفة المطلوبة عند التقدم للعمل في الخدمات السريعة.
enum AgentJobRole {
  driver('driver', 'سائق وصّلني 🚖'),
  courier('courier', 'مندوب توصيل (إشتريلي وإتسوقلي) 🛵'),
  both('both', 'مندوب وسائق معاً 🛵🚖');

  const AgentJobRole(this.code, this.labelArabic);
  final String code;
  final String labelArabic;

  static AgentJobRole fromCode(String? code) {
    return AgentJobRole.values.firstWhere(
      (r) => r.code == code,
      orElse: () => AgentJobRole.driver,
    );
  }
}

/// حالة طلب التقدم للعمل كسائق أو مندوب.
enum AgentApplicationStatus {
  pending('pending', 'قيد المراجعة ⏳'),
  approved('approved', 'تمت الموافقة ✅'),
  rejected('rejected', 'مرفوض ❌');

  const AgentApplicationStatus(this.code, this.labelArabic);
  final String code;
  final String labelArabic;

  static AgentApplicationStatus fromCode(String? code) {
    return AgentApplicationStatus.values.firstWhere(
      (s) => s.code == code,
      orElse: () => AgentApplicationStatus.pending,
    );
  }
}

/// نموذج طلب التقدم للعمل كسائق في «وصّلني» أو مندوب توصيل.
class AgentApplication {
  const AgentApplication({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    this.desiredRole = AgentJobRole.driver,
    this.vehicleType = 'توك توك',
    this.vehicleInfo = '',
    this.notes = '',
    this.status = AgentApplicationStatus.pending,
    this.reviewedBy = '',
    this.rejectionReason = '',
    required this.createdAt,
    this.reviewedAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final AgentJobRole desiredRole;
  final String vehicleType;
  final String vehicleInfo;
  final String notes;
  final AgentApplicationStatus status;
  final String reviewedBy;
  final String rejectionReason;
  final DateTime createdAt;
  final DateTime? reviewedAt;

  factory AgentApplication.fromJson(Map<String, dynamic> json, String docId) {
    return AgentApplication(
      id: docId,
      userId: (json['userId'] as String?) ?? '',
      userName: (json['userName'] as String?) ?? '',
      userPhone: (json['userPhone'] as String?) ?? '',
      desiredRole: AgentJobRole.fromCode(json['desiredRole'] as String?),
      vehicleType: (json['vehicleType'] as String?) ?? 'توك توك',
      vehicleInfo: (json['vehicleInfo'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      status: AgentApplicationStatus.fromCode(json['status'] as String?),
      reviewedBy: (json['reviewedBy'] as String?) ?? '',
      rejectionReason: (json['rejectionReason'] as String?) ?? '',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      reviewedAt: (json['reviewedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'userName': userName,
        'userPhone': userPhone,
        'desiredRole': desiredRole.code,
        'vehicleType': vehicleType,
        'vehicleInfo': vehicleInfo,
        'notes': notes,
        'status': status.code,
        'reviewedBy': reviewedBy,
        'rejectionReason': rejectionReason,
        'createdAt': Timestamp.fromDate(createdAt),
        if (reviewedAt != null) 'reviewedAt': Timestamp.fromDate(reviewedAt!),
      };
}
