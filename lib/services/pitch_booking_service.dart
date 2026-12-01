import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/pitch_booking_model.dart';

class PitchSlotAlreadyBookedException implements Exception {
  PitchSlotAlreadyBookedException([
    this.message = 'هذا الموعد محجوز بالفعل لشخص آخر — يرجى اختيار وقت متاح',
  ]);
  final String message;
  @override
  String toString() => message;
}

class PitchBookingDisabledException implements Exception {
  PitchBookingDisabledException([
    this.message = 'الحجز متوقف مؤقتاً من إدارة مركز الشباب',
  ]);
  final String message;
  @override
  String toString() => message;
}

class PitchBookingService {
  PitchBookingService({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  static const String collection = 'pitch_bookings';
  static const String settingsCollection = 'pitch_settings';
  static const String defaultSettingsDoc = 'main';
  static const String defaultPitchId = 'main_5v5';

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  static String generateBookingCode([Random? random]) {
    final rng = random ?? Random.secure();
    return (1000 + rng.nextInt(9000)).toString();
  }

  static String generateBookingNumber(String dateKey, int hour) {
    final compactDate = dateKey.replaceAll('-', '');
    final h = hour.toString().padLeft(2, '0');
    return 'YC-$compactDate-$h';
  }

  Stream<PitchSettings> watchSettings() {
    final db = _db;
    if (db == null) return Stream.value(const PitchSettings());
    return db
        .collection(settingsCollection)
        .doc(defaultSettingsDoc)
        .snapshots()
        .map((snap) => PitchSettings.fromJson(snap.data()));
  }

  Future<void> updateSettings(PitchSettings settings) async {
    final db = _db;
    if (db == null) return;
    await db
        .collection(settingsCollection)
        .doc(defaultSettingsDoc)
        .set(settings.toJson(), SetOptions(merge: true));
  }

  /// بث حجوزات يوم محدد في الوقت الفعلي (مرتبة بالساعة).
  Stream<List<PitchBooking>> watchBookingsForDate(
    String dateKey, {
    String pitchId = defaultPitchId,
  }) {
    final db = _db;
    if (db == null) return Stream.value(const []);
    return db
        .collection(collection)
        .where('dateKey', isEqualTo: dateKey)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => PitchBooking.fromJson(d.data(), d.id))
          .where((b) => b.pitchId == pitchId && b.isActiveSlot)
          .toList()
        ..sort((a, b) => a.hour.compareTo(b.hour));
      return list;
    });
  }

  /// بث حجوزات مستخدم محدد (الأحدث أولاً، فرز كلاينتي بلا فهرس مركب).
  Stream<List<PitchBooking>> watchMyBookings(String userId) {
    final db = _db;
    if (db == null || userId.isEmpty) return Stream.value(const []);
    return db
        .collection(collection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => PitchBooking.fromJson(d.data(), d.id))
          .toList()
        ..sort((a, b) {
          final dateCmp = b.dateKey.compareTo(a.dateKey);
          if (dateCmp != 0) return dateCmp;
          return b.hour.compareTo(a.hour);
        });
      return list;
    });
  }

  /// حجز ذري مضمون يمنع تماماً حجز نفس الساعة لشخصين في نفس اللحظة.
  Future<PitchBooking> bookSlotAtomically({
    required String dateKey,
    required int hour,
    required String userId,
    required String userName,
    required String userPhone,
    String pitchId = defaultPitchId,
    String teamName = '',
    String notes = '',
    double? priceOverride,
  }) async {
    final db = _db;
    if (db == null) {
      throw StateError('Firestore غير مهيأ');
    }

    final slotId = PitchBooking.buildSlotId(
      pitchId: pitchId,
      dateKey: dateKey,
      hour: hour,
    );
    final slotRef = db.collection(collection).doc(slotId);
    final settingsRef =
        db.collection(settingsCollection).doc(defaultSettingsDoc);

    final code = generateBookingCode();
    final bookingNumber = generateBookingNumber(dateKey, hour);

    return db.runTransaction<PitchBooking>((tx) async {
      final settingsSnap = await tx.get(settingsRef);
      final settings = PitchSettings.fromJson(settingsSnap.data());
      if (!settings.isBookingEnabled) {
        throw PitchBookingDisabledException(
          settings.maintenanceNote.trim().isNotEmpty
              ? settings.maintenanceNote.trim()
              : 'الحجز متوقف مؤقتاً من إدارة مركز الشباب',
        );
      }

      final slotSnap = await tx.get(slotRef);
      if (slotSnap.exists) {
        final existingStatus =
            PitchBookingStatus.fromCode(slotSnap.data()?['status'] as String?);
        if (existingStatus != PitchBookingStatus.cancelled) {
          throw PitchSlotAlreadyBookedException();
        }
      }

      final effectivePrice = priceOverride ?? settings.priceForHour(hour);
      final booking = PitchBooking(
        id: slotId,
        pitchId: pitchId,
        dateKey: dateKey,
        hour: hour,
        userId: userId,
        userName: userName.trim(),
        userPhone: userPhone.trim(),
        teamName: teamName.trim(),
        notes: notes.trim(),
        price: effectivePrice,
        bookingNumber: bookingNumber,
        bookingCode: code,
      );

      tx.set(slotRef, {
        'pitchId': pitchId,
        'dateKey': dateKey,
        'hour': hour,
        'userId': userId,
        'userName': booking.userName,
        'userPhone': booking.userPhone,
        'teamName': booking.teamName,
        'notes': booking.notes,
        'price': effectivePrice,
        'bookingNumber': bookingNumber,
        'bookingCode': code,
        'status': PitchBookingStatus.confirmed.code,
        'cancellationReason': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return booking;
    });
  }

  /// إلغاء الحجز لتحرير الساعة فوراً لبقية شباب القرية.
  Future<void> cancelBooking(String bookingId, {String reason = ''}) async {
    final db = _db;
    if (db == null) return;
    await db.collection(collection).doc(bookingId).update({
      'status': PitchBookingStatus.cancelled.code,
      'cancellationReason': reason.trim(),
      'cancelledAt': FieldValue.serverTimestamp(),
    });
  }

  /// حظر ساعة معينة من الإدارة (لبطولة أو صيانة).
  Future<void> adminBlockSlot({
    required String dateKey,
    required int hour,
    required String adminUid,
    String pitchId = defaultPitchId,
    String note = 'مغلق لبطولة / صيانة',
  }) async {
    final db = _db;
    if (db == null) return;
    final slotId = PitchBooking.buildSlotId(
      pitchId: pitchId,
      dateKey: dateKey,
      hour: hour,
    );
    final slotRef = db.collection(collection).doc(slotId);
    await db.runTransaction((tx) async {
      final snap = await tx.get(slotRef);
      if (snap.exists) {
        final st = PitchBookingStatus.fromCode(snap.data()?['status'] as String?);
        if (st != PitchBookingStatus.cancelled) {
          throw PitchSlotAlreadyBookedException(
              'هذه الساعة محجوزة بالفعل — ألغِ الحجز أولاً');
        }
      }
      tx.set(slotRef, {
        'pitchId': pitchId,
        'dateKey': dateKey,
        'hour': hour,
        'userId': adminUid,
        'userName': 'إدارة مركز الشباب',
        'userPhone': '',
        'teamName': note.trim().isEmpty ? 'إدارة المركز' : note.trim(),
        'notes': note.trim(),
        'price': 0.0,
        'bookingNumber': generateBookingNumber(dateKey, hour),
        'bookingCode': '0000',
        'status': PitchBookingStatus.blocked.code,
        'cancellationReason': '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> adminMarkCompleted(String bookingId) async {
    final db = _db;
    if (db == null) return;
    await db.collection(collection).doc(bookingId).update({
      'status': PitchBookingStatus.completed.code,
      'completedAt': FieldValue.serverTimestamp(),
    });
  }
}
