import 'package:flutter/material.dart';

/// شريط خطوات متسلسل عصري يوضح مراحل تنفيذ الخدمة أو إدخال الطلب بوضوح
/// في واجهات المستخدمين ولوحة تحكم الإدارة.
class ServiceStepHeader extends StatelessWidget {
  const ServiceStepHeader({
    super.key,
    required this.steps,
    required this.accentColor,
    this.activeStep = 0,
    this.title,
  });

  final List<String> steps;
  final Color accentColor;
  final int activeStep;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accentColor.withValues(alpha: isDark ? 0.35 : 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null && title!.isNotEmpty) ...[
            Text(
              title!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: accentColor,
              ),
            ),
            const SizedBox(height: 6),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < steps.length; i++) ...[
                  _StepPill(
                    number: i + 1,
                    label: steps[i],
                    isActive: i <= activeStep,
                    accentColor: accentColor,
                    isDark: isDark,
                  ),
                  if (i < steps.length - 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 11,
                        color: accentColor.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.number,
    required this.label,
    required this.isActive,
    required this.accentColor,
    required this.isDark,
  });

  final int number;
  final String label;
  final bool isActive;
  final Color accentColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isActive
            ? accentColor.withValues(alpha: isDark ? 0.30 : 0.16)
            : theme.colorScheme.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isActive
              ? accentColor.withValues(alpha: 0.6)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 8.5,
            backgroundColor: isActive
                ? accentColor
                : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
            child: Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
              color: isActive
                  ? (isDark ? Colors.white : accentColor)
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط تنقل موحّد بين خطوات إدخال الطلب في الخدمات السريعة الأربع
/// مع عرض أي خطأ تحقق مباشرة أعلى أزرار التنقل.
class ServiceStepNavBar extends StatelessWidget {
  const ServiceStepNavBar({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    required this.accentColor,
    required this.submitLabel,
    required this.onNext,
    required this.onSubmit,
    this.submitIcon = Icons.check_circle_outline_rounded,
    this.isSubmitting = false,
    this.errorMessage,
    this.onBack,
  });

  final int currentStep;
  final int totalSteps;
  final Color accentColor;
  final String submitLabel;
  final IconData submitIcon;
  final bool isSubmitting;
  final String? errorMessage;
  final VoidCallback? onBack;
  final VoidCallback onNext;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final isLast = currentStep >= totalSteps - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (errorMessage != null && errorMessage!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Colors.red, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorMessage!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        Row(
          children: [
            if (currentStep > 0) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: isSubmitting ? null : onBack,
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text(
                  'السابق',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 50,
                child: FilledButton.icon(
                  iconAlignment:
                      isLast ? IconAlignment.start : IconAlignment.end,
                  style: FilledButton.styleFrom(
                    backgroundColor: accentColor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed:
                      isSubmitting ? null : (isLast ? onSubmit : onNext),
                  icon: isSubmitting && isLast
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5),
                        )
                      : Icon(
                          isLast ? submitIcon : Icons.arrow_forward_rounded,
                          size: 20,
                        ),
                  label: Text(
                    isSubmitting && isLast
                        ? 'جاري التنفيذ...'
                        : (isLast ? submitLabel : 'التالي'),
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
