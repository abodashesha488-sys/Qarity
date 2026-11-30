import 'package:flutter/material.dart';

import '../core/utils/contact_links.dart';
import '../core/utils/launch_link.dart';
import '../services/quick_service_status_service.dart';

/// بوابة فحص حالة الخدمة السريعة: إذا كانت متوقفة من لوحة التحكم تعرض رسالة واضحة
/// في منتصف الشاشة (متوقفة حالياً / تحت الصيانة / ستعمل قريباً) بدلاً من محتوى الخدمة.
class ServiceMaintenanceGate extends StatelessWidget {
  const ServiceMaintenanceGate({
    super.key,
    required this.serviceKey,
    required this.serviceTitle,
    required this.child,
    this.statusService,
    this.accentColor = const Color(0xFFD97706),
  });

  final String serviceKey;
  final String serviceTitle;
  final Widget child;
  final QuickServiceStatusService? statusService;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final service = statusService ?? QuickServiceStatusService();

    return StreamBuilder<QuickServiceStatusModel>(
      stream: service.watchStatus(serviceKey),
      builder: (context, snap) {
        final status = snap.data;
        final isEnabled = status == null || status.isEnabled;
        if (isEnabled) {
          return child;
        }
        final cs = Theme.of(context).colorScheme;
        return Stack(
          children: [
            IgnorePointer(
              child: Opacity(
                opacity: 0.30,
                child: child,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.42),
                ),
                child: _MaintenanceNotice(
                  serviceTitle: serviceTitle,
                  message: status.statusMessage,
                  accentColor: accentColor,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MaintenanceNotice extends StatelessWidget {
  const _MaintenanceNotice({
    required this.serviceTitle,
    required this.message,
    required this.accentColor,
  });

  final String serviceTitle;
  final String message;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.12),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.engineering_rounded,
                  size: 36,
                  color: accentColor,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                serviceTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'نعتذر عن أي إزعاج، ونعمل على عودة الخدمة بأفضل جودة لخدمة أهالي القرية.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  height: 1.5,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final wa = egyptianWhatsAppUrl('01032231330');
                        if (wa != null) {
                          launchContactUrl(
                            wa,
                            unavailable: 'واتساب غير متاح.',
                            failed: 'تعذّر فتح واتساب.',
                          );
                        }
                      },
                      icon: const Icon(Icons.support_agent_rounded,
                          size: 18, color: Color(0xFF128C7E)),
                      label: const Text('واتساب الإدارة',
                          style: TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.maybePop(context),
                      child: const Text('رجوع',
                          style: TextStyle(
                              fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
