import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/utils/helpers.dart';
import '../../models/data_models.dart';
import '../../models/village_content_models.dart';
import '../../services/remote_push_service.dart';
import '../../services/user_service.dart';
import '../../services/village_extended_service.dart';
import '../../widgets/full_screen_image_viewer.dart';
import '../../widgets/offline_stream_builder.dart';
import 'about_widgets.dart';
import 'village_content_admin.dart';

/// التبويب 5: شارك في التوثيق
class AboutContributeTab extends StatefulWidget {
  const AboutContributeTab({
    super.key,
    required this.color,
    required this.extService,
    required this.isAdmin,
  });

  final Color color;
  final VillageExtendedService extService;
  final bool isAdmin;

  @override
  State<AboutContributeTab> createState() => _AboutContributeTabState();
}

class _AboutContributeTabState extends State<AboutContributeTab>
    with AutomaticKeepAliveClientMixin<AboutContributeTab> {
  String _contribType = 'photo';
  final TextEditingController _contribTitleCtrl = TextEditingController();
  final TextEditingController _contribDescCtrl = TextEditingController();
  String _contribImageUrl = '';
  bool _uploadingContribImage = false;
  bool _submittingContrib = false;

  String? get _currentUid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _contribTitleCtrl.dispose();
    _contribDescCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        SectionCard(
          title: 'ساهم في توثيق تاريخ القرية ✍️',
          icon: Icons.history_edu_rounded,
          color: widget.color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'أرسل صورة قديمة، معلومة تاريخية، معلم، أو سيرة أحد أعلام القرية — وتُضاف مباشرة إلى موقعها في الصفحة فور موافقة الأدمن العام أو أدمن التراث.',
                style: TextStyle(fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: const [
                  ('photo', 'صورة قديمة'),
                  ('info', 'معلومة تاريخية'),
                  ('landmark', 'معلم بالقرية'),
                  ('figure', 'شخصية بارزة'),
                  ('achievement', 'إنجاز'),
                  ('document', 'وثيقة'),
                ].map((t) {
                  return ChoiceChip(
                    label: Text(t.$2, style: const TextStyle(fontSize: 11.5)),
                    selected: _contribType == t.$1,
                    selectedColor: widget.color.withValues(alpha: 0.16),
                    onSelected: (_) => setState(() => _contribType = t.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _uploadingContribImage
                    ? null
                    : () async {
                        setState(() => _uploadingContribImage = true);
                        try {
                          final url = await pickAndUploadImage(context,
                              current: _contribImageUrl);
                          if (url != null && url.isNotEmpty && mounted) {
                            setState(() => _contribImageUrl = url);
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _uploadingContribImage = false);
                          }
                        }
                      },
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: Text(_uploadingContribImage
                    ? 'جاري رفع الصورة...'
                    : (_contribImageUrl.isNotEmpty
                        ? 'تم اختيار الصورة ✅'
                        : 'إرفاق صورة (اختياري)')),
              ),
              if (_contribImageUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    children: [
                      Image.network(
                        _contribImageUrl,
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 160,
                          color: Colors.grey.withValues(alpha: 0.12),
                          child: const Icon(Icons.broken_image,
                              color: Colors.grey, size: 40),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => setState(() => _contribImageUrl = ''),
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.5),
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _contribTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'العنوان *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _contribDescCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'التفاصيل والقصة *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: widget.color),
                onPressed: _submittingContrib ? null : _submitContribution,
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(_submittingContrib
                    ? 'جاري الإرسال...'
                    : 'إرسال للمراجعة والاعتماد'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // طلبات التوثيق بانتظار الاعتماد (للأدمن فقط)
        PendingContributionsAdmin(
          extService: widget.extService,
          color: widget.color,
          isAdmin: widget.isAdmin,
        ),
        const SizedBox(height: 14),

        // مساهماتي السابقة
        MyContributions(
          extService: widget.extService,
          color: widget.color,
        ),
      ],
    );
  }

  Future<void> _submitContribution() async {
    final title = _contribTitleCtrl.text.trim();
    final desc = _contribDescCtrl.text.trim();
    if (title.isEmpty || desc.isEmpty) {
      AppHelpers.showToast('يرجى كتابة العنوان والتفاصيل');
      return;
    }
    final uid = _currentUid;
    if (uid == null) {
      AppHelpers.showToast('يرجى تسجيل الدخول أولاً للمشاركة في التوثيق');
      return;
    }
    setState(() => _submittingContrib = true);
    try {
      UserModel? profile;
      try {
        profile = await UserService().getCurrentUser();
      } catch (_) {}
      await widget.extService.saveContribution(
        VillageContribution(
          userId: uid,
          userName: (profile?.name.trim().isNotEmpty == true)
              ? profile!.name.trim()
              : 'أحد أهالي القرية',
          type: _contribType,
          title: title,
          description: desc,
          imageUrl: _contribImageUrl,
          createdAt: DateTime.now(),
        ),
      );
      _contribTitleCtrl.clear();
      _contribDescCtrl.clear();
      if (mounted) {
        setState(() => _contribImageUrl = '');
        AppHelpers.showToast(
            'تم إرسال مشاركتك بنجاح وستُنشر فور اعتماد الإدارة ✅');
      }
      RemotePushService.notifyAdmins('village_contributions');
    } finally {
      if (mounted) setState(() => _submittingContrib = false);
    }
  }
}

/// طلبات التوثيق بانتظار الاعتماد (للأدمن فقط)
class PendingContributionsAdmin extends StatelessWidget {
  const PendingContributionsAdmin({
    super.key,
    required this.extService,
    required this.color,
    required this.isAdmin,
  });

  final VillageExtendedService extService;
  final Color color;
  final bool isAdmin;

  String? _currentUid(BuildContext context) {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return OfflineStreamBuilder<List<VillageContribution>>(
      stream: extService.watchPendingContributions(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox.shrink(),
      onlineBuilder: (context, snap) {
        final pending = snap.data ?? const <VillageContribution>[];
        if (!isAdmin) return const SizedBox.shrink();
        final adminUid = _currentUid(context) ?? 'admin';
        return SectionCard(
          title: 'طلبات التوثيق بانتظار الاعتماد (${pending.length})',
          icon: Icons.verified_user_outlined,
          color: Colors.teal.shade700,
          child: pending.isEmpty
              ? const Text('لا توجد مساهمات بانتظار المراجعة حالياً.',
                  style: TextStyle(fontSize: 12))
              : Column(
                  children: pending.map((c) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.teal.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: Colors.teal.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(c.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13)),
                              ),
                              Text(c.type,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.teal.shade700)),
                            ],
                          ),
                          Text('من: ${c.userName}',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey)),
                          if (c.description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(c.description,
                                style: const TextStyle(fontSize: 12)),
                          ],
                          if (c.imageUrl.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () => AppImageViewer.showSingle(
                                  context, c.imageUrl,
                                  title: c.title),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: CachedNetworkImage(
                                  imageUrl: c.imageUrl,
                                  height: 110,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                      backgroundColor:
                                          Colors.green.shade700),
                                  onPressed: () async {
                                    await extService.approveContribution(
                                        c.id, adminUid);
                                  },
                                  icon: const Icon(Icons.check_rounded,
                                      size: 16),
                                  label: const Text('اعتماد ونشر'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red),
                                onPressed: () =>
                                    extService.rejectContribution(
                                        c.id, adminUid),
                                icon: const Icon(Icons.close_rounded,
                                    size: 16),
                                label: const Text('رفض'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }
}

/// مساهماتي السابقة (للمستخدم المسجل دخوله)
class MyContributions extends StatelessWidget {
  const MyContributions({
    super.key,
    required this.extService,
    required this.color,
  });

  final VillageExtendedService extService;
  final Color color;

  String? _currentUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return OfflineStreamBuilder<List<VillageContribution>>(
      stream: extService.watchContributions(),
      cacheFirst: false,
      progressBuilder: (context) => const SizedBox.shrink(),
      onlineBuilder: (context, snap) {
        final uid = _currentUid();
        final mine = (snap.data ?? const <VillageContribution>[])
            .where((c) => c.userId == uid)
            .toList();
        if (mine.isEmpty) return const SizedBox.shrink();
        return SectionCard(
          title: 'مساهماتي السابقة (${mine.length})',
          icon: Icons.history_rounded,
          color: color,
          child: Column(
            children: mine.map((c) {
              final statusLabel = c.approvalStatus == 'approved'
                  ? 'تم الاعتماد والنشر ✅'
                  : (c.approvalStatus == 'rejected'
                      ? 'مرفوضة ❌'
                      : 'قيد المراجعة ⏳');
              final statusColor = c.approvalStatus == 'approved'
                  ? Colors.green.shade700
                  : (c.approvalStatus == 'rejected'
                      ? Colors.red
                      : Colors.orange.shade800);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(c.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13)),
                subtitle: Text(statusLabel,
                    style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5)),
              );
            }).toList(),
          ),
        );
      },
      cacheBuilder: (context) => const SizedBox.shrink(),
    );
  }
}
