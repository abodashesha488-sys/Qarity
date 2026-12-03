import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/utils/phone_validator.dart';
import '../models/agent_application_model.dart';
import '../services/agent_application_service.dart';
import '../services/user_service.dart';

/// نافذة التقدم للعمل كسائق في «وصّلني» أو مندوب توصيل، مع متابعة حالة الطلب.
class AgentApplicationSheet extends StatefulWidget {
  const AgentApplicationSheet({
    super.key,
    this.applicationService,
    this.userService,
    this.currentUserId,
    this.initialRole = AgentJobRole.driver,
  });

  final AgentApplicationService? applicationService;
  final UserService? userService;
  final String? currentUserId;
  final AgentJobRole initialRole;

  @override
  State<AgentApplicationSheet> createState() => _AgentApplicationSheetState();
}

class _AgentApplicationSheetState extends State<AgentApplicationSheet> {
  late final AgentApplicationService _service =
      widget.applicationService ?? AgentApplicationService();
  late final UserService? _userService = _initUserService();

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _vehicleInfoCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  late AgentJobRole _desiredRole = widget.initialRole;
  late String _vehicleType =
      widget.initialRole == AgentJobRole.courier ? 'دراجة نارية' : 'توك توك';
  bool _isSubmitting = false;
  String? _error;

  UserService? _initUserService() {
    if (widget.userService != null) return widget.userService;
    try {
      return UserService();
    } catch (_) {
      return null;
    }
  }

  String get _uid {
    if (widget.currentUserId != null) return widget.currentUserId!;
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final user = await _userService?.getCurrentUser();
      if (user != null && mounted) {
        setState(() {
          if (_nameCtrl.text.isEmpty) _nameCtrl.text = user.name;
          if (_phoneCtrl.text.isEmpty) _phoneCtrl.text = user.phone ?? '';
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _vehicleInfoCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final uid = _uid;
    if (uid.isEmpty) {
      setState(() => _error = 'يرجى تسجيل الدخول أولاً للتقديم على الوظيفة');
      return;
    }
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'يرجى كتابة الاسم ثلاثي');
      return;
    }
    final phoneErr = PhoneValidator.validate(phone);
    if (phoneErr != null) {
      setState(() => _error = phoneErr);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await _service.submitApplication(
        userId: uid,
        userName: name,
        userPhone: PhoneValidator.normalize(phone) ?? phone,
        desiredRole: _desiredRole,
        vehicleType: _desiredRole == AgentJobRole.courier &&
                _vehicleType == 'توك توك'
            ? 'دراجة نارية'
            : _vehicleType,
        vehicleInfo: _vehicleInfoCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
      );
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF16A34A),
            content: Text(
              'تم إرسال طلب الانضمام للإدارة بنجاح — سيصلك إشعار عند المراجعة ✅',
              style: TextStyle(fontFamily: 'Cairo'),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _error = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final uid = _uid;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, scrollCtrl) => DecoratedBox(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.badge_rounded,
                        color: Color(0xFF7C3AED)),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'التقدم للعمل كسائق أو مندوب',
                          style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900),
                        ),
                        Text(
                          'انضم لفريق التوصيل والرحلات بقرية أبودشيشة',
                          style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                              color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (uid.isNotEmpty)
                StreamBuilder<List<AgentApplication>>(
                  stream: _service.watchMyApplications(uid),
                  builder: (context, snap) {
                    final apps = snap.data ?? const <AgentApplication>[];
                    if (apps.isEmpty) return const SizedBox.shrink();
                    final latest = apps.first;
                    final stColor = switch (latest.status) {
                      AgentApplicationStatus.approved => const Color(0xFF16A34A),
                      AgentApplicationStatus.rejected => Colors.red,
                      AgentApplicationStatus.pending => Colors.orange.shade800,
                    };
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: stColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border:
                            Border.all(color: stColor.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'حالة آخر طلب: ${latest.status.labelArabic}',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              color: stColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'الوظيفة: ${latest.desiredRole.labelArabic}',
                            style: const TextStyle(
                                fontFamily: 'Cairo', fontSize: 12),
                          ),
                          if (latest.rejectionReason.isNotEmpty)
                            Text(
                              'السبب: ${latest.rejectionReason}',
                              style: const TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11.5,
                                  color: Colors.red),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              const Text(
                'اختر الوظيفة المطلوبة:',
                style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w800,
                    fontSize: 13),
              ),
              const SizedBox(height: 8),
              ...AgentJobRole.values.map((role) {
                final selected = _desiredRole == role;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _desiredRole = role),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF7C3AED).withValues(alpha: 0.1)
                            : cs.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF7C3AED)
                              : Colors.grey.withValues(alpha: 0.3),
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: selected
                                ? const Color(0xFF7C3AED)
                                : Colors.grey,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              role.labelArabic,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: InputDecoration(
                  labelText: 'نوع المركبة',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                items: const [
                  DropdownMenuItem(value: 'توك توك', child: Text('توك توك 🛺')),
                  DropdownMenuItem(
                      value: 'سيارة ملاكي', child: Text('سيارة ملاكي 🚗')),
                  DropdownMenuItem(
                      value: 'دراجة نارية', child: Text('دراجة نارية 🛵')),
                  DropdownMenuItem(
                      value: 'بدون مركبة', child: Text('بدون مركبة')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _vehicleType = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _vehicleInfoCtrl,
                decoration: InputDecoration(
                  labelText: 'وصف / موديل المركبة (اختياري)',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'الاسم الكامل *',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'رقم الهاتف للتواصل *',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'خبرة سابقة أو ملاحظات (اختياري)',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: Colors.red.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _isSubmitting ? null : _submit,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(
                    _isSubmitting ? 'جاري الإرسال...' : 'إرسال طلب التوظيف للإدارة',
                    style: const TextStyle(
                        fontFamily: 'Cairo', fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
