import 'package:flutter/material.dart';

import '../models/eshterili_model.dart';

/// قائمة حديثة ومنسقة لاختيار وتعيين المناديب والسائقين بدون أي تداخل نصوص،
/// مع تصفية حسب الحالة (الكل / متاح الآن / في رحلة أو عمل / في راحة).
class AgentPickerSection extends StatefulWidget {
  const AgentPickerSection({
    super.key,
    required this.stream,
    required this.onSelect,
    this.emptyText = 'لا يوجد مناديب أو سائقون مسجلون حالياً.',
    this.isDriverPicker = false,
  });

  final Stream<List<EshteriliAgentOption>> stream;
  final Future<void> Function(EshteriliAgentOption agent) onSelect;
  final String emptyText;
  final bool isDriverPicker;

  @override
  State<AgentPickerSection> createState() => _AgentPickerSectionState();
}

class _AgentPickerSectionState extends State<AgentPickerSection> {
  String _filter = 'all'; // all | free | busy | rest
  bool _onlyMatchingRole = true;
  String? _assigningUid;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return StreamBuilder<List<EshteriliAgentOption>>(
      stream: widget.stream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final all = snap.data ?? const <EshteriliAgentOption>[];
        if (all.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              widget.emptyText,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
            ),
          );
        }

        final filtered = all.where((a) {
          if (_onlyMatchingRole) {
            final matchesRole = widget.isDriverPicker
                ? (a.agentType == 'driver' || a.agentType == 'both')
                : (a.agentType == 'courier' || a.agentType == 'both');
            if (!matchesRole) return false;
          }
          final isBusy = a.activeOrdersCount > 0 ||
              a.activeWassalniCount > 0 ||
              a.activeDeliveryCount > 0;
          return switch (_filter) {
            'free' => !a.isAdminPaused && !isBusy && a.isAvailable,
            'busy' => isBusy,
            'rest' => !a.isAdminPaused && !isBusy && !a.isAvailable,
            _ => true,
          };
        }).toList();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterPill(
                    label: widget.isDriverPicker
                        ? 'سائقو وصّلني فقط 🚖'
                        : 'مناديب التوصيل فقط 🛵',
                    active: _onlyMatchingRole,
                    color: const Color(0xFF7C3AED),
                    onTap: () => setState(
                        () => _onlyMatchingRole = !_onlyMatchingRole),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: 'الكل (${all.length})',
                    active: _filter == 'all',
                    color: cs.primary,
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: 'متاح الآن 🟢',
                    active: _filter == 'free',
                    color: const Color(0xFF16A34A),
                    onTap: () => setState(() => _filter = 'free'),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: 'في رحلة/عمل 🛵',
                    active: _filter == 'busy',
                    color: const Color(0xFFEA580C),
                    onTap: () => setState(() => _filter = 'busy'),
                  ),
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: 'في راحة ☕',
                    active: _filter == 'rest',
                    color: Colors.blueGrey,
                    onTap: () => setState(() => _filter = 'rest'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'لا يوجد عناصر مطابقة لهذا التصنيف حالياً.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Cairo', fontSize: 11.5, color: Colors.grey),
                ),
              )
            else
              ...filtered.map((a) => _buildAgentCard(theme, cs, a)),
          ],
        );
      },
    );
  }

  Widget _buildAgentCard(
      ThemeData theme, ColorScheme cs, EshteriliAgentOption a) {
    final isBusy = a.activeOrdersCount > 0 ||
        a.activeWassalniCount > 0 ||
        a.activeDeliveryCount > 0;
    final statusColor = a.isAdminPaused
        ? Colors.red.shade700
        : (a.activeWassalniCount > 0
            ? const Color(0xFF7C3AED)
            : (isBusy
                ? const Color(0xFFEA580C)
                : (a.isAvailable ? const Color(0xFF16A34A) : Colors.blueGrey)));
    final assigning = _assigningUid == a.uid;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: statusColor.withValues(alpha: 0.14),
                child: Icon(
                  widget.isDriverPicker
                      ? Icons.local_taxi_rounded
                      : Icons.two_wheeler_rounded,
                  color: statusColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.name,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      a.phone,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      a.isAdminPaused ? Colors.grey : statusColor,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: (a.isAdminPaused || assigning)
                    ? null
                    : () async {
                        setState(() => _assigningUid = a.uid);
                        try {
                          await widget.onSelect(a);
                        } finally {
                          if (mounted) setState(() => _assigningUid = null);
                        }
                      },
                child: assigning
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Text(
                        'تعيين',
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  a.liveStatusLabel,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  a.roleLabelArabic,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (a.vehicleInfo.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    a.vehicleInfo,
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 10.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
      selected: active,
      selectedColor: color.withValues(alpha: 0.16),
      onSelected: (_) => onTap(),
    );
  }
}
