import 'package:cloud_firestore/cloud_firestore.dart';

/// حالات حجز ملعب كرة القدم بمركز الشباب.
enum PitchBookingStatus {
  pending('pending', 'بانتظار الموافقة'),
  confirmed('confirmed', 'مؤكد'),
  completed('completed', 'تم اللعب'),
  cancelled('cancelled', 'ملغي'),
  blocked('blocked', 'محجوز للإدارة / صيانة');

  const PitchBookingStatus(this.code, this.labelArabic);
  final String code;
  final String labelArabic;

  static PitchBookingStatus fromCode(String? code) {
    return PitchBookingStatus.values.firstWhere(
      (s) => s.code == code,
      orElse: () => PitchBookingStatus.confirmed,
    );
  }
}

/// عضو مجلس إدارة مركز الشباب.
class BoardMember {
  const BoardMember({
    required this.name,
    this.roleTitle = '',
    this.phone = '',
    this.photoUrl = '',
  });

  final String name;
  final String roleTitle;
  final String phone;
  final String photoUrl;

  factory BoardMember.fromJson(Map<String, dynamic> json) {
    return BoardMember(
      name: (json['name'] as String? ?? '').trim(),
      roleTitle: (json['roleTitle'] as String? ?? '').trim(),
      phone: (json['phone'] as String? ?? '').trim(),
      photoUrl: (json['photoUrl'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'roleTitle': roleTitle,
        'phone': phone,
        'photoUrl': photoUrl,
      };
}

/// إعدادات مركز الشباب وملعب كرة القدم (التسعيرة، ساعات العمل، الغلاف، ومجلس الإدارة).
class PitchSettings {
  const PitchSettings({
    this.pitchName = 'ملعب مركز شباب أبودشيشة الخماسي',
    this.openHour = 8,
    this.closeHour = 24,
    this.nightStartHour = 17,
    this.dayPrice = 80.0,
    this.nightPrice = 120.0,
    this.isBookingEnabled = true,
    this.maintenanceNote = '',
    this.coverImageUrl = '',
    this.aboutText =
        'مؤسسة شبابية ورياضية وثقافية لخدمة شباب وأبناء قرية أبودشيشة، وتضم ملعب كرة قدم خماسي مجهز بالإضاءة الليلية وأنشطة ثقافية واجتماعية.',
    this.workingHoursText = 'يومياً من ٨:٠٠ صباحاً حتى ١٢:٠٠ منتصف الليل',
    this.boardMembers = const [],
    this.maxBatchSlots = 12,
    this.maxAdvanceDays = 45,
  });

  final String pitchName;
  final int openHour;
  final int closeHour;
  final int nightStartHour;
  final double dayPrice;
  final double nightPrice;
  final bool isBookingEnabled;
  final String maintenanceNote;
  final String coverImageUrl;
  final String aboutText;
  final String workingHoursText;
  final List<BoardMember> boardMembers;
  final int maxBatchSlots;
  final int maxAdvanceDays;

  double priceForHour(int hour) => hour >= nightStartHour ? nightPrice : dayPrice;

  bool isNightHour(int hour) => hour >= nightStartHour;

  factory PitchSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PitchSettings();
    final rawBoard = json['boardMembers'] as List<dynamic>? ?? const [];
    return PitchSettings(
      pitchName: (json['pitchName'] as String? ?? '').trim().isNotEmpty
          ? (json['pitchName'] as String).trim()
          : 'ملعب مركز شباب أبودشيشة الخماسي',
      openHour: (json['openHour'] as num?)?.toInt() ?? 8,
      closeHour: (json['closeHour'] as num?)?.toInt() ?? 24,
      nightStartHour: (json['nightStartHour'] as num?)?.toInt() ?? 17,
      dayPrice: (json['dayPrice'] as num?)?.toDouble() ?? 80.0,
      nightPrice: (json['nightPrice'] as num?)?.toDouble() ?? 120.0,
      isBookingEnabled: json['isBookingEnabled'] as bool? ?? true,
      maintenanceNote: json['maintenanceNote'] as String? ?? '',
      coverImageUrl: (json['coverImageUrl'] as String? ?? '').trim(),
      aboutText: (json['aboutText'] as String? ?? '').trim().isNotEmpty
          ? (json['aboutText'] as String).trim()
          : 'مؤسسة شبابية ورياضية وثقافية لخدمة شباب وأبناء قرية أبودشيشة، وتضم ملعب كرة قدم خماسي مجهز بالإضاءة الليلية وأنشطة ثقافية واجتماعية.',
      workingHoursText:
          (json['workingHoursText'] as String? ?? '').trim().isNotEmpty
              ? (json['workingHoursText'] as String).trim()
              : 'يومياً من ٨:٠٠ صباحاً حتى ١٢:٠٠ منتصف الليل',
      boardMembers: rawBoard
          .whereType<Map<String, dynamic>>()
          .map(BoardMember.fromJson)
          .where((m) => m.name.isNotEmpty)
          .toList(),
      maxBatchSlots: (json['maxBatchSlots'] as num?)?.toInt() ?? 12,
      maxAdvanceDays: (json['maxAdvanceDays'] as num?)?.toInt() ?? 45,
    );
  }

  Map<String, dynamic> toJson() => {
        'pitchName': pitchName,
        'openHour': openHour,
        'closeHour': closeHour,
        'nightStartHour': nightStartHour,
        'dayPrice': dayPrice,
        'nightPrice': nightPrice,
        'isBookingEnabled': isBookingEnabled,
        'maintenanceNote': maintenanceNote,
        'coverImageUrl': coverImageUrl,
        'aboutText': aboutText,
        'workingHoursText': workingHoursText,
        'boardMembers': boardMembers.map((m) => m.toJson()).toList(),
        'maxBatchSlots': maxBatchSlots,
        'maxAdvanceDays': maxAdvanceDays,
      };

  PitchSettings copyWith({
    String? pitchName,
    int? openHour,
    int? closeHour,
    int? nightStartHour,
    double? dayPrice,
    double? nightPrice,
    bool? isBookingEnabled,
    String? maintenanceNote,
    String? coverImageUrl,
    String? aboutText,
    String? workingHoursText,
    List<BoardMember>? boardMembers,
    int? maxBatchSlots,
    int? maxAdvanceDays,
  }) {
    return PitchSettings(
      pitchName: pitchName ?? this.pitchName,
      openHour: openHour ?? this.openHour,
      closeHour: closeHour ?? this.closeHour,
      nightStartHour: nightStartHour ?? this.nightStartHour,
      dayPrice: dayPrice ?? this.dayPrice,
      nightPrice: nightPrice ?? this.nightPrice,
      isBookingEnabled: isBookingEnabled ?? this.isBookingEnabled,
      maintenanceNote: maintenanceNote ?? this.maintenanceNote,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      aboutText: aboutText ?? this.aboutText,
      workingHoursText: workingHoursText ?? this.workingHoursText,
      boardMembers: boardMembers ?? this.boardMembers,
      maxBatchSlots: maxBatchSlots ?? this.maxBatchSlots,
      maxAdvanceDays: maxAdvanceDays ?? this.maxAdvanceDays,
    );
  }
}

/// نموذج حجز ساعة ملعب كرة القدم بمركز الشباب.
class PitchBooking {
  const PitchBooking({
    required this.id,
    required this.pitchId,
    required this.dateKey,
    required this.hour,
    required this.userId,
    required this.userName,
    required this.userPhone,
    this.teamName = '',
    this.notes = '',
    this.price = 80.0,
    this.bookingNumber = '',
    this.bookingCode = '',
    this.groupBookingId = '',
    this.status = PitchBookingStatus.confirmed,
    this.cancellationReason = '',
    this.createdAt,
  });

  final String id;
  final String pitchId;
  final String dateKey; // YYYY-MM-DD
  final int hour; // 8..23
  final String userId;
  final String userName;
  final String userPhone;
  final String teamName;
  final String notes;
  final double price;
  final String bookingNumber;
  final String bookingCode;
  final String groupBookingId;
  final PitchBookingStatus status;
  final String cancellationReason;
  final DateTime? createdAt;

  /// المعرّف الحتمي للساعة لمنع الحجز المزدوج نهائياً.
  static String buildSlotId({
    String pitchId = 'main_5v5',
    required String dateKey,
    required int hour,
  }) {
    final h = hour.toString().padLeft(2, '0');
    return '${pitchId}_${dateKey}_$h';
  }

  /// تنسيق مفتاح التاريخ YYYY-MM-DD.
  static String formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// تنسيق الساعة بشكل عربي واضح (مثلاً: ٦:٠٠ م - ٧:٠٠ م).
  static String formatHourRange(int hour) {
    String fmt(int h24) {
      final norm = h24 % 24;
      final period = norm < 12 ? 'ص' : 'م';
      final h12 = norm % 12 == 0 ? 12 : norm % 12;
      return '$h12:00 $period';
    }

    return '${fmt(hour)} - ${fmt(hour + 1)}';
  }

  bool get isActiveSlot => status != PitchBookingStatus.cancelled;

  factory PitchBooking.fromJson(Map<String, dynamic> json, String id) {
    return PitchBooking(
      id: id,
      pitchId: json['pitchId'] as String? ?? 'main_5v5',
      dateKey: json['dateKey'] as String? ?? '',
      hour: (json['hour'] as num?)?.toInt() ?? 0,
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      userPhone: json['userPhone'] as String? ?? '',
      teamName: json['teamName'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      bookingNumber: json['bookingNumber'] as String? ?? '',
      bookingCode: json['bookingCode'] as String? ?? '',
      groupBookingId: json['groupBookingId'] as String? ?? '',
      status: PitchBookingStatus.fromCode(json['status'] as String?),
      cancellationReason: json['cancellationReason'] as String? ?? '',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toJson() => {
        'pitchId': pitchId,
        'dateKey': dateKey,
        'hour': hour,
        'userId': userId,
        'userName': userName,
        'userPhone': userPhone,
        'teamName': teamName,
        'notes': notes,
        'price': price,
        'bookingNumber': bookingNumber,
        'bookingCode': bookingCode,
        'groupBookingId': groupBookingId,
        'status': status.code,
        'cancellationReason': cancellationReason,
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
      };
}
