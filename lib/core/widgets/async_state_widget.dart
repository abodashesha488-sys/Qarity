import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// حالّة أي عملية غير متزامنة في الشاشة.
enum AsyncState { initial, loading, loaded, error, empty }

/// ويدجت موحّد لإدارة حالات العمليات غير المتزامنة (تحميل، خطأ، فارغ، محتوى).
///
/// يُغلّف أي محتوى ويعرض الحالة المناسبة تلقائيًا:
/// - [AsyncState.loading]: عجلة تحميل مركّزة مع نص «جاري التحميل…»
/// - [AsyncState.error]: رسالة خطأ صادقة مع زر «إعادة المحاولة»
/// - [AsyncState.empty]: حالة فارغة مع نص قابل للتخصيص
/// - [AsyncState.loaded] / [AsyncState.initial]: يعرض [child] كما هو
class AsyncStateWidget extends StatelessWidget {
  const AsyncStateWidget({
    super.key,
    required this.state,
    required this.child,
    this.onRetry,
    this.errorMessage,
    this.emptyMessage,
    this.loadingMessage = 'جاري التحميل…',
    this.emptyIcon,
    this.errorIcon,
  });

  final AsyncState state;
  final Widget child;
  final VoidCallback? onRetry;
  final String? errorMessage;
  final String? emptyMessage;
  final String loadingMessage;
  final IconData? emptyIcon;
  final IconData? errorIcon;

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case AsyncState.loading:
        return _LoadingState(message: loadingMessage);
      case AsyncState.error:
        return _ErrorState(
          message: errorMessage ?? 'تعذّر تحميل البيانات — تحقق من الاتصال ثم أعد المحاولة.',
          onRetry: onRetry,
          icon: errorIcon,
        );
      case AsyncState.empty:
        return _EmptyState(
          message: emptyMessage ?? 'لا توجد بيانات لعرضها.',
          icon: emptyIcon,
        );
      case AsyncState.loaded:
      case AsyncState.initial:
        return child;
    }
  }
}

/// حالة التحميل — عجلة مركّزة مع نص。
class _LoadingState extends StatelessWidget {
  const _LoadingState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            color: AppColors.primary,
            strokeWidth: 3,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

/// حالة الخطأ — رسالة صادقة مع زر إعادة المحاولة.
class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    this.onRetry,
    this.icon,
  });

  final String message;
  final VoidCallback? onRetry;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon ?? Icons.error_outline_rounded,
            size: 64,
            color: AppColors.error.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// حالة فارغة — رسالة مع أيقونة اختيارية.
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, this.icon});

  final String message;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon ?? Icons.inbox_outlined,
            size: 64,
            color: AppColors.textTertiary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط نتيجة صادق يُعرض أعلى الشاشة بدلًا من SnackBar عندما لا يُمكّن استخدام ScaffoldMessenger.
class HonestResultBar extends StatelessWidget {
  const HonestResultBar({
    super.key,
    required this.type,
    required this.message,
    this.onDismiss,
    this.duration = const Duration(seconds: 4),
  });

  final ResultType type;
  final String message;
  final VoidCallback? onDismiss;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      ResultType.success => AppColors.success,
      ResultType.error => AppColors.error,
      ResultType.warning => AppColors.warning,
      ResultType.info => AppColors.info,
    };

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.30), width: 1.2),
      ),
      child: Row(
        children: [
          Icon(
            switch (type) {
              ResultType.success => Icons.check_circle_rounded,
              ResultType.error => Icons.error_outline_rounded,
              ResultType.warning => Icons.warning_amber_rounded,
              ResultType.info => Icons.info_outline_rounded,
            },
            color: color,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
              ),
            ),
          ),
          if (onDismiss != null) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: onDismiss,
              borderRadius: BorderRadius.circular(20),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// نوع نتيجة العملية للشريط الصادق.
enum ResultType { success, error, warning, info }

///蔽 any child with a loading overlay when [isLoading] is true.
class LoadingOverlay extends StatelessWidget {
  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message = 'جاري التحميل…',
  });

  final bool isLoading;
  final Widget child;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          ColoredBox(
            color: Colors.black.withValues(alpha: 0.45),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 3,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (isLoading)
          const ModalBarrier(dismissible: false, color: Colors.transparent),
      ],
    );
  }
}

/// أزرار إجراءات موحدة (تعديل/حذف) مع حالة تحميل لكل زر بشكل مستقل.
class ActionButtonRow extends StatelessWidget {
  const ActionButtonRow({
    super.key,
    this.onEdit,
    this.onDelete,
    this.editLabel = 'تعديل',
    this.deleteLabel = 'حذف',
    this.editIcon,
    this.deleteIcon,
    this.isEditLoading = false,
    this.isDeleteLoading = false,
    this.itemName = '',
    this.keyTag,
  });

  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final String editLabel;
  final String deleteLabel;
  final IconData? editIcon;
  final IconData? deleteIcon;
  final bool isEditLoading;
  final bool isDeleteLoading;
  final String itemName;
  final String? keyTag;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ActionButton(
            onPressed: isEditLoading ? null : onEdit,
            label: editLabel,
            icon: editIcon ?? Icons.edit_rounded,
            color: AppColors.primary,
            isLoading: isEditLoading,
            key: keyTag != null ? ValueKey('$keyTag-edit') : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ActionButton(
            onPressed: isDeleteLoading ? null : onDelete,
            label: deleteLabel,
            icon: deleteIcon ?? Icons.delete_rounded,
            color: AppColors.error,
            isLoading: isDeleteLoading,
            key: keyTag != null ? ValueKey('$keyTag-delete') : null,
          ),
        ),
      ],
    );
  }
}

/// زر إجراء واحد في صف الإجراءات.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.onPressed,
    required this.label,
    required this.icon,
    required this.color,
    required this.isLoading,
    super.key,
  });

  final VoidCallback? onPressed;
  final String label;
  final IconData icon;
  final Color color;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: isLoading
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          : Icon(icon, size: 16, color: color),
      label: isLoading
          ? const SizedBox.shrink()
          : Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

/// زر تأكيد حذف موحد مع نافذة حوار صادقة.
class DeleteConfirmDialog extends StatelessWidget {
  const DeleteConfirmDialog({
    super.key,
    required this.itemName,
    this.onConfirm,
    this.onCancel,
  });

  final String itemName;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        'حذف «$itemName»',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
      ),
      content: Text(
        'سيُحذف «$itemName» نهائيًا ولن يظهر لأحد.',
        style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: onCancel,
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: onConfirm,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('حذف'),
        ),
      ],
    );
  }
}

/// نتيجة صادقة لأي عملية — تُستخدم في wrapped future results.
class AsyncResult<T> {
  const AsyncResult._({
    required this.status,
    this.data,
    this.error,
  });

  factory AsyncResult.success(T data) => AsyncResult._(status: ResultStatus.success, data: data);
  factory AsyncResult.failure(Object error) => AsyncResult._(status: ResultStatus.failure, error: error);

  final ResultStatus status;
  final T? data;
  final Object? error;

  bool get isSuccess => status == ResultStatus.success;
  bool get isFailure => status == ResultStatus.failure;
}

enum ResultStatus { success, failure }
