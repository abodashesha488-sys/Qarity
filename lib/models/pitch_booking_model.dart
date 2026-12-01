import 'package:cloud_firestore/cloud_firestore.dart';

/// حالات حجز ملعب كرة القدم بمركز الشباب.
enum PitchBookingStatus {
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

/// إعدادات ملعب كرة القدم بمركز الشباب (التسعيرة وساعات العمل).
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
  });

  final String pitchName;
  final int openHour;
  final int closeHour;
  final int nightStartHour;
  final double dayPrice;
  final double nightPrice;
  final bool isBookingEnabled;
  final String maintenanceNote;

  double priceForHour(int hour) => hour >= nightStartHour ? nightPrice : dayPrice;

  bool isNightHour(int hour) => hour >= nightStartHour;

  factory PitchSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PitchSettings();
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
      };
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
        'status': status.code,
        'cancellationReason': cancellationReason,
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
      };
}
