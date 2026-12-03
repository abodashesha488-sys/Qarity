import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/utils/contact_links.dart';
import '../core/utils/launch_link.dart';
import '../models/agent_accounting_model.dart';
import '../models/eshterili_model.dart';
import '../models/etsawaqli_model.dart';
import '../models/group_deal_model.dart';
import '../models/wassalni_model.dart';
import '../services/agent_accounting_service.dart';
import '../services/eshterili_service.dart';
import '../services/etsawaqli_service.dart';
import '../services/group_deal_service.dart';
import '../services/wassalni_service.dart';

/// لوحة المندوب والسائق الموحدة لخدمات (إشتريلي - إتسوقلي - وصّلني - صفقة اليوم)
/// مصممة بتباين ألوان مريح للعين في الوضعين الفاتح والداكن دون تداخل نصوص.
class DeliveryAgentDashboard extends StatefulWidget {
  const DeliveryAgentDashboard({super.key});

  @override
  State<DeliveryAgentDashboard> createState() => _DeliveryAgentDashboardState();
}

class _DeliveryAgentDashboardState extends State<DeliveryAgentDashboard>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _universalCodeCtrl = TextEditingController();

  final EshteriliService _eshteriliService = EshteriliService();
  final EtsawaqliService _etsawaqliService = EtsawaqliService();
  final WassalniService _wassalniService = WassalniService();
  final GroupDealService _dealService = GroupDealService();
  final AgentAccountingService _accountingService = AgentAccountingService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isSearchingCode = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _universalCodeCtrl.dispose();
    super.dispose();
  }

  String get _uid => _auth.currentUser?.uid ?? '';

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor:
            isError ? Colors.red.shade700 : const Color(0xFF16A34A),
      ),
    );
  }

  Future<void> _verifyUniversalCode() async {
    final code = _universalCodeCtrl.text.trim();
    if (code.length != 4) {
      _snack('يرجى إدخال كود الاستلام المكون من 4 أرقام', isError: true);
      return;
    }

    setState(() => _isSearchingCode = true);
    final agentUid = _uid.isNotEmpty ? _uid : 'delivery_agent';
    final db = FirebaseFirestore.instance;

    try {
      // 1. البحث في إشتريلي
      final esh = await db
          .collection('eshterili_orders')
          .where('claimCode', isEqualTo: code)
          .limit(1)
          .get();
      if (esh.docs.isNotEmpty) {
        final order =
            EshteriliOrder.fromJson(esh.docs.first.data(), esh.docs.first.id);
        final ok = await _eshteriliService.verifyAndDeliverOrder(
          orderId: order.id,
          inputCode: code,
          agentUid: agentUid,
        );
        if (mounted) {
          setState(() => _isSearchingCode = false);
          if (ok) {
            _universalCodeCtrl.clear();
            _snack('تم تسليم طلب إشتريلي ${order.orderNumber} بنجاح ✅');
          } else {
            _snack('تعذر تسليم الطلب — تأكد من حالة الطلب أو عدد المحاولات',
                isError: true);
          }
        }
        return;
      }

      // 2. البحث في إتسوقلي
      final ets = await db
          .collection('etsawaqli_orders')
          .where('claimCode', isEqualTo: code)
          .limit(1)
          .get();
      if (ets.docs.isNotEmpty) {
        final order =
            EtsawaqliOrder.fromJson(ets.docs.first.data(), ets.docs.first.id);
        final ok = await _etsawaqliService.verifyAndDeliverOrder(
          orderId: order.id,
          inputCode: code,
          shopperUid: agentUid,
        );
        if (mounted) {
          setState(() => _isSearchingCode = false);
          if (ok) {
            _universalCodeCtrl.clear();
            _snack('تم تسليم فاتورة إتسوقلي ${order.invoiceNumber} بنجاح ✅');
          } else {
            _snack('تعذر تسليم الفاتورة — تأكد من حالة الطلب', isError: true);
          }
        }
        return;
      }

      // 3. البحث في وصّلني
      final was = await db
          .collection('wassalni_rides')
          .where('claimCode', isEqualTo: code)
          .limit(1)
          .get();
      if (was.docs.isNotEmpty) {
        final ride =
            WassalniRide.fromJson(was.docs.first.data(), was.docs.first.id);
        final ok = await _wassalniService.verifyAndCompleteRide(
          rideId: ride.id,
          inputCode: code,
          driverUid: agentUid,
        );
        if (mounted) {
          setState(() => _isSearchingCode = false);
          if (ok) {
            _universalCodeCtrl.clear();
            _snack('تم تأكيد إتمام رحلة وصّلني ${ride.rideNumber} بنجاح ✅');
          } else {
            _snack('تعذر إتمام الرحلة — تأكد من الحالة', isError: true);
          }
        }
        return;
      }

      // 4. البحث في صفقة اليوم (deal_participants)
      final dealPart = await db
          .collection('deal_participants')
          .where('claimCode', isEqualTo: code)
          .limit(1)
          .get();
      if (dealPart.docs.isNotEmpty) {
        final p = DealParticipantModel.fromJson(
            dealPart.docs.first.data(), dealPart.docs.first.id);
        final res = await _dealService.verifyAndDeliverByCode(
          dealId: p.dealId,
          participantId: p.id,
          inputCode: code,
          deliveryAgentUid: agentUid,
        );
        if (mounted) {
          setState(() => _isSearchingCode = false);
          if (res.isSuccess) {
            _universalCodeCtrl.clear();
            _snack(res.message);
          } else {
            _snack(res.message, isError: true);
          }
        }
        return;
      }

      if (mounted) {
        setState(() => _isSearchingCode = false);
        _snack('لم يتم العثور على أي طلب أو رحلة بهذا الكود ($code)',
            isError: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSearchingCode = false);
        _snack('حدث خطأ أثناء التحقق: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cs = theme.colorScheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor:
            isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        appBar: AppBar(
          elevation: 0,
          backgroundColor:
              isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          title: const Text(
            'لوحة المندوب والسائق 🛵',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: Colors.white,
            ),
          ),
          actions: [
            if (_uid.isNotEmpty) _buildAvailabilityToggle(),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: const Color(0xFF38BDF8),
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            labelStyle: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
            unselectedLabelStyle: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
            tabs: const [
              Tab(text: 'إشتريلي 🛒'),
              Tab(text: 'إتسوقلي 🧺'),
              Tab(text: 'وصّلني 🚖'),
              Tab(text: 'صفقة اليوم 🔥'),
              Tab(text: 'حسابي وسجلي 💰'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_uid.isNotEmpty) _buildLiveAgentStatusBanner(cs, isDark),
            // شريط التحقق السريع من كود الاستلام
            Container(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.6),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _universalCodeCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 6,
                        color: cs.onSurface,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        isDense: true,
                        hintText: 'كود التسليم (4 أرقام)',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          letterSpacing: 0,
                          color: cs.onSurfaceVariant,
                          fontFamily: 'Cairo',
                        ),
                        prefixIcon: Icon(Icons.vpn_key_rounded,
                            color: cs.primary, size: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: _isSearchingCode ? null : _verifyUniversalCode,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isSearchingCode
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.verified_rounded, size: 18),
                      label: const Text(
                        'تأكيد',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildEshteriliTab(theme),
                  _buildEtsawaqliTab(theme),
                  _buildWassalniTab(theme),
                  _buildGroupDealsTab(theme),
                  _buildMyLedgerTab(theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveAgentStatusBanner(ColorScheme cs, bool isDark) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream:
          FirebaseFirestore.instance.collection('users').doc(_uid).snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data() ?? const <String, dynamic>{};
        final available = (data['isAgentAvailable'] as bool?) ?? true;
        final isPaused = (data['isAdminPaused'] as bool?) ?? false;
        final activeEsh = (data['activeEshteriliCount'] as num?)?.toInt() ?? 0;
        final activeEts = (data['activeEtsawaqliCount'] as num?)?.toInt() ?? 0;
        final activeWas = (data['activeWassalniCount'] as num?)?.toInt() ?? 0;
        final activeDeals = (data['activeDealsCount'] as num?)?.toInt() ?? 0;
        final activeTotal = activeEsh + activeEts + activeWas + activeDeals;

        Color bannerColor;
        IconData icon;
        String title;
        String subtitle;

        if (isPaused) {
          bannerColor = Colors.red.shade700;
          icon = Icons.block_rounded;
          title = 'الحساب موقوف مؤقتاً من الإدارة';
          subtitle = 'تواصل مع الإدارة لإعادة تفعيل استقبال المهام.';
        } else if (activeWas > 0) {
          bannerColor = const Color(0xFF7C3AED);
          icon = Icons.local_taxi_rounded;
          title = 'أنت في رحلة وصّلني حالياً 🚖 ($activeTotal نشط)';
          subtitle =
              'مقفول تلقائياً عن التفرغ حتى إتمام أو إلغاء المهمة الحالية.';
        } else if (activeTotal > 0) {
          bannerColor = const Color(0xFFEA580C);
          icon = Icons.delivery_dining_rounded;
          title = 'أنت في مهمة توصيل حالياً 🛵 ($activeTotal نشط)';
          subtitle =
              'لا يمكنك التحويل إلى «متفرغ» أو «راحة» قبل إنهاء المهمة الجارية.';
        } else if (available) {
          bannerColor = const Color(0xFF16A34A);
          icon = Icons.check_circle_rounded;
          title = 'متفرغ — في انتظار طلب أو رحلة جديدة 🟢';
          subtitle = 'حسابك ظاهر للإدارة كمتاح للتكليف الفوري.';
        } else {
          bannerColor = Colors.blueGrey;
          icon = Icons.coffee_rounded;
          title = 'في فترة راحة / غير متاح مؤقتاً ☕';
          subtitle = 'فعّل «متفرغ» من الأعلى عندما تكون جاهزاً للعمل.';
        }

        return Container(
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bannerColor.withValues(alpha: isDark ? 0.22 : 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: bannerColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Icon(icon, color: bannerColor, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                        color: bannerColor,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvailabilityToggle() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream:
          FirebaseFirestore.instance.collection('users').doc(_uid).snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data() ?? const <String, dynamic>{};
        final available = (data['isAgentAvailable'] as bool?) ?? true;
        final activeTotal =
            ((data['activeEshteriliCount'] as num?)?.toInt() ?? 0) +
                ((data['activeEtsawaqliCount'] as num?)?.toInt() ?? 0) +
                ((data['activeWassalniCount'] as num?)?.toInt() ?? 0) +
                ((data['activeDealsCount'] as num?)?.toInt() ?? 0);
        final isBusy = activeTotal > 0;

        return Padding(
          padding: const EdgeInsets.only(left: 10),
          child: FilterChip(
            selected: isBusy ? false : available,
            backgroundColor: isBusy ? Colors.orange.shade800 : Colors.white12,
            selectedColor: const Color(0xFF16A34A),
            checkmarkColor: Colors.white,
            label: Text(
              isBusy
                  ? 'في مهمة ($activeTotal) 🔒'
                  : (available ? 'متفرغ ✅' : 'في راحة ☕'),
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
            onSelected: (v) async {
              if (isBusy) {
                _snack(
                  'لا يمكنك تغيير حالتك إلى متفرغ أو راحة أثناء وجود $activeTotal مهمة/رحلة جارية — أتممها أولاً',
                  isError: true,
                );
                return;
              }
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(_uid)
                  .set({'isAgentAvailable': v}, SetOptions(merge: true));
            },
          ),
        );
      },
    );
  }

  // ───────────────────────── 1. إشتريلي ─────────────────────────
  Widget _buildEshteriliTab(ThemeData theme) {
    return StreamBuilder<List<EshteriliOrder>>(
      stream: _eshteriliService.watchAllOrders(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final orders = (snap.data ?? [])
            .where((o) =>
                !o.status.isTerminal &&
                (o.assignedAgentId.isEmpty || o.assignedAgentId == _uid))
            .toList();

        if (orders.isEmpty) {
          return _emptyBox('لا توجد مهام إشتريلي نشطة حالياً 🛒', theme);
        }

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: orders.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (ctx, i) {
            final o = orders[i];
            const accent = Color(0xFF2563EB);
            return _TaskCard(
              theme: theme,
              accentColor: accent,
              statusText: o.status.labelArabic,
              codeText: o.orderNumber,
              title:
                  '${o.storeOrArea.isNotEmpty ? o.storeOrArea : 'إشتريلي'} · ${o.userName}',
              details: [
                'الطلبات: ${o.itemsDescription}',
                'العنوان: ${o.deliveryAddress}',
                if (o.totalAmount > 0)
                  'الإجمالي المطلوب تحصيله: ${o.totalAmount.toStringAsFixed(0)} ج.م',
              ],
              customerPhone: o.userPhone,
              actions: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _promptCodeDialog(
                    title: 'تأكيد تسليم إشتريلي ${o.orderNumber}',
                    onSubmit: (c) => _eshteriliService.verifyAndDeliverOrder(
                      orderId: o.id,
                      inputCode: c,
                      agentUid: _uid.isNotEmpty ? _uid : 'agent',
                    ),
                  ),
                  icon: const Icon(Icons.vpn_key_rounded, size: 16),
                  label: const Text('تسليم بالكود',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange.shade700,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _promptCancelOnArrival(
                    title: 'إلغاء عند الوصول (${o.orderNumber})',
                    defaultFee: o.deliveryFee > 0 ? o.deliveryFee : 15.0,
                    onConfirm: (reason, fee) =>
                        _eshteriliService.markCancelledOnArrival(
                      orderId: o.id,
                      reason: reason,
                      deliveryCompensationFee: fee,
                    ),
                  ),
                  child: const Text('إلغاء عند الوصول ⚠️',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ───────────────────────── 2. إتسوقلي ─────────────────────────
  Widget _buildEtsawaqliTab(ThemeData theme) {
    return StreamBuilder<List<EtsawaqliOrder>>(
      stream: _etsawaqliService.watchAllOrders(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final orders = (snap.data ?? [])
            .where((o) =>
                o.status != 'completed' &&
                o.status != 'cancelled' &&
                o.status != 'cancelled_on_arrival' &&
                (o.assignedAgentId.isEmpty || o.assignedAgentId == _uid))
            .toList();

        if (orders.isEmpty) {
          return _emptyBox('لا توجد فواتير إتسوقلي نشطة حالياً 🧺', theme);
        }

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: orders.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (ctx, i) {
            final o = orders[i];
            const accent = Color(0xFF16A34A);
            final statusLabel = switch (o.status) {
              'shopping' => 'جاري التسوق 🛒',
              'delivering' => 'في طريق التوصيل 🛵',
              'cancel_requested' => 'طلب إلغاء ⏳',
              _ => 'قيد الانتظار 🕒',
            };
            return _TaskCard(
              theme: theme,
              accentColor: accent,
              statusText: statusLabel,
              codeText: o.invoiceNumber,
              title: '${o.marketName} · ${o.userName}',
              details: [
                'الأصناف (${o.items.length}): ${o.items.map((e) => e.productName).join('، ')}',
                'العنوان: ${o.deliveryAddress}',
                if (o.totalAmount > 0)
                  'الإجمالي المطلوب تحصيله: ${o.totalAmount.toStringAsFixed(0)} ج.م',
              ],
              customerPhone: o.userPhone,
              actions: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _promptCodeDialog(
                    title: 'تأكيد تسليم إتسوقلي ${o.invoiceNumber}',
                    onSubmit: (c) => _etsawaqliService.verifyAndDeliverOrder(
                      orderId: o.id,
                      inputCode: c,
                      shopperUid: _uid.isNotEmpty ? _uid : 'shopper',
                    ),
                  ),
                  icon: const Icon(Icons.vpn_key_rounded, size: 16),
                  label: const Text('تسليم بالكود',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange.shade700,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _promptCancelOnArrival(
                    title: 'إلغاء عند الوصول (${o.invoiceNumber})',
                    defaultFee: o.deliveryFee > 0 ? o.deliveryFee : 15.0,
                    onConfirm: (reason, fee) =>
                        _etsawaqliService.markCancelledOnArrival(
                      orderId: o.id,
                      reason: reason,
                      deliveryCompensationFee: fee,
                    ),
                  ),
                  child: const Text('إلغاء عند الوصول ⚠️',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ───────────────────────── 3. وصّلني ─────────────────────────
  Widget _buildWassalniTab(ThemeData theme) {
    return StreamBuilder<List<WassalniRide>>(
      stream: _wassalniService.watchAllRides(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rides = (snap.data ?? [])
            .where((r) =>
                !r.status.isTerminal &&
                (r.driverId.isEmpty || r.driverId == _uid))
            .toList();

        if (rides.isEmpty) {
          return _emptyBox('لا توجد رحلات وصّلني نشطة حالياً 🚖', theme);
        }

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: rides.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (ctx, i) {
            final r = rides[i];
            const accent = Color(0xFF7C3AED);
            return _TaskCard(
              theme: theme,
              accentColor: accent,
              statusText: r.status.labelArabic,
              codeText: r.rideNumber,
              title:
                  '${r.vehicleType.labelArabic} · ${r.tripTypeLabel} · ${r.userName}',
              details: [
                'المسار: ${r.pickupLocation} ← ${r.dropoffLocation}',
                if (r.tripPurpose.isNotEmpty) 'الغرض: ${r.tripPurpose}',
                'الموعد: ${r.scheduledTimeText} · الركاب: ${r.passengersCount}',
                if (r.effectiveFare > 0)
                  'الأجرة المتفق عليها: ${r.effectiveFare.toStringAsFixed(0)} ج.م',
              ],
              customerPhone: r.userPhone,
              actions: [
                if (r.isBeforeScheduledStart())
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      '⏳ موعدها لم يحن بعد (${r.scheduledTimeText}) — متاح الإلغاء فقط حتى حلول الموعد',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                if (r.status == WassalniStatus.accepted && !r.arrivedAtPickup)
                  OutlinedButton(
                    onPressed: () => _wassalniService.markArrivedAtPickup(r.id),
                    child: const Text('وصلت للعميل 📍',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                  ),
                if (r.status == WassalniStatus.accepted ||
                    r.status == WassalniStatus.arrived)
                  OutlinedButton(
                    onPressed: () => _wassalniService.updateStatus(
                        r.id, WassalniStatus.onTrip),
                    child: const Text('بدء التحرك 🛣️',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                  ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: r.isBeforeScheduledStart()
                      ? null
                      : () => _promptCodeDialog(
                            title: 'تأكيد وصول رحلة ${r.rideNumber}',
                            onSubmit: (c) =>
                                _wassalniService.verifyAndCompleteRide(
                              rideId: r.id,
                              inputCode: c,
                              driverUid: _uid.isNotEmpty ? _uid : 'driver',
                            ),
                          ),
                  icon: const Icon(Icons.vpn_key_rounded, size: 16),
                  label: Text(
                      r.isBeforeScheduledStart()
                          ? 'بانتظار الموعد ⏳'
                          : 'إتمام بالكود',
                      style:
                          const TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange.shade700,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _promptCancelOnArrival(
                    title: 'إلغاء عند الوصول (${r.rideNumber})',
                    defaultFee: r.effectiveFare > 0 ? r.effectiveFare : 10.0,
                    onConfirm: (reason, fee) =>
                        _wassalniService.markCancelledOnArrival(
                      rideId: r.id,
                      reason: reason,
                      arrivalCompensationFare: fee,
                    ),
                  ),
                  child: const Text('إلغاء عند الوصول ⚠️',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ───────────────────────── 4. صفقة اليوم (توصيل منزلي) ─────────────────────────
  Widget _buildGroupDealsTab(ThemeData theme) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('deal_participants')
          .where('deliveryOption', isEqualTo: 'home')
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final participants = (snap.data?.docs ?? [])
            .map((d) => DealParticipantModel.fromJson(d.data(), d.id))
            .where((p) =>
                !p.isTerminal && (p.agentId.isEmpty || p.agentId == _uid))
            .toList();

        if (participants.isEmpty) {
          return _emptyBox(
              'لا توجد حصص توصيل منزلي لصفقة اليوم حالياً 🔥', theme);
        }

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: participants.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (ctx, i) {
            final p = participants[i];
            const accent = Color(0xFFD97706);
            return _TaskCard(
              theme: theme,
              accentColor: accent,
              statusText: p.statusLabelArabic,
              codeText: '${p.quantity} حصة',
              title: p.userName,
              details: [
                'عنوان التوصيل: ${p.deliveryAddress.isEmpty ? 'غير محدد' : p.deliveryAddress}',
                if (p.deliveryFee > 0)
                  'رسوم التوصيل: ${p.deliveryFee.toStringAsFixed(0)} ج.م',
              ],
              customerPhone: p.userPhone,
              actions: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _promptCodeDialog(
                    title: 'تأكيد تسليم حصة ${p.userName}',
                    onSubmit: (c) async {
                      final res = await _dealService.verifyAndDeliverByCode(
                        dealId: p.dealId,
                        participantId: p.id,
                        inputCode: c,
                        deliveryAgentUid: _uid.isNotEmpty ? _uid : 'agent',
                      );
                      return res.isSuccess;
                    },
                  ),
                  icon: const Icon(Icons.vpn_key_rounded, size: 16),
                  label: const Text('تسليم بالكود',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange.shade700,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _promptCancelOnArrival(
                    title: 'إلغاء حجز ${p.userName} عند الوصول',
                    defaultFee: p.deliveryFee > 0 ? p.deliveryFee : 10.0,
                    onConfirm: (reason, fee) =>
                        _dealService.markCancelledOnArrival(
                      dealId: p.dealId,
                      participantId: p.id,
                      reason: reason,
                      deliveryCompensationFee: fee,
                    ),
                  ),
                  child: const Text('إلغاء عند الوصول ⚠️',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ───────────────────────── 5. حسابي وسجلي (للمراجعة والشفافية) ─────────────────────────
  Widget _buildMyLedgerTab(ThemeData theme) {
    final cs = theme.colorScheme;
    if (_uid.isEmpty) {
      return _emptyBox('يرجى تسجيل الدخول لعرض حسابك وسجلك', theme);
    }

    return FutureBuilder<AgentLedgerSummary>(
      future: _accountingService.fetchAgentLedger(_uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final s = snap.data;
        if (s == null) {
          return _emptyBox('تعذر تحميل السجل المالي حالياً', theme);
        }

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // بطاقة ملخص الحساب الحالي غير المسوى
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: const Color(0xFF0F766E).withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_rounded,
                            color: Color(0xFF0F766E)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'ملخص حسابك الحالي مع المنصة',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'تحديث',
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          onPressed: () => setState(() {}),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _ledgerMetric('قيد التسوية',
                            '${s.unsettledCount} عملية', cs.onSurface),
                        _ledgerMetric(
                            'صافي أرباحك',
                            '${s.unsettledAgentNet.toStringAsFixed(0)} ج',
                            const Color(0xFF16A34A)),
                        _ledgerMetric(
                            'عمولة المنصة',
                            '${s.unsettledPlatformCommission.toStringAsFixed(0)} ج',
                            const Color(0xFFEA580C)),
                      ],
                    ),
                    const Divider(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _miniBadge('إشتريلي: ${s.eshteriliCount}',
                            const Color(0xFF2563EB)),
                        _miniBadge('إتسوقلي: ${s.etsawaqliCount}',
                            const Color(0xFF16A34A)),
                        _miniBadge('وصّلني: ${s.wassalniCount}',
                            const Color(0xFF7C3AED)),
                        _miniBadge('صفقة اليوم: ${s.groupDealsCount}',
                            const Color(0xFFD97706)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'سجل العمليات المنفذة (${s.entries.length})',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              if (s.entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'لا توجد عمليات مكتملة مسجلة في حسابك بعد.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                for (final e in s.entries)
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    color: cs.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                          color: cs.outlineVariant.withValues(alpha: 0.45)),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(
                        '${e.serviceLabel} · ${e.referenceNumber}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: cs.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        'العميل: ${e.customerName} · الأجرة: ${e.deliveryOrFareAmount.toStringAsFixed(0)} ج · عمولة المنصة: ${e.platformCommission.toStringAsFixed(1)} ج · صافيك: ${e.agentNetEarnings.toStringAsFixed(1)} ج',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: (e.isSettled
                                  ? const Color(0xFF16A34A)
                                  : Colors.orange)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          e.isSettled ? 'مُسوّى ✅' : 'قيد الحساب ⏳',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: e.isSettled
                                ? const Color(0xFF16A34A)
                                : Colors.orange.shade800,
                          ),
                        ),
                      ),
                    ),
                  ),
              if (s.settlements.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'التسويات السابقة (${s.settlements.length})',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                for (final st in s.settlements)
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    color: cs.surface,
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.verified_rounded,
                          color: Color(0xFF16A34A)),
                      title: Text(
                        'تسوية ${st.totalOrdersCount} عملية · عمولة مسددة: ${st.platformCommissionPaid.toStringAsFixed(0)} ج.م',
                        style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.bold,
                            fontSize: 12),
                      ),
                      subtitle: Text(
                        'صافي أرباحك: ${st.agentNetEarned.toStringAsFixed(0)} ج.م${st.notes.isNotEmpty ? ' · ${st.notes}' : ''}',
                        style:
                            const TextStyle(fontFamily: 'Cairo', fontSize: 11),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _ledgerMetric(String label, String val, Color color) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(
                fontFamily: 'Cairo', fontSize: 10.5, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(val,
            style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: color)),
      ],
    );
  }

  Widget _miniBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _emptyBox(String text, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Future<void> _promptCodeDialog({
    required String title,
    required Future<bool> Function(String code) onSubmit,
  }) async {
    final codeCtrl = TextEditingController();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(title,
              style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  fontWeight: FontWeight.bold)),
          content: TextField(
            controller: codeCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 8),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final ok = await onSubmit(codeCtrl.text.trim());
                if (ok && ctx.mounted) {
                  Navigator.pop(ctx);
                  _snack('تم التأكيد بنجاح ✅');
                } else {
                  setDlgState(() => errorText = 'الكود غير صحيح!');
                }
              },
              child: const Text('تأكيد', style: TextStyle(fontFamily: 'Cairo')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _promptCancelOnArrival({
    required String title,
    required double defaultFee,
    required Future<void> Function(String reason, double fee) onConfirm,
  }) async {
    final reasonCtrl = TextEditingController(text: 'العميل ألغى عند الوصول');
    final feeCtrl = TextEditingController(text: defaultFee.toStringAsFixed(0));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title,
            style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'سبب الإلغاء *',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: feeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'رسوم التوصيل / التعويض (ج.م)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تراجع')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('توثيق وحفظ'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await onConfirm(
        reasonCtrl.text.trim().isEmpty
            ? 'إلغاء عند الوصول'
            : reasonCtrl.text.trim(),
        double.tryParse(feeCtrl.text.trim()) ?? defaultFee,
      );
      _snack('تم توثيق الإلغاء وحفظ رسوم المشوار');
    }
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.theme,
    required this.accentColor,
    required this.statusText,
    required this.codeText,
    required this.title,
    required this.details,
    required this.customerPhone,
    required this.actions,
  });

  final ThemeData theme;
  final Color accentColor;
  final String statusText;
  final String codeText;
  final String title;
  final List<String> details;
  final String customerPhone;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final cs = theme.colorScheme;
    return Card(
      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  codeText,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            for (final line in details)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  line,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    height: 1.4,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (customerPhone.isNotEmpty) ...[
                  IconButton(
                    tooltip: 'اتصال بالعميل',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => launchContactUrl(
                      Uri(scheme: 'tel', path: customerPhone).toString(),
                      unavailable: 'لا يمكن الاتصال على هذا الجهاز.',
                      failed: 'تعذّر بدء المكالمة.',
                    ),
                    icon: const Icon(Icons.call_rounded,
                        size: 20, color: Color(0xFF16A34A)),
                  ),
                  IconButton(
                    tooltip: 'واتساب العميل',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      final wa = egyptianWhatsAppUrl(customerPhone);
                      if (wa != null) {
                        launchContactUrl(
                          wa,
                          unavailable: 'واتساب غير متاح.',
                          failed: 'تعذّر فتح واتساب.',
                        );
                      }
                    },
                    icon: const Icon(Icons.chat_rounded,
                        size: 20, color: Color(0xFF128C7E)),
                  ),
                ],
                ...actions,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
