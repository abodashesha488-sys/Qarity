part of 'admin_dashboard.dart';

// ════════════════ التحديد المتعدد (مستخرج من المراجعة) ════════════════
//
// منطق التحديد الجماعي (select / bulk-approve / bulk-reject / bulk-delete) —
// كان مدمجاً مع قائمة المراجعة في ملف واحد بـ 1100 سطر. هذا الجزء يحوي
// الحالة والشريط الفرعي والأزرار فقط؛ القائمة نفسها تبقى في
// admin_dashboard_review.dart وتتعامل مع هذا المزيج عبر callbacks.
//
// الحماية الذاتية: الإجراءات تُمرر كلها إلى نفس onAction المركزي في
// AdminDashboardScreen الذي يتحقق من الدور (بوابة AdminGuard على المسار
// + قواعد Firestore خلف كل كتابة)، ولا يملك هذا الجزء صلاحية كتابة مباشرة.

/// المفتاح المركّب للتحديد: `مجموعة::معرّف` — في القائمة الموحّدة قد يتكرر
/// نفس المعرّف في مجموعات مختلفة، فلا بد لكل عنصر أن يحمل مجموعته معه.
String selectionKey(Map<String, dynamic> item) {
  final collection = (item['_collection'] as String?)?.isNotEmpty == true
      ? item['_collection'] as String
      : '';
  return '$collection::${item['id']}';
}

/// امتداد يضيف حالة التحديد المتعدد إلى شاشة المراجعة.
///
/// يُستخدم كـ mixin على `_ReviewPageState` حتى تبقى حالة الاختيار محلية
/// للتبويب (لا تتسرب إلى تبويبات أخرى) ولا تحتاج لتمريرها عبر البناء.
mixin _ReviewBulkMixin on State<_ReviewPage> {
  final Set<String> selectedIds = {};
  bool isSelectionMode = false;

  /// snapshot آخر قائمة عناصر بُنيت في الصفحة — تُستعمل في "تحديد الكل".
  List<Map<String, dynamic>> _allItems = [];

  void selectAll() {
    setState(() {
      for (final item in _allItems) {
        selectedIds.add(selectionKey(item));
      }
      isSelectionMode = true;
    });
  }

  void toggleSelection(Map<String, dynamic> item) {
    final key = selectionKey(item);
    setState(() {
      if (selectedIds.contains(key)) {
        selectedIds.remove(key);
        if (selectedIds.isEmpty) isSelectionMode = false;
      } else {
        selectedIds.add(key);
        isSelectionMode = true;
      }
    });
  }

  void clearSelection() {
    setState(() {
      selectedIds.clear();
      isSelectionMode = false;
    });
  }

  /// تنفيذ إجراء جماعي على كل العناصر المحددة. يطلب تأكيداً أولاً،
  /// وسبب رفض إلزامي (notes) كي يصل لمقدم المحتوى.
  /// للحذف الجماعي: يُطلب كتابة كلمة "تأكيد" نصياً لمنع الحذف عن طريق الخطأ.
  Future<void> bulkAction(String action) async {
    if (selectedIds.isEmpty) return;

    final confirm = await _confirmBulkDialog(action);
    if (confirm != true) return;
    if (!mounted) return;

    final notes = action == 'reject'
        ? await widget.notesProvider(context, isReject: true)
        : null;
    if (action == 'reject' && (notes == null || notes.isEmpty)) return;

    // مجموعة العنصر، وإلا **مصدر** التبويب المحدد: معرّف التبويب المصفّى
    // (`tab_*`) ليس مجموعة في Firestore، فتمريره يُلغي الإجراء صامتًا.
    final fallback = widget.cats
        .firstWhere((c) => c.collection == widget.selected,
            orElse: () => widget.cats.first)
        .realCollection;
    for (final key in selectedIds) {
      final separator = key.indexOf('::');
      final collection = separator < 0
          ? fallback
          : (key.substring(0, separator).isEmpty
              ? fallback
              : key.substring(0, separator));
      final id = separator < 0 ? key : key.substring(separator + 2);
      try {
        await widget.onAction(collection, id, action);
      } catch (_) {
        // نكمل بقية العناصر حتى لو فشل أحدها (قواعد ترفضه مثلاً)
      }
    }

    clearSelection();
    widget.onItemChanged();
  }

  /// نافذة تأكيد الإجراء الجماعي.
  /// للحذف: يُطلب كتابة كلمة "تأكيد" نصياً في حقل لمنع النقر الخاطئ.
  Future<bool?> _confirmBulkDialog(String action) {
    final verb = action == 'approve'
        ? 'الموافقة على'
        : action == 'reject'
            ? 'رفض'
            : 'حذف';
    final isDelete = action == 'delete';

    // حقل النص للتأكيد النصي (يُستخدم للحذف فقط)
    final confirmController = TextEditingController();

    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تأكيد $verb الجماعي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                'سيتم $verb ${selectedIds.length} عنصر. هل أنت متأكد؟'),
            if (isDelete) ...[
              const SizedBox(height: 16),
              const Text('للحذف الجماعي، اكتب كلمة "تأكيد" أدناه:',
                  style: TextStyle(fontSize: 12, color: AppColors.error)),
              TextField(
                controller: confirmController,
                decoration: const InputDecoration(
                  hintText: 'تأكيد',
                  border: OutlineInputBorder(),
                ),
                maxLength: 10,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          if (isDelete)
            // الزر معطل حتى يُكتب "تأكيد" 정확히
            FilledButton(
              onPressed: confirmController.text.trim() == 'تأكيد'
                  ? () => Navigator.pop(ctx, true)
                  : null,
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white),
              child: const Text('حذف'),
            )
          else
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action == 'approve' ? 'موافقة' : 'رفض'),
            ),
        ],
      ),
    );
  }

  /// شريط التحديد الفرعي: عدد المحدد + أزرار موافقة/رفض/حذف/إلغاء.
  Widget buildSelectionToolbar(ThemeData theme) {
    return Row(
      children: [
        Text('${selectedIds.length} محدد',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(width: 12),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _bulkBtn('تحديد الكل', Icons.select_all_rounded,
                    theme.colorScheme.primary, selectAll),
                const SizedBox(width: 8),
                _bulkBtn('موافقة', Icons.check_rounded, AppColors.primary,
                    () => bulkAction('approve')),
                const SizedBox(width: 8),
                _bulkBtn('رفض', Icons.close_rounded, AppColors.warning,
                    () => bulkAction('reject')),
                const SizedBox(width: 8),
                _bulkBtn('حذف', Icons.delete_rounded, AppColors.error,
                    () => bulkAction('delete')),
                const SizedBox(width: 8),
                _bulkBtn('إلغاء', Icons.clear_rounded, Colors.grey,
                    clearSelection),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bulkBtn(
      String label, IconData icon, Color color, VoidCallback onTap) {
    final ink = AppColors.inkOn(
        color == AppColors.warning ? AppColors.warningInk : color,
        Theme.of(context).brightness);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: ink.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: ink),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: ink, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
