import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/eshterili_model.dart';
import '../models/wassalni_model.dart';
import 'agent_application_service.dart';
import 'group_deal_service.dart';
import 'notification_inbox_service.dart';
import 'quick_service_status_service.dart';
import 'remote_push_service.dart';

/// خدمة إدارة رحلات وحجوزات ومناوبات السائقين في «وصّلني» (سيارة ملاكي خاصة أو توك توك)
class WassalniService {
  WassalniService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _ridesCol =>
      _firestore.collection('wassalni_rides');

  static const int maxCodeAttempts = 5;

  static const List<String> tripPurposeOptions = [
    'مشوار عادي / شخصي',
    'فرح / مناسبة سعيدة 💍',
    'سفر / مطار / محطة ✈️',
    'زيارة طبيب / مستشفى 🏥',
    'دراسة / جامعة / مدرسة 🎓',
    'عمل / مصلحة حكومية 💼',
    'تسوق / قضاء حوائج 🛍️',
    'أخرى',
  ];

  /// توليد كود تحقق سري للرحلة من 4 أرقام
  static String generateClaimCode() => GroupDealService.generateClaimCode();

  /// توليد رقم رحلة فريد غير متكرر: WAS-YYYYMMDD-XXXX
  static String generateRideNumber() {
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final rand = (1000 + Random.secure().nextInt(9000)).toString();
    return 'WAS-$y$m$d-$rand';
  }

  /// إنشاء طلب رحلة جديد وإخطار الإدارة والسائقين
  Future<String> createRide({
    required String userId,
    required String userName,
    required String userPhone,
    required WassalniVehicleType vehicleType,
    required String pickupLocation,
    required String dropoffLocation,
    bool isRoundTrip = false,
    String tripPurpose = 'مشوار عادي / شخصي',
    String scheduledTimeText = 'الآن فوراً',
    DateTime? scheduledAt,
    int passengersCount = 1,
    double estimatedFare = 0.0,
    String notes = '',
  }) async {
    await QuickServiceStatusService(firestore: _firestore)
        .ensureEnabled(QuickServiceKeys.wassalni);
    final docRef = _ridesCol.doc();
    final ride = WassalniRide(
      id: docRef.id,
      rideNumber: generateRideNumber(),
      userId: userId,
      userName: userName.trim(),
      userPhone: userPhone.trim(),
      vehicleType: vehicleType,
      pickupLocation: pickupLocation.trim(),
      dropoffLocation: dropoffLocation.trim(),
      isRoundTrip: isRoundTrip,
      tripPurpose: tripPurpose.trim().isEmpty
          ? 'مشوار عادي / شخصي'
          : tripPurpose.trim(),
      scheduledTimeText: scheduledTimeText.trim().isEmpty
          ? 'الآن فوراً'
          : scheduledTimeText.trim(),
      scheduledAt: scheduledAt,
      passengersCount: passengersCount.clamp(1, 8),
      estimatedFare: estimatedFare,
      claimCode: generateClaimCode(),
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );

    await docRef.set(ride.toJson());
    unawaited(RemotePushService.notifyAdmins('wassalni_rides'));
    return docRef.id;
  }

  /// بث السائقين المتاحين مرتبين: المتفرغ أولاً ثم الأقل في رحلات وصّلني النشطة
  Stream<List<EshteriliAgentOption>> watchAvailableDrivers() {
    return _firestore
        .collection('users')
        .snapshots()
        .map((snap) {
      final list = snap.docs.where((doc) {
        final d = doc.data();
        if (d['isActive'] == false || d['isAdminPaused'] == true) return false;
        final role = (d['role'] as String?) ?? '';
        final roles = (d['roles'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [];
        return role == 'delivery_agent' || roles.contains('delivery_agent');
      }).map((doc) {
        final d = doc.data();
        return EshteriliAgentOption.fromUserDoc(
          d,
          doc.id,
          activeOrdersCount: (d['activeWassalniCount'] as num?)?.toInt() ?? 0,
        );
      }).toList();

      list.sort((a, b) {
        if (a.isAvailable != b.isAvailable) {
          return a.isAvailable ? -1 : 1;
        }
        return a.activeOrdersCount.compareTo(b.activeOrdersCount);
      });
      return list;
    });
  }

  /// تخصيص سائق وتحديد الأجرة النهائية ذرياً عبر Transaction
  Future<void> assignDriver({
    required String rideId,
    required String driverName,
    required String driverPhone,
    String vehicleInfo = '',
    double finalFare = 0.0,
    String driverId = '',
  }) async {
    final rideRef = _ridesCol.doc(rideId);
    late String rideNumber;
    late String customerUid;
    late String customerName;

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(rideRef);
      if (!snap.exists) throw StateError('الرحلة غير موجودة');
      final data = snap.data()!;
      final status = WassalniStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal || data['financialLocked'] == true) {
        throw StateError('لا يمكن تعديل رحلة منتهية أو مقفلة محاسبياً');
      }

      rideNumber = (data['rideNumber'] as String?) ?? rideId;
      customerUid = (data['userId'] as String?) ?? '';
      customerName = (data['userName'] as String?) ?? '';
      final oldDriverId = (data['driverId'] as String?) ?? '';

      DocumentSnapshot<Map<String, dynamic>>? oldDriverSnap;
      DocumentSnapshot<Map<String, dynamic>>? newDriverSnap;
      if (oldDriverId.isNotEmpty && oldDriverId != driverId) {
        oldDriverSnap =
            await tx.get(_firestore.collection('users').doc(oldDriverId));
      }
      if (driverId.isNotEmpty && oldDriverId != driverId) {
        newDriverSnap =
            await tx.get(_firestore.collection('users').doc(driverId));
      }

      tx.update(rideRef, {
        'driverId': driverId.trim(),
        'driverName': driverName.trim(),
        'driverPhone': driverPhone.trim(),
        'vehicleInfo': vehicleInfo.trim(),
        if (finalFare > 0) 'finalFare': finalFare,
        'status': WassalniStatus.accepted.code,
      });

      if (oldDriverSnap != null) {
        final cnt =
            (oldDriverSnap.data()?['activeWassalniCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(oldDriverId),
          {'activeWassalniCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
      if (newDriverSnap != null) {
        final cnt =
            (newDriverSnap.data()?['activeWassalniCount'] as num?)?.toInt() ??
                0;
        tx.set(
          _firestore.collection('users').doc(driverId),
          {'activeWassalniCount': cnt + 1},
          SetOptions(merge: true),
        );
      }
    });

    if (driverId.isNotEmpty) {
      _notifyUser(
        userId: driverId,
        title: 'رحلة «وصّلني» جديدة مُوجَّهة إليك 🚖',
        body: 'تم تكليفك بالرحلة ($rideNumber) للعميل $customerName.',
        kind: 'wassalni_assigned',
      );
      unawaited(
        AgentApplicationService.pushToUserDevice(
          firestore: _firestore,
          userId: driverId,
          title: 'رحلة «وصّلني» جديدة مُوجَّهة إليك 🚖',
          body: 'تم تكليفك بالرحلة ($rideNumber) للعميل $customerName.',
          collection: 'wassalni_rides',
          itemId: rideId,
        ),
      );
    }
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'تم تأكيد سائق رحلتك 🚖',
        body:
            'السائق $driverName في طريقه إليك للرحلة ($rideNumber). احتفظ بكود الرحلة لتأكيد الوصول.',
        kind: 'wassalni_assigned',
      );
    }
  }

  /// توثيق وصول السائق لنقطة الانطلاق
  Future<void> markArrivedAtPickup(String rideId) async {
    await _ridesCol.doc(rideId).update({
      'arrivedAtPickup': true,
      'arrivedAt': FieldValue.serverTimestamp(),
      'status': WassalniStatus.arrived.code,
    });
  }

  /// تحديث حالة الرحلة (مع قفل الحالات النهائية)
  Future<void> updateStatus(String rideId, WassalniStatus status) async {
    final snap = await _ridesCol.doc(rideId).get();
    if (!snap.exists) return;
    final data = snap.data()!;
    if (data['financialLocked'] == true ||
        WassalniStatusX.fromCode(data['status'] as String?).isTerminal) {
      throw StateError('الرحلة مقفلة محاسبياً بعد الإغلاق');
    }
    await _ridesCol.doc(rideId).update({
      'status': status.code,
      if (status == WassalniStatus.completed) ...{
        'completedAt': FieldValue.serverTimestamp(),
        'financialLocked': true,
      },
    });
  }

  /// طلب إلغاء متأخر من العميل بعد تعيين/تحرك السائق
  Future<void> requestLateCancel(String rideId,
      {required String reason}) async {
    final docRef = _ridesCol.doc(rideId);
    final snap = await docRef.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final rideNumber = (data['rideNumber'] as String?) ?? rideId;
    final userName = (data['userName'] as String?) ?? 'عميل';
    final driverId = (data['driverId'] as String?) ?? '';

    await docRef.update({
      'status': WassalniStatus.cancelRequested.code,
      'cancellationReason': reason.trim(),
    });

    unawaited(RemotePushService.notifyAdmins('wassalni_rides'));
    if (driverId.isNotEmpty) {
      _notifyUser(
        userId: driverId,
        title: 'طلب إلغاء رحلة متأخر ⚠️',
        body:
            'طلب العميل $userName إلغاء الرحلة ($rideNumber). السبب: $reason',
        kind: 'wassalni_cancel_request',
      );
    }
  }

  /// توثيق إلغاء الرحلة عند وصول السائق وحفظ رسوم المشوار للسائق
  Future<void> markCancelledOnArrival({
    required String rideId,
    required String reason,
    double arrivalCompensationFare = 10.0,
  }) async {
    final rideRef = _ridesCol.doc(rideId);
    late String rideNumber;
    late String customerUid;
    late String customerName;
    late String driverId;

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(rideRef);
      if (!snap.exists) return;
      final data = snap.data()!;
      final status = WassalniStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal) return;

      rideNumber = (data['rideNumber'] as String?) ?? rideId;
      customerUid = (data['userId'] as String?) ?? '';
      customerName = (data['userName'] as String?) ?? '';
      driverId = (data['driverId'] as String?) ?? '';

      DocumentSnapshot<Map<String, dynamic>>? driverSnap;
      DocumentSnapshot<Map<String, dynamic>>? custSnap;
      if (driverId.isNotEmpty) {
        driverSnap = await tx.get(_firestore.collection('users').doc(driverId));
      }
      if (customerUid.isNotEmpty) {
        custSnap =
            await tx.get(_firestore.collection('users').doc(customerUid));
      }

      tx.update(rideRef, {
        'status': WassalniStatus.cancelledOnArrival.code,
        'cancellationReason': reason.trim(),
        'finalFare': arrivalCompensationFare,
        'financialLocked': true,
      });

      if (driverSnap != null) {
        final cnt =
            (driverSnap.data()?['activeWassalniCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(driverId),
          {'activeWassalniCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
      if (custSnap != null) {
        final lateCnt =
            (custSnap.data()?['wassalniLateCancelCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(customerUid),
          {'wassalniLateCancelCount': lateCnt + 1},
          SetOptions(merge: true),
        );
      }
    });

    final body =
        'تم توثيق إلغاء رحلة ($rideNumber) للعميل ($customerName) عند وصول السائق. السبب: $reason';
    unawaited(RemotePushService.notifyAdmins('wassalni_rides'));
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'توثيق إلغاء الرحلة عند الوصول ⚠️',
        body: body,
        kind: 'wassalni_cancelled_arrival',
      );
    }
    if (driverId.isNotEmpty) {
      _notifyUser(
        userId: driverId,
        title: 'تم حفظ تعويض الوصول للرحلة ($rideNumber)',
        body: body,
        kind: 'wassalni_cancelled_arrival',
      );
    }
  }

  /// إتمام الرحلة بمطابقة كود العميل السري (4 أرقام) وإرسال الإشعار الموحد للثلاثة
  Future<bool> verifyAndCompleteRide({
    required String rideId,
    required String inputCode,
    required String driverUid,
    DateTime? nowOverride,
  }) async {
    final docRef = _ridesCol.doc(rideId);
    bool verified = false;
    String rideNumber = '';
    String customerUid = '';
    String customerName = '';
    String assignedDriverId = '';

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) return;

      final data = snap.data()!;
      final status = WassalniStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal) return;

      // ضابط زمني: لا يمكن إتمام رحلة مجدولة قبل حلول موعدها المحدد
      final rawScheduledAt = data['scheduledAt'];
      final DateTime? scheduledAt =
          rawScheduledAt is Timestamp ? rawScheduledAt.toDate() : null;
      final effectiveNow = nowOverride ?? DateTime.now();
      if (scheduledAt != null && effectiveNow.isBefore(scheduledAt)) {
        final timeLabel = (data['scheduledTimeText'] as String?) ?? '';
        throw StateError(
          'لا يمكن إتمام الرحلة قبل حلول موعدها المحدد ($timeLabel) — يمكن إلغاؤها فقط إذا تعذر التنفيذ.',
        );
      }

      final attempts = (data['failedCodeAttempts'] as num?)?.toInt() ?? 0;
      if (attempts >= maxCodeAttempts) {
        throw StateError(
          'تم إيقاف التحقق مؤقتاً لتجاوز الحد الأقصى لمحاولات الكود الخاطئة ($maxCodeAttempts).',
        );
      }

      final realCode = (data['claimCode'] as String?) ?? '';
      if (realCode.trim() != inputCode.trim()) {
        tx.update(docRef, {'failedCodeAttempts': attempts + 1});
        verified = false;
        return;
      }

      rideNumber = (data['rideNumber'] as String?) ?? rideId;
      customerUid = (data['userId'] as String?) ?? '';
      customerName = (data['userName'] as String?) ?? '';
      assignedDriverId = (data['driverId'] as String?) ?? '';

      DocumentSnapshot<Map<String, dynamic>>? driverSnap;
      if (assignedDriverId.isNotEmpty) {
        driverSnap =
            await tx.get(_firestore.collection('users').doc(assignedDriverId));
      }

      tx.update(docRef, {
        'status': WassalniStatus.completed.code,
        'completedAt': FieldValue.serverTimestamp(),
        'completedBy': driverUid,
        'financialLocked': true,
      });

      if (driverSnap != null) {
        final cnt =
            (driverSnap.data()?['activeWassalniCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(assignedDriverId),
          {'activeWassalniCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }

      verified = true;
    });

    if (!verified) return false;

    final completionMsg =
        'تم إتمام رحلة وصّلني ($rideNumber) للعميل ($customerName)';
    if (customerUid.isNotEmpty) {
      _notifyUser(
        userId: customerUid,
        title: 'تم الوصول بالسلامة ✅',
        body: completionMsg,
        kind: 'wassalni_completed',
      );
    }
    final targetDriver =
        assignedDriverId.isNotEmpty ? assignedDriverId : driverUid;
    if (targetDriver.isNotEmpty) {
      _notifyUser(
        userId: targetDriver,
        title: 'تم تأكيد إتمام الرحلة ✅',
        body: completionMsg,
        kind: 'wassalni_completed',
      );
    }
    unawaited(_notifyAdminsRideCompleted(rideNumber, completionMsg));
    return true;
  }

  void _notifyUser({
    required String userId,
    required String title,
    required String body,
    required String kind,
  }) {
    try {
      unawaited(
        NotificationInboxService.instance.push(
          userId: userId,
          title: title,
          body: body,
          route: '/wassalni',
          kind: kind,
        ),
      );
    } catch (_) {}
  }

  Future<void> _notifyAdminsRideCompleted(
      String rideNumber, String completionMsg) async {
    try {
      final adminsSnap = await _firestore
          .collection('users')
          .where('role', whereIn: ['admin', 'assistant_admin', 'commercial_admin'])
          .get();
      for (final doc in adminsSnap.docs) {
        _notifyUser(
          userId: doc.id,
          title: 'إتمام رحلة وصّلني ✅',
          body: completionMsg,
          kind: 'wassalni_completed',
        );
      }
      unawaited(RemotePushService.notifyAdmins('wassalni_rides'));
    } catch (_) {}
  }

  /// إلغاء الرحلة قبل تحرك السائق
  Future<void> cancelRide(String rideId, {String reason = ''}) async {
    final rideRef = _ridesCol.doc(rideId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(rideRef);
      if (!snap.exists) return;
      final data = snap.data()!;
      final status = WassalniStatusX.fromCode(data['status'] as String?);
      if (status.isTerminal) return;

      final driverId = (data['driverId'] as String?) ?? '';
      DocumentSnapshot<Map<String, dynamic>>? driverSnap;
      if (driverId.isNotEmpty) {
        driverSnap = await tx.get(_firestore.collection('users').doc(driverId));
      }
      tx.update(rideRef, {
        'status': WassalniStatus.cancelled.code,
        if (reason.trim().isNotEmpty) 'cancellationReason': reason.trim(),
      });
      if (driverSnap != null) {
        final cnt =
            (driverSnap.data()?['activeWassalniCount'] as num?)?.toInt() ?? 0;
        tx.set(
          _firestore.collection('users').doc(driverId),
          {'activeWassalniCount': (cnt - 1).clamp(0, 9999)},
          SetOptions(merge: true),
        );
      }
    });
  }

  /// حذف رحلة (للإدارة)
  Future<void> deleteRide(String rideId) async {
    await _ridesCol.doc(rideId).delete();
  }

  /// متابعة رحلات المستخدم الحالي (بحد أقصى 30 رحلة حديثة)
  Stream<List<WassalniRide>> watchMyRides(String userId) {
    return _ridesCol
        .where('userId', isEqualTo: userId)
        .limit(30)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => WassalniRide.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// متابعة كل الرحلات في لوحة التحكم للإدارة
  Stream<List<WassalniRide>> watchAllRides() {
    return _ridesCol.limit(80).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => WassalniRide.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }
}
