import 'package:cloud_firestore/cloud_firestore.dart';

/// سجل طالب متفوق في لوحة المتفوقين الدائمة للمدرسة أو المعهد الديني.
class InstitutionHonorItem {
  const InstitutionHonorItem({
    this.id = '',
    required this.institutionId,
    required this.institutionName,
    required this.facilityType,
    required this.studentName,
    required this.gradeLevel,
    required this.academicYear,
    this.monthOrTerm = '',
    this.score = '',
    this.percentage = '',
    this.rank = '',
    this.photoUrl = '',
    this.notes = '',
    this.createdAt,
  });

  final String id;
  final String institutionId;
  final String institutionName;
  final String facilityType; // 'schools' or 'azhar'
  final String studentName;
  final String gradeLevel;
  final String academicYear;
  final String monthOrTerm;
  final String score;
  final String percentage;
  final String rank;
  final String photoUrl;
  final String notes;
  final DateTime? createdAt;

  factory InstitutionHonorItem.fromJson(
      Map<String, dynamic> json, String docId) {
    return InstitutionHonorItem(
      id: docId,
      institutionId: (json['institutionId'] as String? ?? '').trim(),
      institutionName: (json['institutionName'] as String? ?? '').trim(),
      facilityType: (json['facilityType'] as String? ?? 'schools').trim(),
      studentName: (json['studentName'] as String? ?? '').trim(),
      gradeLevel: (json['gradeLevel'] as String? ?? '').trim(),
      academicYear: (json['academicYear'] as String? ?? '').trim(),
      monthOrTerm: (json['monthOrTerm'] as String? ?? '').trim(),
      score: (json['score'] as String? ?? '').trim(),
      percentage: (json['percentage'] as String? ?? '').trim(),
      rank: (json['rank'] as String? ?? '').trim(),
      photoUrl: (json['photoUrl'] as String? ?? '').trim(),
      notes: (json['notes'] as String? ?? '').trim(),
      createdAt: (json['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
        'institutionId': institutionId,
        'institutionName': institutionName,
        'facilityType': facilityType,
        'studentName': studentName,
        'gradeLevel': gradeLevel,
        'academicYear': academicYear,
        'monthOrTerm': monthOrTerm,
        'score': score,
        'percentage': percentage,
        'rank': rank,
        'photoUrl': photoUrl,
        'notes': notes,
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
      };
}

/// استفسار أو شكوى أو طلب موجه لإدارة المدرسة أو المعهد الديني داخل التطبيق.
class InstitutionInquiryItem {
  const InstitutionInquiryItem({
    this.id = '',
    required this.institutionId,
    required this.institutionName,
    required this.facilityType,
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
  final String institutionId;
  final String institutionName;
  final String facilityType;
  final String userId;
  final String userName;
  final String userPhone;
  final String inquiryType; // 'استفسار' | 'شكوى' | 'طلب'
  final String message;
  final String reply;
  final String repliedBy;
  final String status; // 'pending' | 'replied'
  final DateTime? createdAt;
  final DateTime? repliedAt;

  bool get isReplied => status == 'replied' && reply.isNotEmpty;

  factory InstitutionInquiryItem.fromJson(
      Map<String, dynamic> json, String docId) {
    return InstitutionInquiryItem(
      id: docId,
      institutionId: (json['institutionId'] as String? ?? '').trim(),
      institutionName: (json['institutionName'] as String? ?? '').trim(),
      facilityType: (json['facilityType'] as String? ?? 'schools').trim(),
      userId: (json['userId'] as String? ?? '').trim(),
      userName: (json['userName'] as String? ?? '').trim(),
      userPhone: (json['userPhone'] as String? ?? '').trim(),
      inquiryType: (json['inquiryType'] as String? ?? 'استفسار').trim(),
      message: (json['message'] as String? ?? '').trim(),
      reply: (json['reply'] as String? ?? '').trim(),
      repliedBy: (json['repliedBy'] as String? ?? '').trim(),
      status: (json['status'] as String? ?? 'pending').trim(),
      createdAt: (json['createdAt'] as Timestamp?)?.toDate(),
      repliedAt: (json['repliedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
        'institutionId': institutionId,
        'institutionName': institutionName,
        'facilityType': facilityType,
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
