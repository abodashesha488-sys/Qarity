import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/firebase_ts.dart';

/// قاعدة احتساب عمولة المنصة لخدمة محددة (نسبة % أو مبلغ ثابت بالجنيه)
class CommissionRule {
  final String type; // 'percent' | 'fixed'
  final double value;

  const CommissionRule({
    this.type = 'percent',
    this.value = 15.0,
  });

  bool get isPercent => type == 'percent';

  double computeCommission(double baseAmount) {
    if (baseAmount <= 0 || value <= 0) return 0.0;
    if (type == 'fixed') {
      return value.clamp(0.0, baseAmount);
    }
    return (baseAmount * (value / 100.0)).clamp(0.0, baseAmount);
  }

  String get labelArabic => type == 'fixed'
      ? '${value.toStringAsFixed(0)} ج.م ثابت'
      : '${value.toStringAsFixed(0)}%';

  factory CommissionRule.fromJson(Map<String, dynamic>? json,
      {required CommissionRule fallback}) {
    if (json == null) return fallback;
    final t = (json['type'] as String? ?? fallback.type).trim();
    return CommissionRule(
      type: t == 'fixed' ? 'fixed' : 'percent',
      value: (json['value'] as num?)?.toDouble() ?? fallback.value,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'value': value,
      };

  CommissionRule copyWith({String? type, double? value}) => CommissionRule(
        type: type ?? this.type,
        value: value ?? this.value,
      );
}

/// إعدادات عمولات المنصة لكل خدمة سريعة حسب نوعها
class PlatformCommissionConfig {
  final CommissionRule eshterili;
  final CommissionRule etsawaqli;
  final CommissionRule wassalniTuktuk;
  final CommissionRule wassalniCar;
  final CommissionRule groupDealsHome;

  const PlatformCommissionConfig({
    this.eshterili = const CommissionRule(value: 20),
    this.etsawaqli = const CommissionRule(value: 20),
    this.wassalniTuktuk = const CommissionRule(),
    this.wassalniCar = const CommissionRule(),
    this.groupDealsHome = const CommissionRule(type: 'fixed', value: 2),
  });

  factory PlatformCommissionConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PlatformCommissionConfig();
    const d = PlatformCommissionConfig();
    return PlatformCommissionConfig(
      eshterili: CommissionRule.fromJson(
        json['eshterili'] as Map<String, dynamic>?,
        fallback: d.eshterili,
      ),
      etsawaqli: CommissionRule.fromJson(
        json['etsawaqli'] as Map<String, dynamic>?,
        fallback: d.etsawaqli,
      ),
      wassalniTuktuk: CommissionRule.fromJson(
        json['wassalniTuktuk'] as Map<String, dynamic>?,
        fallback: d.wassalniTuktuk,
      ),
      wassalniCar: CommissionRule.fromJson(
        json['wassalniCar'] as Map<String, dynamic>?,
        fallback: d.wassalniCar,
      ),
      groupDealsHome: CommissionRule.fromJson(
        json['groupDealsHome'] as Map<String, dynamic>?,
        fallback: d.groupDealsHome,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'eshterili': eshterili.toJson(),
        'etsawaqli': etsawaqli.toJson(),
        'wassalniTuktuk': wassalniTuktuk.toJson(),
        'wassalniCar': wassalniCar.toJson(),
        'groupDealsHome': groupDealsHome.toJson(),
      };

  PlatformCommissionConfig copyWith({
    CommissionRule? eshterili,
    CommissionRule? etsawaqli,
    CommissionRule? wassalniTuktuk,
    CommissionRule? wassalniCar,
    CommissionRule? groupDealsHome,
  }) {
    return PlatformCommissionConfig(
      eshterili: eshterili ?? this.eshterili,
      etsawaqli: etsawaqli ?? this.etsawaqli,
      wassalniTuktuk: wassalniTuktuk ?? this.wassalniTuktuk,
      wassalniCar: wassalniCar ?? this.wassalniCar,
      groupDealsHome: groupDealsHome ?? this.groupDealsHome,
    );
  }
}

/// سجل عملية واحدة منفذة بواسطة المندوب أو السائق عبر الخدمات الأربع
class AgentLedgerEntry {
  final String id;
  final String serviceKey; // eshterili | etsawaqli | wassalni | group_deals
  final String serviceLabel;
  final String referenceNumber;
  final String customerName;
  final DateTime completedAt;
  final double cashCollected; // إجمالي ما دفعه العميل للمندوب
  final double deliveryOrFareAmount; // أجرة التوصيل/الخدمة/الرحلة الخاضعة للعمولة
  final double platformCommission; // عمولة المنصة
  final double agentNetEarnings; // صافي ربح المندوب من التوصيل/الرحلة
  final bool isCancelledOnArrival;
  final bool isSettled;

  const AgentLedgerEntry({
    required this.id,
    required this.serviceKey,
    required this.serviceLabel,
    required this.referenceNumber,
    required this.customerName,
    required this.completedAt,
    required this.cashCollected,
    required this.deliveryOrFareAmount,
    required this.platformCommission,
    required this.agentNetEarnings,
    this.isCancelledOnArrival = false,
    this.isSettled = false,
  });
}

/// سجل تسوية حساب موثقة بين الإدارة والمندوب
class AgentSettlementModel {
  final String id;
  final String agentId;
  final String agentName;
  final int totalOrdersCount;
  final double totalCashCollected;
  final double totalDeliveryFees;
  final double platformCommissionPaid;
  final double agentNetEarned;
  final DateTime settledUpTo;
  final String settledBy;
  final String notes;
  final DateTime createdAt;

  const AgentSettlementModel({
    required this.id,
    required this.agentId,
    required this.agentName,
    required this.totalOrdersCount,
    required this.totalCashCollected,
    required this.totalDeliveryFees,
    required this.platformCommissionPaid,
    required this.agentNetEarned,
    required this.settledUpTo,
    this.settledBy = '',
    this.notes = '',
    required this.createdAt,
  });

  factory AgentSettlementModel.fromJson(
      Map<String, dynamic> json, String docId) {
    return AgentSettlementModel(
      id: docId,
      agentId: json['agentId'] as String? ?? '',
      agentName: json['agentName'] as String? ?? '',
      totalOrdersCount: (json['totalOrdersCount'] as num?)?.toInt() ?? 0,
      totalCashCollected:
          (json['totalCashCollected'] as num?)?.toDouble() ?? 0.0,
      totalDeliveryFees:
          (json['totalDeliveryFees'] as num?)?.toDouble() ?? 0.0,
      platformCommissionPaid:
          (json['platformCommissionPaid'] as num?)?.toDouble() ?? 0.0,
      agentNetEarned: (json['agentNetEarned'] as num?)?.toDouble() ?? 0.0,
      settledUpTo: tsToDateTime(json['settledUpTo']) ?? DateTime.now(),
      settledBy: json['settledBy'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      createdAt: tsToDateTime(json['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'agentId': agentId,
        'agentName': agentName,
        'totalOrdersCount': totalOrdersCount,
        'totalCashCollected': totalCashCollected,
        'totalDeliveryFees': totalDeliveryFees,
        'platformCommissionPaid': platformCommissionPaid,
        'agentNetEarned': agentNetEarned,
        'settledUpTo': Timestamp.fromDate(settledUpTo),
        'settledBy': settledBy,
        'notes': notes,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}

/// ملخص حساب المندوب الشامل (يُعرض للإدارة وللمندوب نفسه بنفس الأرقام)
class AgentLedgerSummary {
  final String agentId;
  final String agentName;
  final String agentPhone;
  final bool isAvailable;
  final bool isAdminPaused;
  final int activeCount;
  final DateTime? lastSettledAt;

  final int eshteriliCount;
  final int etsawaqliCount;
  final int wassalniCount;
  final int groupDealsCount;
  final int cancelledOnArrivalCount;

  final int unsettledCount;
  final double unsettledCashCollected;
  final double unsettledDeliveryFees;
  final double unsettledPlatformCommission;
  final double unsettledAgentNet;

  final double allTimeCommission;
  final double allTimeAgentNet;

  final List<AgentLedgerEntry> entries;
  final List<AgentSettlementModel> settlements;

  const AgentLedgerSummary({
    required this.agentId,
    required this.agentName,
    required this.agentPhone,
    this.isAvailable = true,
    this.isAdminPaused = false,
    this.activeCount = 0,
    this.lastSettledAt,
    this.eshteriliCount = 0,
    this.etsawaqliCount = 0,
    this.wassalniCount = 0,
    this.groupDealsCount = 0,
    this.cancelledOnArrivalCount = 0,
    this.unsettledCount = 0,
    this.unsettledCashCollected = 0.0,
    this.unsettledDeliveryFees = 0.0,
    this.unsettledPlatformCommission = 0.0,
    this.unsettledAgentNet = 0.0,
    this.allTimeCommission = 0.0,
    this.allTimeAgentNet = 0.0,
    this.entries = const [],
    this.settlements = const [],
  });

  int get totalCompletedCount =>
      eshteriliCount + etsawaqliCount + wassalniCount + groupDealsCount;
}
