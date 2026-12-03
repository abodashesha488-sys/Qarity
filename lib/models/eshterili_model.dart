import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/firebase_ts.dart';

/// حالة طلب خدمة «إشتريلي»
enum EshteriliStatus {
  pendingPricing, // بانتظار المراجعة وتوجيه المندوب
  pricedWaitingApproval, // تم التسعير وبانتظار موافقة العميل
  inProgress, // جاري الشراء والتوصيل
  cancelRequested, // طلب إلغاء متأخر بعد تحرك المندوب
  cancelledOnArrival, // ملغي عند وصول المندوب (يحتسب مشوار التوصيل)
  completed, // تم التسليم بنجاح
  cancelled; // ملغي قبل التحرك

  static EshteriliStatus fromCode(String? code) => EshteriliStatusX.fromCode(code);
}

extension EshteriliStatusX on EshteriliStatus {
  String get code {
    switch (this) {
      case EshteriliStatus.pendingPricing:
        return 'pending_pricing';
      case EshteriliStatus.pricedWaitingApproval:
        return 'priced_waiting_approval';
      case EshteriliStatus.inProgress:
        return 'in_progress';
      case EshteriliStatus.cancelRequested:
        return 'cancel_requested';
      case EshteriliStatus.cancelledOnArrival:
        return 'cancelled_on_arrival';
      case EshteriliStatus.completed:
        return 'completed';
      case EshteriliStatus.cancelled:
        return 'cancelled';
    }
  }

  String get labelArabic {
    switch (this) {
      case EshteriliStatus.pendingPricing:
        return 'بانتظار توجيه مندوب ⏳';
      case EshteriliStatus.pricedWaitingApproval:
        return 'بانتظار موافقتك على السعر 💬';
      case EshteriliStatus.inProgress:
        return 'جاري الشراء والتوصيل 🛵';
      case EshteriliStatus.cancelRequested:
        return 'طلب إلغاء بعد التحرك ⏳';
      case EshteriliStatus.cancelledOnArrival:
        return 'ملغي عند الوصول ⚠️';
      case EshteriliStatus.completed:
        return 'تم التسليم بنجاح ✅';
      case EshteriliStatus.cancelled:
        return 'ملغي ❌';
    }
  }

  bool get isTerminal =>
      this == EshteriliStatus.completed ||
      this == EshteriliStatus.cancelled ||
      this == EshteriliStatus.cancelledOnArrival;

  static EshteriliStatus fromCode(String? code) {
    switch (code) {
      case 'priced_waiting_approval':
        return EshteriliStatus.pricedWaitingApproval;
      case 'in_progress':
        return EshteriliStatus.inProgress;
      case 'cancel_requested':
        return EshteriliStatus.cancelRequested;
      case 'cancelled_on_arrival':
        return EshteriliStatus.cancelledOnArrival;
      case 'completed':
        return EshteriliStatus.completed;
      case 'cancelled':
        return EshteriliStatus.cancelled;
      default:
        return EshteriliStatus.pendingPricing;
    }
  }
}

/// فئة طلبات خدمة «إشتريلي» القابلة للتعديل من لوحة التحكم
class EshteriliCategory {
  final String id;
  final String name;
  final int sortOrder;
  final bool isActive;

  const EshteriliCategory({
    required this.id,
    required this.name,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory EshteriliCategory.fromJson(Map<String, dynamic> json, String docId) {
    return EshteriliCategory(
      id: docId,
      name: (json['name'] as String? ?? '').trim(),
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'sortOrder': sortOrder,
      'isActive': isActive,
    };
  }
}

/// بند منظم داخل طلب «إشتريلي» (فئة + المطلوب + الكمية)
class EshteriliOrderItem {
  final String category;
  final String name;
  final String quantity;

  const EshteriliOrderItem({
    required this.category,
    required this.name,
    required this.quantity,
  });

  factory EshteriliOrderItem.fromJson(Map<String, dynamic> json) {
    return EshteriliOrderItem(
      category: (json['category'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      quantity: (json['quantity'] as String? ?? '1').trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'category': category,
      'name': name,
      'quantity': quantity,
    };
  }

  String get formattedLine =>
      '[$category] $name (${quantity.isEmpty ? '1' : quantity})';
}

/// بيانات المندوب/السائق المتاح للتعيين الآلي/اليدوي من لوحة التحكم
class EshteriliAgentOption {
  final String uid;
  final String name;
  final String phone;
  final bool isAvailable;
  final int activeOrdersCount;
  final String agentType; // 'driver' | 'courier' | 'both'
  final int activeWassalniCount;
  final int activeDeliveryCount;
  final bool isAdminPaused;
  final String vehicleInfo;

  const EshteriliAgentOption({
    required this.uid,
    required this.name,
    required this.phone,
    this.isAvailable = true,
    this.activeOrdersCount = 0,
    this.agentType = 'both',
    this.activeWassalniCount = 0,
    this.activeDeliveryCount = 0,
    this.isAdminPaused = false,
    this.vehicleInfo = '',
  });

  String get roleLabelArabic => switch (agentType) {
        'driver' => 'سائق وصّلني 🚖',
        'courier' => 'مندوب توصيل 🛵',
        _ => 'مندوب وسائق 🛵🚖',
      };

  String get liveStatusLabel {
    if (isAdminPaused) return 'موقوف إدارياً 🚫';
    if (activeWassalniCount > 0) {
      return 'في رحلة الآن ($activeWassalniCount) 🚖';
    }
    if (activeDeliveryCount > 0 || activeOrdersCount > 0) {
      final cnt =
          activeDeliveryCount > 0 ? activeDeliveryCount : activeOrdersCount;
      return 'في مهمة توصيل ($cnt) 🛵';
    }
    if (isAvailable) return 'متفرغ — بانتظار طلب 🟢';
    return 'في فترة راحة ☕';
  }

  factory EshteriliAgentOption.fromUserDoc(
    Map<String, dynamic> d,
    String uid, {
    int? activeOrdersCount,
  }) {
    final esh = (d['activeEshteriliCount'] as num?)?.toInt() ?? 0;
    final ets = (d['activeEtsawaqliCount'] as num?)?.toInt() ?? 0;
    final was = (d['activeWassalniCount'] as num?)?.toInt() ?? 0;
    final deals = (d['activeDealsCount'] as num?)?.toInt() ?? 0;
    final totalDelivery = esh + ets + deals;
    return EshteriliAgentOption(
      uid: uid,
      name: (d['name'] as String? ?? 'مندوب').trim(),
      phone: (d['phone'] as String? ?? '').trim(),
      isAvailable: (d['isAgentAvailable'] as bool?) ??
          (d['isAvailable'] as bool?) ??
          true,
      activeOrdersCount: activeOrdersCount ?? (totalDelivery + was),
      agentType: (d['agentType'] as String? ?? 'both').trim(),
      activeWassalniCount: was,
      activeDeliveryCount: totalDelivery,
      isAdminPaused: d['isAdminPaused'] as bool? ?? false,
      vehicleInfo: (d['vehicleInfo'] as String? ?? '').trim(),
    );
  }
}

/// نموذج طلب خدمة «إشتريلي»
class EshteriliOrder {
  final String id;
  final String orderNumber; // رقم فاتورة مميز غير متكرر مثل: ESH-20261115-4891
  final String userId;
  final String userName;
  final String userPhone;
  final List<EshteriliOrderItem> items; // قائمة البنود المنظمة (فئة + بند + كمية)
  final String itemsDescription; // تفاصيل المشتريات المنسقة
  final double estimatedBudget; // الميزانية المتوقعة من العميل
  final String storeOrArea; // المكان المفضل للشراء / الوجهة
  final String deliveryAddress; // عنوان التوصيل بالقرية
  final EshteriliStatus status;
  final double itemCost; // تكلفة البضاعة الفعلية المحددة من المندوب/الأدمن
  final double serviceFee; // رسوم خدمة التطبيق (عمولة الشراء)
  final double deliveryFee; // أجرة التوصيل
  final String claimCode; // كود الاستلام السري المكون من 4 أرقام
  final String assignedAgentId;
  final String assignedAgentName;
  final String assignedAgentPhone;
  final String imageUrl; // صورة ملحقة بالطلب (روشتة، قائمة مكتوبة بخط اليد)
  final List<String> imageUrls;
  final String receiptImageUrl; // صورة فاتورة المحل الورقية المرفوعة من المندوب
  final String notes;
  final bool arrivedAtCustomer; // هل سجل المندوب وصوله لموقع العميل
  final DateTime? arrivedAt;
  final String cancellationReason; // سبب الإلغاء أو الرفض عند الوصول
  final int failedCodeAttempts; // محاولات إدخال الكود الخاطئ لحماية التسليم
  final bool financialLocked; // قفل التعديلات المالية بعد التسليم أو الإغلاق
  final DateTime createdAt;
  final DateTime? deliveredAt;

  const EshteriliOrder({
    required this.id,
    required this.orderNumber,
    required this.userId,
    required this.userName,
    required this.userPhone,
    this.items = const [],
    required this.itemsDescription,
    required this.estimatedBudget,
    required this.storeOrArea,
    required this.deliveryAddress,
    this.status = EshteriliStatus.inProgress,
    this.itemCost = 0.0,
    this.serviceFee = 0.0,
    this.deliveryFee = 0.0,
    required this.claimCode,
    this.assignedAgentId = '',
    this.assignedAgentName = '',
    this.assignedAgentPhone = '',
    this.imageUrl = '',
    this.imageUrls = const [],
    this.receiptImageUrl = '',
    this.notes = '',
    this.arrivedAtCustomer = false,
    this.arrivedAt,
    this.cancellationReason = '',
    this.failedCodeAttempts = 0,
    this.financialLocked = false,
    required this.createdAt,
    this.deliveredAt,
  });

  /// الإجمالي الحسابي النهائي المطلوب من العميل
  double get totalAmount => itemCost + serviceFee + deliveryFee;

  /// هل تم تسعير الطلب من الإدارة
  bool get isPriced => itemCost > 0 || serviceFee > 0 || deliveryFee > 0;

  factory EshteriliOrder.fromJson(Map<String, dynamic> json, String docId) {
    final rawItems = json['items'] as List<dynamic>?;
    final parsedItems = rawItems
            ?.whereType<Map>()
            .map((m) => EshteriliOrderItem.fromJson(Map<String, dynamic>.from(m)))
            .toList() ??
        const <EshteriliOrderItem>[];

    return EshteriliOrder(
      id: docId,
      orderNumber: json['orderNumber'] as String? ?? 'ESH-$docId',
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      userPhone: json['userPhone'] as String? ?? '',
      items: parsedItems,
      itemsDescription: json['itemsDescription'] as String? ?? '',
      estimatedBudget: (json['estimatedBudget'] as num?)?.toDouble() ?? 0.0,
      storeOrArea: json['storeOrArea'] as String? ?? '',
      deliveryAddress: json['deliveryAddress'] as String? ?? '',
      status: EshteriliStatusX.fromCode(json['status'] as String?),
      itemCost: (json['itemCost'] as num?)?.toDouble() ?? 0.0,
      serviceFee: (json['serviceFee'] as num?)?.toDouble() ?? 0.0,
      deliveryFee: (json['deliveryFee'] as num?)?.toDouble() ?? 0.0,
      claimCode: json['claimCode'] as String? ?? '0000',
      assignedAgentId: json['assignedAgentId'] as String? ?? '',
      assignedAgentName: json['assignedAgentName'] as String? ?? '',
      assignedAgentPhone: json['assignedAgentPhone'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      imageUrls: (json['imageUrls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      receiptImageUrl: json['receiptImageUrl'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      arrivedAtCustomer: json['arrivedAtCustomer'] as bool? ?? false,
      arrivedAt: tsToDateTime(json['arrivedAt']),
      cancellationReason: json['cancellationReason'] as String? ?? '',
      failedCodeAttempts: (json['failedCodeAttempts'] as num?)?.toInt() ?? 0,
      financialLocked: json['financialLocked'] as bool? ?? false,
      createdAt: tsToDateTime(json['createdAt']) ?? DateTime.now(),
      deliveredAt: tsToDateTime(json['deliveredAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'orderNumber': orderNumber,
      'userId': userId,
      'userName': userName,
      'userPhone': userPhone,
      'items': items.map((e) => e.toJson()).toList(),
      'itemsDescription': itemsDescription,
      'estimatedBudget': estimatedBudget,
      'storeOrArea': storeOrArea,
      'deliveryAddress': deliveryAddress,
      'status': status.code,
      'itemCost': itemCost,
      'serviceFee': serviceFee,
      'deliveryFee': deliveryFee,
      'totalAmount': totalAmount,
      'claimCode': claimCode,
      'assignedAgentId': assignedAgentId,
      'assignedAgentName': assignedAgentName,
      'assignedAgentPhone': assignedAgentPhone,
      'imageUrl': imageUrl,
      'imageUrls': imageUrls,
      'receiptImageUrl': receiptImageUrl,
      'notes': notes,
      'arrivedAtCustomer': arrivedAtCustomer,
      'arrivedAt': arrivedAt != null ? Timestamp.fromDate(arrivedAt!) : null,
      'cancellationReason': cancellationReason,
      'failedCodeAttempts': failedCodeAttempts,
      'financialLocked': financialLocked,
      'createdAt': Timestamp.fromDate(createdAt),
      'deliveredAt':
          deliveredAt != null ? Timestamp.fromDate(deliveredAt!) : null,
    };
  }

  EshteriliOrder copyWith({
    EshteriliStatus? status,
    double? itemCost,
    double? serviceFee,
    double? deliveryFee,
    String? assignedAgentId,
    String? assignedAgentName,
    String? assignedAgentPhone,
    String? imageUrl,
    List<String>? imageUrls,
    String? receiptImageUrl,
    String? notes,
    bool? arrivedAtCustomer,
    DateTime? arrivedAt,
    String? cancellationReason,
    int? failedCodeAttempts,
    bool? financialLocked,
    DateTime? deliveredAt,
  }) {
    return EshteriliOrder(
      id: id,
      orderNumber: orderNumber,
      userId: userId,
      userName: userName,
      userPhone: userPhone,
      items: items,
      itemsDescription: itemsDescription,
      estimatedBudget: estimatedBudget,
      storeOrArea: storeOrArea,
      deliveryAddress: deliveryAddress,
      status: status ?? this.status,
      itemCost: itemCost ?? this.itemCost,
      serviceFee: serviceFee ?? this.serviceFee,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      claimCode: claimCode,
      assignedAgentId: assignedAgentId ?? this.assignedAgentId,
      assignedAgentName: assignedAgentName ?? this.assignedAgentName,
      assignedAgentPhone: assignedAgentPhone ?? this.assignedAgentPhone,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      receiptImageUrl: receiptImageUrl ?? this.receiptImageUrl,
      notes: notes ?? this.notes,
      arrivedAtCustomer: arrivedAtCustomer ?? this.arrivedAtCustomer,
      arrivedAt: arrivedAt ?? this.arrivedAt,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      failedCodeAttempts: failedCodeAttempts ?? this.failedCodeAttempts,
      financialLocked: financialLocked ?? this.financialLocked,
      createdAt: createdAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
    );
  }
}
