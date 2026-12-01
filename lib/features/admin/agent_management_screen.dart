import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/utils/launch_link.dart';
import '../../models/agent_accounting_model.dart';
import '../../services/agent_accounting_service.dart';
import '../../services/share_service.dart';

/// شاشة إدارة وسجلات وتسويات المناديب + إعدادات عمولة المنصة حسب نوع كل خدمة
class AgentManagementScreen extends StatefulWidget {
  const AgentManagementScreen({super.key, this.service});

  final AgentAccountingService? service;

  @override
  State<AgentManagementScreen> createState() => _AgentManagementScreenState();
}

class _AgentManagementScreenState extends State<AgentManagementScreen>
    with SingleTickerProviderStateMixin {
  late final AgentAccountingService _service =
      widget.service ?? AgentAccountingService();
  late final TabController _tabController;

  String _periodFilter = 'الكل'; // الكل | اليوم | الأسبوع | الشهر
  bool _loading = true;
  List<AgentLedgerSummary> _summaries = const [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadSummaries();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  DateTime? _sinceForFilter() {
    final now = DateTime.now();
    switch (_periodFilter) {
      case 'اليوم':
        return DateTime(now.year, now.month, now.day);
      case 'الأسبوع':
        return now.subtract(const Duration(days: 7));
      case 'الشهر':
        return DateTime(now.year, now.month);
      default:
        return null;
    }
  }

  Future<void> _loadSummaries() async {
    setState(() => _loading = true);
    final list = await _service.fetchAllAgentsSummaries(since: _sinceForFilter());
    if (!mounted) return;
    setState(() {
      _summaries = list;
      _loading = false;
    });
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: isError ? Colors.red.shade700 : const Color(0xFF16A34A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'إدارة وسجلات المناديب 📊',
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'تحديث السجلات',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadSummaries,
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            labelStyle: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
            tabs: const [
              Tab(text: 'سجلات وتسويات المناديب 🛵'),
              Tab(text: 'إعدادات عمولة المنصة ⚙️'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildAgentsTab(theme, cs),
            _buildCommissionsTab(theme, cs),
          ],
        ),
      ),
    );
  }

  Widget _buildAgentsTab(ThemeData theme, ColorScheme cs) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in const ['الكل', 'اليوم', 'الأسبوع', 'الشهر'])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      selected: _periodFilter == f,
                      label: Text(f,
                          style: const TextStyle(
                              fontFamily: 'Cairo', fontSize: 11.5)),
                      onSelected: (_) {
                        setState(() => _periodFilter = f);
                        _loadSummaries();
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _summaries.isEmpty
                  ? Center(
                      child: Text(
                        'لا يوجد مناديب مسجلون حالياً.',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadSummaries,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _summaries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) =>
                            _buildAgentCard(theme, cs, _summaries[i]),
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildAgentCard(
      ThemeData theme, ColorScheme cs, AgentLedgerSummary s) {
    final statusColor = s.isAdminPaused
        ? Colors.red
        : (s.isAvailable ? const Color(0xFF16A34A) : Colors.orange);
    final statusLabel = s.isAdminPaused
        ? 'موقوف إدارياً 🚫'
        : (s.isAvailable ? 'متفرغ ✅' : 'مشغول ⏸️');

    return Card(
      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: 0.14),
                  child: Icon(Icons.two_wheeler_rounded, color: statusColor),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.agentName,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                          color: cs.onSurface,
                        ),
                      ),
                      Text(
                        '$statusLabel · مهام نشطة الآن: ${s.activeCount}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: !s.isAdminPaused,
                  activeThumbColor: const Color(0xFF16A34A),
                  onChanged: (active) async {
                    await _service.setAgentAdminPaused(s.agentId,
                        isPaused: !active);
                    _snack(active
                        ? 'تم تفعيل استلام الطلبات لـ ${s.agentName} ✅'
                        : 'تم إيقاف ${s.agentName} إدارياً 🚫');
                    await _loadSummaries();
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _statChip('إشتريلي: ${s.eshteriliCount}', const Color(0xFF2563EB)),
                _statChip('إتسوقلي: ${s.etsawaqliCount}', const Color(0xFF16A34A)),
                _statChip('وصّلني: ${s.wassalniCount}', const Color(0xFF7C3AED)),
                _statChip('صفقة اليوم: ${s.groupDealsCount}', const Color(0xFFD97706)),
                if (s.cancelledOnArrivalCount > 0)
                  _statChip(
                      'إلغاء وصول: ${s.cancelledOnArrivalCount}', Colors.red),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _metricCol('قيد التسوية', '${s.unsettledCount} عملية', cs.onSurface),
                  _metricCol('الكاش المحصل',
                      '${s.unsettledCashCollected.toStringAsFixed(0)} ج', const Color(0xFF2563EB)),
                  _metricCol('صافي المندوب',
                      '${s.unsettledAgentNet.toStringAsFixed(0)} ج', const Color(0xFF16A34A)),
                  _metricCol('عمولة المنصة',
                      '${s.unsettledPlatformCommission.toStringAsFixed(0)} ج', const Color(0xFFEA580C)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (s.agentPhone.isNotEmpty)
                  IconButton(
                    tooltip: 'اتصال بالمندوب',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.call_rounded,
                        size: 20, color: Color(0xFF16A34A)),
                    onPressed: () => launchContactUrl(
                      Uri(scheme: 'tel', path: s.agentPhone).toString(),
                      unavailable: 'لا يمكن الاتصال على هذا الجهاز.',
                      failed: 'تعذّر بدء المكالمة.',
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _showAgentDetailsSheet(s),
                  icon: const Icon(Icons.receipt_long_rounded, size: 16),
                  label: const Text('سجل العمليات',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                ),
                OutlinedButton.icon(
                  onPressed: () => _shareAgentStatement(s),
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: const Text('كشف الحساب',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                ),
                if (s.unsettledCount > 0)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _confirmSettlement(s),
                    icon: const Icon(Icons.check_circle_rounded, size: 16),
                    label: const Text('تقفيل وتسوية ✅',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _metricCol(String label, String val, Color color) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(
                fontFamily: 'Cairo', fontSize: 10, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(val,
            style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: color)),
      ],
    );
  }

  Future<void> _confirmSettlement(AgentLedgerSummary s) async {
    final notesCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تسوية وتقفيل حساب ${s.agentName}',
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('عدد العمليات غير المسواة: ${s.unsettledCount}',
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5)),
            Text(
              'عمولة المنصة المطلوب استلامها: ${s.unsettledPlatformCommission.toStringAsFixed(0)} ج.م',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
                color: Color(0xFFEA580C),
              ),
            ),
            Text(
              'صافي أرباح المندوب: ${s.unsettledAgentNet.toStringAsFixed(0)} ج.م',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
                color: Color(0xFF16A34A),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(
                labelText: 'ملاحظات التسوية (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الاستلام والتقفيل ✅'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.recordSettlement(
        summary: s,
        adminUid: FirebaseAuth.instance.currentUser?.uid ?? 'admin',
        notes: notesCtrl.text.trim(),
      );
      _snack('تم تقفيل حساب ${s.agentName} وتسجيل التسوية بنجاح ✅');
      await _loadSummaries();
    }
  }

  void _shareAgentStatement(AgentLedgerSummary s) {
    final buf = StringBuffer()
      ..writeln('📋 كشف حساب المندوب: ${s.agentName}')
      ..writeln('──────────────────────────')
      ..writeln('• إشتريلي: ${s.eshteriliCount} | إتسوقلي: ${s.etsawaqliCount}')
      ..writeln('• وصّلني: ${s.wassalniCount} | صفقة اليوم: ${s.groupDealsCount}')
      ..writeln('──────────────────────────')
      ..writeln('• عمليات قيد التسوية: ${s.unsettledCount}')
      ..writeln(
          '• إجمالي الكاش المحصل: ${s.unsettledCashCollected.toStringAsFixed(0)} ج.م')
      ..writeln(
          '• صافي ربح المندوب: ${s.unsettledAgentNet.toStringAsFixed(0)} ج.م')
      ..writeln(
          '• عمولة المنصة المستحقة: ${s.unsettledPlatformCommission.toStringAsFixed(0)} ج.م');
    ShareService.shareText(
      title: 'كشف حساب ${s.agentName}',
      body: buf.toString(),
    );
  }

  void _showAgentDetailsSheet(AgentLedgerSummary s) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'سجل أعمال ${s.agentName} (${s.entries.length})',
                        style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w900,
                            fontSize: 15),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: s.entries.isEmpty
                    ? const Center(
                        child: Text('لا توجد عمليات مكتملة مسجلة بعد',
                            style: TextStyle(fontFamily: 'Cairo')),
                      )
                    : ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(14),
                        itemCount: s.entries.length,
                        separatorBuilder: (_, __) => const Divider(height: 12),
                        itemBuilder: (_, idx) {
                          final e = s.entries[idx];
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${e.serviceLabel} · ${e.referenceNumber}',
                              style: const TextStyle(
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5),
                            ),
                            subtitle: Text(
                              'العميل: ${e.customerName} · الأجرة: ${e.deliveryOrFareAmount.toStringAsFixed(0)} ج · العمولة: ${e.platformCommission.toStringAsFixed(1)} ج · صافي المندوب: ${e.agentNetEarnings.toStringAsFixed(1)} ج',
                              style: const TextStyle(
                                  fontFamily: 'Cairo', fontSize: 11),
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
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommissionsTab(ThemeData theme, ColorScheme cs) {
    return StreamBuilder<PlatformCommissionConfig>(
      stream: _service.watchCommissions(),
      builder: (context, snap) {
        final cfg = snap.data ?? const PlatformCommissionConfig();
        return _CommissionsEditor(
          initial: cfg,
          onSave: (updated) async {
            await _service.saveCommissions(updated);
            _snack('تم حفظ قواعد عمولة المنصة بنجاح ✅');
            await _loadSummaries();
          },
        );
      },
    );
  }
}

class _CommissionsEditor extends StatefulWidget {
  const _CommissionsEditor({required this.initial, required this.onSave});

  final PlatformCommissionConfig initial;
  final Future<void> Function(PlatformCommissionConfig updated) onSave;

  @override
  State<_CommissionsEditor> createState() => _CommissionsEditorState();
}

class _CommissionsEditorState extends State<_CommissionsEditor> {
  late CommissionRule _esh = widget.initial.eshterili;
  late CommissionRule _ets = widget.initial.etsawaqli;
  late CommissionRule _wasTuk = widget.initial.wassalniTuktuk;
  late CommissionRule _wasCar = widget.initial.wassalniCar;
  late CommissionRule _deals = widget.initial.groupDealsHome;
  bool _saving = false;

  @override
  void didUpdateWidget(covariant _CommissionsEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial) {
      _esh = widget.initial.eshterili;
      _ets = widget.initial.etsawaqli;
      _wasTuk = widget.initial.wassalniTuktuk;
      _wasCar = widget.initial.wassalniCar;
      _deals = widget.initial.groupDealsHome;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _ruleTile(
          title: 'خدمة إشتريلي 🛒 (على رسوم الخدمة والتوصيل)',
          rule: _esh,
          onChanged: (r) => setState(() => _esh = r),
        ),
        _ruleTile(
          title: 'خدمة إتسوقلي 🧺 (على رسوم التسوق والتوصيل)',
          rule: _ets,
          onChanged: (r) => setState(() => _ets = r),
        ),
        _ruleTile(
          title: 'وصّلني — توك توك 🛺 (على الأجرة المتفق عليها)',
          rule: _wasTuk,
          onChanged: (r) => setState(() => _wasTuk = r),
        ),
        _ruleTile(
          title: 'وصّلني — سيارة خاصة 🚗 (على الأجرة المتفق عليها)',
          rule: _wasCar,
          onChanged: (r) => setState(() => _wasCar = r),
        ),
        _ruleTile(
          title: 'صفقة اليوم 🔥 (على رسوم التوصيل المنزلي)',
          rule: _deals,
          onChanged: (r) => setState(() => _deals = r),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              foregroundColor: Colors.white,
            ),
            onPressed: _saving
                ? null
                : () async {
                    setState(() => _saving = true);
                    await widget.onSave(PlatformCommissionConfig(
                      eshterili: _esh,
                      etsawaqli: _ets,
                      wassalniTuktuk: _wasTuk,
                      wassalniCar: _wasCar,
                      groupDealsHome: _deals,
                    ));
                    if (mounted) setState(() => _saving = false);
                  },
            icon: const Icon(Icons.save_rounded),
            label: const Text('حفظ إعدادات عمولات المنصة 💾',
                style: TextStyle(
                    fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _ruleTile({
    required String title,
    required CommissionRule rule,
    required ValueChanged<CommissionRule> onChanged,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w800,
                    fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('نسبة %',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                  selected: rule.isPercent,
                  onSelected: (_) =>
                      onChanged(rule.copyWith(type: 'percent')),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('مبلغ ثابت (ج.م)',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                  selected: !rule.isPercent,
                  onSelected: (_) => onChanged(rule.copyWith(type: 'fixed')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: ValueKey('$title-${rule.type}-${rule.value}'),
                    initialValue: rule.value.toStringAsFixed(0),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      isDense: true,
                      suffixText: rule.isPercent ? '%' : 'ج.م',
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (v) {
                      final val = double.tryParse(v.trim()) ?? 0.0;
                      onChanged(rule.copyWith(value: val));
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
