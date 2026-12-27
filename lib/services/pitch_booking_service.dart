import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/pitch_booking_model.dart';
import 'agent_application_service.dart';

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

  /// ضوابط منع التخريب والحجوزات العشوائية:
  static const int maxPendingSlotsPerUser = 8;
  static const int maxActiveUpcomingSlotsPerUser = 12;
  static const int maxHoursPerDayPerUser = 3;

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

  /// بث حجوزات شهر كامل في الوقت الفعلي لتلوين التقويم الشهري.
  Stream<List<PitchBooking>> watchBookingsForMonth(
    int year,
    int month, {
    String pitchId = defaultPitchId,
  }) {
    final db = _db;
    if (db == null) return Stream.value(const []);
    final ym =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
    return db
        .collection(collection)
        .where('dateKey', isGreaterThanOrEqualTo: '$ym-01')
        .where('dateKey', isLessThanOrEqualTo: '$ym-31')
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => PitchBooking.fromJson(d.data(), d.id))
          .where((b) => b.pitchId == pitchId && b.isActiveSlot)
          .toList();
    });
  }

  /// هل انتهى وقت هذه الساعة بالفعل مقارنةً بالوقت الحالي؟
  static bool isSlotInPast(String dateKey, int hour, DateTime now) {
    final parsed = DateTime.tryParse(dateKey);
    if (parsed == null) return false;
    final slotStart = DateTime(parsed.year, parsed.month, parsed.day, hour);
    return !slotStart.isAfter(now);
  }

  /// هل يحق للمستخدم إلغاء الحجز؟ (قبل الموعد بساعتين على الأقل للمستخدم العادي).
  static bool canUserCancelSlot(
    PitchBooking b,
    DateTime now, {
    bool isSportsAdmin = false,
  }) {
    if (!b.isActiveSlot) return false;
    if (isSportsAdmin) return true;
    final parsed = DateTime.tryParse(b.dateKey);
    if (parsed == null) return false;
    final slotStart = DateTime(parsed.year, parsed.month, parsed.day, b.hour);
    return slotStart.difference(now) >= const Duration(hours: 2);
  }

  /// بث الحجوزات المعلقة بانتظار موافقة أدمن الرياضة.
  Stream<List<PitchBooking>> watchPendingBookings({
    String pitchId = defaultPitchId,
  }) {
    final db = _db;
    if (db == null) return Stream.value(const []);
    return db
        .collection(collection)
        .where('status', isEqualTo: PitchBookingStatus.pending.code)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => PitchBooking.fromJson(d.data(), d.id))
          .where((b) => b.pitchId == pitchId)
          .toList()
        ..sort((a, b) {
          final d = a.dateKey.compareTo(b.dateKey);
          return d != 0 ? d : a.hour.compareTo(b.hour);
        });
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
      final list =
          snap.docs.map((d) => PitchBooking.fromJson(d.data(), d.id)).toList()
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
    bool isSportsAdmin = false,
    DateTime? nowOverride,
  }) async {
    final db = _db;
    if (db == null) {
      throw StateError('Firestore غير مهيأ');
    }
    if (hour < 0 || hour > 23) {
      throw ArgumentError('ساعة الحجز غير صحيحة');
    }
    final now = nowOverride ?? DateTime.now();
    if (nowOverride != null && isSlotInPast(dateKey, hour, now)) {
      throw PitchSlotAlreadyBookedException(
        'انتهى وقت الساعة ${PitchBooking.formatHourRange(hour)} ليوم $dateKey',
      );
    }
    if (DateTime.tryParse(dateKey) == null) {
      throw ArgumentError('تاريخ الحجز غير صحيح');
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
      if (!settings.isBookingEnabled && !isSportsAdmin) {
        throw PitchBookingDisabledException(
          settings.maintenanceNote.trim().isNotEmpty
              ? settings.maintenanceNote.trim()
              : 'الحجز متوقف مؤقتاً من إدارة مركز الشباب',
        );
      }

      if (!isSportsAdmin) {
        if (nowOverride != null) {
          final parsedDate = DateTime.parse(dateKey);
          final maxDate = DateTime(now.year, now.month, now.day)
              .add(Duration(days: settings.maxAdvanceDays));
          if (parsedDate.isAfter(maxDate)) {
            throw PitchSlotAlreadyBookedException(
              'لا يمكن الحجز لأكثر من ${settings.maxAdvanceDays} يوماً مقدماً',
            );
          }
        }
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
      final initialStatus = isSportsAdmin
          ? PitchBookingStatus.confirmed
          : PitchBookingStatus.pending;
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
        status: initialStatus,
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
        'status': initialStatus.code,
        'cancellationReason': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return booking;
    });
  }

  /// حجز ذري لمجموعة ساعات (ساعات متتالية في نفس اليوم أو ساعات في أيام متعددة).
  Future<List<PitchBooking>> bookSlotsBatch({
    required List<({String dateKey, int hour})> slots,
    required String userId,
    required String userName,
    required String userPhone,
    String pitchId = defaultPitchId,
    String teamName = '',
    String notes = '',
    bool isSportsAdmin = false,
    DateTime? nowOverride,
  }) async {
    final db = _db;
    if (db == null) throw StateError('Firestore غير مهيأ');
    if (slots.isEmpty) throw ArgumentError('يجب اختيار ساعة واحدة على الأقل');

    // إزالة التكرار وترتيب الساعات زمنياً
    final uniqueMap = <String, ({String dateKey, int hour})>{};
    for (final s in slots) {
      final id = PitchBooking.buildSlotId(
        pitchId: pitchId,
        dateKey: s.dateKey,
        hour: s.hour,
      );
      uniqueMap[id] = s;
    }
    final orderedSlots = uniqueMap.values.toList()
      ..sort((a, b) {
        final d = a.dateKey.compareTo(b.dateKey);
        return d != 0 ? d : a.hour.compareTo(b.hour);
      });

    final now = nowOverride ?? DateTime.now();
    for (final s in orderedSlots) {
      if (isSlotInPast(s.dateKey, s.hour, now)) {
        throw PitchSlotAlreadyBookedException(
          'انتهى وقت الساعة ${PitchBooking.formatHourRange(s.hour)} ليوم ${s.dateKey}',
        );
      }
    }

    if (!isSportsAdmin) {
      // 1) الحد الأقصى في اليوم الواحد للمستخدم
      final perDayCount = <String, int>{};
      for (final s in orderedSlots) {
        perDayCount[s.dateKey] = (perDayCount[s.dateKey] ?? 0) + 1;
        if (perDayCount[s.dateKey]! > maxHoursPerDayPerUser) {
          throw PitchSlotAlreadyBookedException(
            'الحد الأقصى للحجز في اليوم الواحد هو $maxHoursPerDayPerUser ساعات (${s.dateKey})',
          );
        }
      }

      // 2) فحص الحجوزات المعلقة والقادمة الحالية لهذا المستخدم لمنع إغراق النظام
      final userSnap = await db
          .collection(collection)
          .where('userId', isEqualTo: userId)
          .get();
      var existingPending = 0;
      var existingUpcomingActive = 0;
      final existingPerDay = <String, int>{};
      for (final doc in userSnap.docs) {
        final b = PitchBooking.fromJson(doc.data(), doc.id);
        if (!b.isActiveSlot || isSlotInPast(b.dateKey, b.hour, now)) continue;
        existingUpcomingActive++;
        if (b.status == PitchBookingStatus.pending) existingPending++;
        existingPerDay[b.dateKey] = (existingPerDay[b.dateKey] ?? 0) + 1;
      }

      for (final entry in perDayCount.entries) {
        final totalForDay = (existingPerDay[entry.key] ?? 0) + entry.value;
        if (totalForDay > maxHoursPerDayPerUser) {
          throw PitchSlotAlreadyBookedException(
            'لا يمكنك حجز أكثر من $maxHoursPerDayPerUser ساعات في نفس اليوم (${entry.key})',
          );
        }
      }
      if (existingPending + orderedSlots.length > maxPendingSlotsPerUser) {
        throw PitchSlotAlreadyBookedException(
          'لديك طلبات معلقة كثيرة — الحد الأقصى $maxPendingSlotsPerUser ساعات بانتظار الموافقة',
        );
      }
      if (existingUpcomingActive + orderedSlots.length >
          maxActiveUpcomingSlotsPerUser) {
        throw PitchSlotAlreadyBookedException(
          'الحد الأقصى للحجوزات القادمة النشطة هو $maxActiveUpcomingSlotsPerUser ساعة',
        );
      }
    }

    final settingsRef =
        db.collection(settingsCollection).doc(defaultSettingsDoc);
    final code = generateBookingCode();
    final groupBookingId = orderedSlots.length > 1
        ? 'GRP-${DateTime.now().millisecondsSinceEpoch}'
        : '';

    final booked = await db.runTransaction<List<PitchBooking>>((tx) async {
      final settingsSnap = await tx.get(settingsRef);
      final settings = PitchSettings.fromJson(settingsSnap.data());
      if (!settings.isBookingEnabled && !isSportsAdmin) {
        throw PitchBookingDisabledException(
          settings.maintenanceNote.trim().isNotEmpty
              ? settings.maintenanceNote.trim()
              : 'الحجز متوقف مؤقتاً من إدارة مركز الشباب',
        );
      }

      if (!isSportsAdmin && orderedSlots.length > settings.maxBatchSlots) {
        throw PitchSlotAlreadyBookedException(
          'الحد الأقصى في الطلب الواحد هو ${settings.maxBatchSlots} ساعة',
        );
      }

      if (!isSportsAdmin) {
        final maxDate = DateTime(now.year, now.month, now.day)
            .add(Duration(days: settings.maxAdvanceDays));
        for (final s in orderedSlots) {
          final parsed = DateTime.tryParse(s.dateKey);
          if (parsed != null && parsed.isAfter(maxDate)) {
            throw PitchSlotAlreadyBookedException(
              'لا يمكن الحجز لأكثر من ${settings.maxAdvanceDays} يوماً مقدماً (${s.dateKey})',
            );
          }
        }
      }

      // قراءة جميع المستندات أولاً قبل أي كتابة (قاعدة Firestore transactions)
      final refs = <DocumentReference<Map<String, dynamic>>>[];
      final snaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final s in orderedSlots) {
        final slotId = PitchBooking.buildSlotId(
          pitchId: pitchId,
          dateKey: s.dateKey,
          hour: s.hour,
        );
        final ref = db.collection(collection).doc(slotId);
        refs.add(ref);
        snaps.add(await tx.get(ref));
      }

      for (var i = 0; i < snaps.length; i++) {
        final snap = snaps[i];
        if (snap.exists) {
          final st =
              PitchBookingStatus.fromCode(snap.data()?['status'] as String?);
          if (st != PitchBookingStatus.cancelled) {
            final s = orderedSlots[i];
            throw PitchSlotAlreadyBookedException(
              'الساعة ${PitchBooking.formatHourRange(s.hour)} يوم ${s.dateKey} محجوزة بالفعل',
            );
          }
        }
      }

      final created = <PitchBooking>[];
      final initialStatus = isSportsAdmin
          ? PitchBookingStatus.confirmed
          : PitchBookingStatus.pending;
      for (var i = 0; i < orderedSlots.length; i++) {
        final s = orderedSlots[i];
        final ref = refs[i];
        final price = settings.priceForHour(s.hour);
        final bookingNumber = generateBookingNumber(s.dateKey, s.hour);
        final booking = PitchBooking(
          id: ref.id,
          pitchId: pitchId,
          dateKey: s.dateKey,
          hour: s.hour,
          userId: userId,
          userName: userName.trim(),
          userPhone: userPhone.trim(),
          teamName: teamName.trim(),
          notes: notes.trim(),
          price: price,
          bookingNumber: bookingNumber,
          bookingCode: code,
          groupBookingId: groupBookingId,
          status: initialStatus,
        );
        tx.set(ref, {
          'pitchId': pitchId,
          'dateKey': s.dateKey,
          'hour': s.hour,
          'userId': userId,
          'userName': booking.userName,
          'userPhone': booking.userPhone,
          'teamName': booking.teamName,
          'notes': booking.notes,
          'price': price,
          'bookingNumber': bookingNumber,
          'bookingCode': code,
          'groupBookingId': groupBookingId,
          'status': initialStatus.code,
          'cancellationReason': '',
          'createdAt': FieldValue.serverTimestamp(),
        });
        created.add(booking);
      }

      return created;
    });

    await _notifySportsAdmins(
      db: db,
      actorUid: userId,
      type: 'pitch_booking',
      title: booked.length > 1
          ? 'حجز ملعب متعدد (${booked.length} ساعات) ⚽'
          : 'حجز ملعب جديد ⚽',
      body:
          '${userName.trim()} حجز ${booked.length} ساعة تبدأ من ${booked.first.dateKey} (${PitchBooking.formatHourRange(booked.first.hour)})',
      targetId: booked.first.id,
    );

    return booked;
  }

  /// إلغاء جميع الحجوزات المرتبطة بنفس المجموعة.
  Future<void> cancelBookingGroup(String groupBookingId,
      {String reason = ''}) async {
    final db = _db;
    if (db == null || groupBookingId.isEmpty) return;
    final snap = await db
        .collection(collection)
        .where('groupBookingId', isEqualTo: groupBookingId)
        .get();
    for (final doc in snap.docs) {
      final st = PitchBookingStatus.fromCode(doc.data()['status'] as String?);
      if (st != PitchBookingStatus.cancelled) {
        await doc.reference.update({
          'status': PitchBookingStatus.cancelled.code,
          'cancellationReason': reason.trim(),
          'cancelledAt': FieldValue.serverTimestamp(),
        });
      }
    }
  }

  Future<void> _notifySportsAdmins({
    required FirebaseFirestore db,
    required String actorUid,
    required String type,
    required String title,
    required String body,
    required String targetId,
  }) async {
    try {
      final snap = await db
          .collection('users')
          .where('roles', arrayContains: 'sports_admin')
          .get();
      for (final doc in snap.docs) {
        if (doc.id == actorUid) continue;
        await db.collection('notifications').add({
          'userId': doc.id,
          'title': title,
          'body': body,
          'type': type,
          'targetId': targetId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
        unawaited(AgentApplicationService.pushToUserDevice(
          firestore: db,
          userId: doc.id,
          title: title,
          body: body,
          collection: collection,
          itemId: targetId,
        ));
      }
    } catch (_) {}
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
        final st =
            PitchBookingStatus.fromCode(snap.data()?['status'] as String?);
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

  Future<void> adminApproveBooking(PitchBooking booking) async {
    final db = _db;
    if (db == null) return;
    await db.collection(collection).doc(booking.id).update({
      'status': PitchBookingStatus.confirmed.code,
      'approvedAt': FieldValue.serverTimestamp(),
    });
    if (booking.userId.isNotEmpty) {
      const title = 'تم تأكيد حجز الملعب ✅⚽';
      final body =
          'تمت الموافقة على حجزك ليوم ${booking.dateKey} (${PitchBooking.formatHourRange(booking.hour)}) • كود التأكيد: ${booking.bookingCode}';
      await db.collection('notifications').add({
        'userId': booking.userId,
        'title': title,
        'body': body,
        'type': 'pitch_booking_approved',
        'targetId': booking.id,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      unawaited(AgentApplicationService.pushToUserDevice(
        firestore: db,
        userId: booking.userId,
        title: title,
        body: body,
        collection: collection,
        itemId: booking.id,
      ));
    }
  }

  Future<void> adminRejectBooking(PitchBooking booking,
      {String reason = ''}) async {
    final db = _db;
    if (db == null) return;
    await db.collection(collection).doc(booking.id).update({
      'status': PitchBookingStatus.cancelled.code,
      'cancellationReason': reason.trim().isNotEmpty
          ? reason.trim()
          : 'تم الرفض من إدارة مركز الشباب',
      'cancelledAt': FieldValue.serverTimestamp(),
    });
    if (booking.userId.isNotEmpty) {
      const title = 'تحديث بخصوص طلب حجز الملعب';
      final body =
          'تعذرت الموافقة على حجز يوم ${booking.dateKey} (${PitchBooking.formatHourRange(booking.hour)})';
      await db.collection('notifications').add({
        'userId': booking.userId,
        'title': title,
        'body': body,
        'type': 'pitch_booking_rejected',
        'targetId': booking.id,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      unawaited(AgentApplicationService.pushToUserDevice(
        firestore: db,
        userId: booking.userId,
        title: title,
        body: body,
        collection: collection,
        itemId: booking.id,
      ));
    }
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
