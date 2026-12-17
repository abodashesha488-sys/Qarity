import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../services/audit_service.dart';
import '../../widgets/qurity_app_bar.dart';

/// شاشة عرض سجل التدقيق الإداري — تُظهر جميع الإجراءات الإدارية
/// (موافقة/رفض/حذف/تعديل) مع من نفذها ومتى وعلى أي عنصر.
class AdminAuditLogScreen extends StatefulWidget {
  const AdminAuditLogScreen({super.key});

  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  final AuditService _auditService = AuditService();
  String? _filterAction;
  String? _filterCollection;
  String? _filterUser;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: QurityAppBar(
        title: 'سجل التدقيق الإداري',
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list_rounded),
            tooltip: 'تصفية السجل',
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط العداد
          _AuditSummaryCard(),
          const SizedBox(height: 12),
          // قائمة السجلات
          Expanded(
            child: StreamBuilder<List<QueryDocumentSnapshot>>(
              stream: _auditService.getAuditLog(
                action: _filterAction,
                targetCollection: _filterCollection,
                performedBy: _filterUser,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('خطأ في تحميل السجل: ${snapshot.error}'));
                }
                final docs = snapshot.data ?? [];
                if (docs.isEmpty) {
                  return const Center(child: Text('لا توجد سجلات تدقيق'));
                }
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return _AuditLogTile(data: data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('تصفية سجل التدقيق'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تصفية حسب الإجراء:'),
              _FilterChipRow(
                label: 'الكل',
                value: null,
                current: _filterAction,
                onChanged: (v) {
                  setState(() => _filterAction = v);
                  setDialogState(() {});
                },
              ),
              _FilterChipRow(
                label: 'موافقة',
                value: 'approve',
                current: _filterAction,
                onChanged: (v) {
                  setState(() => _filterAction = v);
                  setDialogState(() {});
                },
              ),
              _FilterChipRow(
                label: 'رفض',
                value: 'reject',
                current: _filterAction,
                onChanged: (v) {
                  setState(() => _filterAction = v);
                  setDialogState(() {});
                },
              ),
              _FilterChipRow(
                label: 'حذف',
                value: 'delete',
                current: _filterAction,
                onChanged: (v) {
                  setState(() => _filterAction = v);
                  setDialogState(() {});
                },
              ),
              _FilterChipRow(
                label: 'تعديل',
                value: 'edit',
                current: _filterAction,
                onChanged: (v) {
                  setState(() => _filterAction = v);
                  setDialogState(() {});
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة ملخص السجل
class _AuditSummaryCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: _auditCountStream(),
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return Card(
          child: ListTile(
            leading: Icon(Icons.history_rounded, color: AppColors.primary),
            title: const Text('إجمالي سجلات التدقيق',
                style: TextStyle(fontWeight: FontWeight.w800)),
            trailing: Text('$count سجل',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w900,
                    color: AppColors.primary)),
          ),
        );
      },
    );
  }

  Stream<int> _auditCountStream() async* {
    final count = await AuditService().getAuditCount();
    yield count;
  }
}

/// عنصر سجل تدقيق مفرد
class _AuditLogTile extends StatelessWidget {
  final Map<String, dynamic> data;

  const _AuditLogTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final action = data['action'] ?? '';
    final collection = data['targetCollection'] ?? '';
    final docId = data['targetDocId'] ?? '';
    final performedBy = data['performedByName'] ?? 'غير معروف';
    final performedAt = data['performedAt'];
    final details = data['details'] ?? {};

    // وقت التنفيذ
    String timeText = '';
    if (performedAt != null) {
      try {
        final dt = performedAt is Timestamp
            ? performedAt.toDate()
            : DateTime.parse(performedAt.toString());
        timeText = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} - ${dt.day}/${dt.month}/${dt.year}';
      } catch (_) {
        timeText = 'غير محدد';
      }
    }

    // لون الإجراء
    Color actionColor;
    IconData actionIcon;
    switch (action) {
      case 'approve':
        actionColor = Colors.green;
        actionIcon = Icons.check_circle_rounded;
        break;
      case 'reject':
        actionColor = Colors.orange;
        actionIcon = Icons.cancel_rounded;
        break;
      case 'delete':
        actionColor = AppColors.error;
        actionIcon = Icons.delete_rounded;
        break;
      case 'edit':
        actionColor = AppColors.primary;
        actionIcon = Icons.edit_rounded;
        break;
      default:
        actionColor = Colors.grey;
        actionIcon = Icons.info_rounded;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: actionColor.withValues(alpha: 0.1),
          child: Icon(actionIcon, color: actionColor, size: 20),
        ),
        title: Text('$action - $collection',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.person_rounded, size: 14, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('منفذ العملية: $performedBy',
                      style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.schedule_rounded, size: 14, color: Colors.grey),
                const SizedBox(width: 6),
                Text('الوقت: $timeText',
                    style: const TextStyle(fontSize: 13)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.description_rounded, size: 14, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('العنصر: $docId',
                      style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('التفاصيل:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(_formatDetails(details),
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDetails(Map<String, dynamic> details) {
    final entries = details.entries.map((e) => '${e.key}: ${e.value}');
    return entries.join(', ');
  }
}

/// رقاقة تصفية
class _FilterChipRow extends StatelessWidget {
  final String label;
  final String? value;
  final String? current;
  final ValueChanged<String?> onChanged;

  const _FilterChipRow({
    required this.label,
    required this.value,
    required this.current,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = current == value;
    return InkWell(
      onTap: () => onChanged(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withValues(alpha: 0.1) : null,
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.withValues(alpha: 0.3),
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? Icons.check_circle : Icons.circle_outlined,
                size: 16, color: isSelected ? AppColors.primary : Colors.grey),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    color: isSelected ? AppColors.primary : Colors.black87,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}
