import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/utils/app_image_cache.dart';
import '../core/utils/contact_links.dart';
import '../core/utils/launch_link.dart';
import '../models/group_deal_model.dart';
import '../services/admin_service.dart';
import '../services/group_deal_service.dart';
import '../services/quick_service_status_service.dart';
import '../services/share_service.dart';
import '../services/user_service.dart';
import 'commercial_receipt_dialog.dart';
import 'group_deal_delivery_screen.dart';
import 'service_maintenance_gate.dart';
import 'service_step_header.dart';

class GroupDealDetailSheet extends StatefulWidget {
  const GroupDealDetailSheet({super.key, this.dealId, this.initialDealId});

  final String? dealId;
  final String? initialDealId;

  @override
  State<GroupDealDetailSheet> createState() => _GroupDealDetailSheetState();
}

class _GroupDealDetailSheetState extends State<GroupDealDetailSheet> {
  final GroupDealService _service = GroupDealService();
  final UserService _userService = UserService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  ScaffoldMessengerState get _messenger =>
      _messengerKey.currentState ?? ScaffoldMessenger.of(context);

  String? _activeDealId;
  int _selectedQuantity = 1;
  int? _editingQuantity;
  int _currentImageIndex = 0;
  final String _paymentMethod = 'الدفع عند الاستلام';
  String _deliveryOption =
      'hub'; // 'hub' (مقر التوزيع - مجاناً) أو 'home' (توصيل للبيت)
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _deliveryAddressCtrl;
  late final TextEditingController _notesCtrl;
  bool _isSubmitting = false;
  bool _isBookingOpen = false;
  bool _isAdminOrAgent = false;
  int _bookingStep = 0;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _activeDealId = widget.initialDealId ?? widget.dealId;
    _nameCtrl = TextEditingController();
    _phoneCtrl = TextEditingController();
    _deliveryAddressCtrl = TextEditingController();
    _notesCtrl = TextEditingController();
    _initUserData();
  }

  Future<void> _initUserData() async {
    final profile = await _userService.getCurrentUser();
    if (profile != null && mounted) {
      _nameCtrl.text = profile.name;
      _phoneCtrl.text = profile.phone ?? '';
    }
    final uid = _auth.currentUser?.uid;
    final isAdmin = uid != null ? await AdminService().isAdminUser(uid) : false;
    if (mounted) {
      setState(() => _isAdminOrAgent = isAdmin);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _deliveryAddressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _shareWithNeighbors(GroupDealModel deal) {
    final buffer = StringBuffer()
      ..writeln('📢 فرصة شراء جماعي بسعر الجملة لأهل قرية أبودشيشة الكرام!')
      ..writeln('🔥 صفقة: ${deal.title}')
      ..writeln(
          '💰 سعر الجملة: ${deal.dealPrice.toStringAsFixed(0)} جنيه (بدل ${deal.marketPrice.toStringAsFixed(0)} ج بالسوق)')
      ..writeln(
          '🎉 وفر في الحصة: ${deal.savingsPerUnit.toStringAsFixed(0)} جنيه (خصم ${deal.discountPercentage}%)')
      ..writeln(
          '⏳ باقي ${deal.remainingCount} ${deal.unitName} فقط وتكتمل الشحنة وتصل للقرية.')
      ..writeln(
          '📲 احجز حصتك الآن مجاناً وبدون أي عربون من تطبيق قرية أبودشيشة!');

    ShareService.shareText(
      title: 'صفقة جملة بالقرية: ${deal.title}',
      body: buffer.toString(),
      imageUrls:
          deal.imageUrl.trim().isNotEmpty ? [deal.imageUrl.trim()] : const [],
    );
  }

  Future<void> _requestReopenDeal(
      BuildContext context, GroupDealModel deal) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      _messenger.showSnackBar(
        const SnackBar(
            content: Text('يرجى تسجيل الدخول أولاً لطلب فتح الصفقة',
                style: TextStyle(fontFamily: 'Cairo'))),
      );
      return;
    }

    final success = await _service.requestDealReopen(
      dealId: deal.id,
      dealTitle: deal.title,
      userId: uid,
      userName: _nameCtrl.text.trim().isNotEmpty
          ? _nameCtrl.text.trim()
          : 'أحد أهالي القرية',
      userPhone: _phoneCtrl.text.trim(),
    );

    if (context.mounted) {
      if (success) {
        _messenger.showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF16A34A),
            content: Text(
                'تم تسجيل طلبك لإعادة فتح الصفقة بنجاح! ستراجع الإدارة لإعادة طرحها قريباً ✅',
                style: TextStyle(fontFamily: 'Cairo')),
          ),
        );
      } else {
        _messenger.showSnackBar(
          const SnackBar(
            content: Text(
                'لقد قمت بطلب فتح هذه الصفقة مسبقاً، طلبك مسجل لدى الإدارة ⏳',
                style: TextStyle(fontFamily: 'Cairo')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = _auth.currentUser?.uid ?? '';

    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ServiceMaintenanceGate(
          serviceKey: QuickServiceKeys.groupDeals,
          serviceTitle: 'صفقات اليوم بسعر الجملة 🔥',
          child: StreamBuilder<List<GroupDealModel>>(
            stream: _service.watchActiveDeals(),
            builder: (context, snapshot) {
              final deals = snapshot.data ?? [];
              if (deals.isEmpty) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    child: const Center(child: CircularProgressIndicator()),
                  );
                }

                final fallbackId =
                    _activeDealId ?? widget.dealId ?? widget.initialDealId;
                if (fallbackId != null && fallbackId.isNotEmpty) {
                  return StreamBuilder<GroupDealModel?>(
                    stream: _service.watchDeal(fallbackId),
                    builder: (ctx, singleSnap) {
                      final d = singleSnap.data;
                      if (d == null) return _buildEmptySheet(context, theme);
                      return _buildSheetBody(context, theme, uid, d, [d]);
                    },
                  );
                }
                return _buildEmptySheet(context, theme);
              }

              final selectedDeal = _activeDealId != null
                  ? deals.firstWhere((d) => d.id == _activeDealId,
                      orElse: () => deals.first)
                  : deals.first;

              return _buildSheetBody(context, theme, uid, selectedDeal, deals);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEmptySheet(BuildContext context, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 54, color: Colors.grey),
          const SizedBox(height: 12),
          const Text('لا توجد صفقات جماعية جارية حالياً',
              style:
                  TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('ترقبوا انطلاق الصفقات والعروض القادمة قريباً بإذن الله.',
              style: TextStyle(
                  fontFamily: 'Cairo', fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child:
                  const Text('إغلاق', style: TextStyle(fontFamily: 'Cairo'))),
        ],
      ),
    );
  }

  Widget _buildSheetBody(
    BuildContext context,
    ThemeData theme,
    String uid,
    GroupDealModel deal,
    List<GroupDealModel> deals,
  ) {
    return StreamBuilder<DealParticipantModel?>(
      stream: _service.watchUserBooking(deal.id, uid),
      builder: (context, bookingSnap) {
        final userBooking = bookingSnap.data;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              18,
              14,
              18,
              MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // مقبض السحب
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outline.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // عنوان النافذة وزر الإغلاق
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.groups_rounded,
                          color: Color(0xFFD97706), size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'صفقات أبودشيشة الجماعية',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          Text(
                            'شراء جماعي بسعر الجملة للأهالي',
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurfaceVariant,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isAdminOrAgent)
                      IconButton(
                        tooltip: 'شاشة تسليم المشتركين',
                        icon: const Icon(Icons.local_shipping_outlined,
                            color: Color(0xFF16A34A)),
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  GroupDealDeliveryScreen(dealId: deal.id),
                            ),
                          );
                        },
                      ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(height: 20),

                // منتقي واستعراض كافة الصفقات المفتوحة
                if (deals.length > 1) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color:
                              const Color(0xFFD97706).withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.layers_rounded,
                                    size: 16, color: Color(0xFFD97706)),
                                const SizedBox(width: 6),
                                Text(
                                  'الصفقات المتاحة حالياً (${deals.length}):',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      fontFamily: 'Cairo'),
                                ),
                              ],
                            ),
                            const Text('اضغط لاختيار الصفقة 👈',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                    fontFamily: 'Cairo')),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 64,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: deals.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (ctx, idx) {
                              final d = deals[idx];
                              final isSelected = d.id == deal.id;
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  setState(() {
                                    _activeDealId = d.id;
                                    _currentImageIndex = 0;
                                    _selectedQuantity = 1;
                                    _isBookingOpen = false;
                                  });
                                },
                                child: Container(
                                  width: 175,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? theme.colorScheme.primary
                                            .withValues(alpha: 0.12)
                                        : theme.colorScheme.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.outlineVariant
                                              .withValues(alpha: 0.5),
                                      width: isSelected ? 1.8 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 48,
                                          height: 48,
                                          child: d.primaryImage.isNotEmpty
                                              ? AppImageCache.image(
                                                  url: d.primaryImage,
                                                  width: 48,
                                                  height: 48,
                                                  fit: BoxFit.cover,
                                                  errorWidget: (_, __, ___) =>
                                                      const Icon(
                                                          Icons
                                                              .inventory_2_outlined,
                                                          size: 20),
                                                )
                                              : const Icon(
                                                  Icons.inventory_2_outlined,
                                                  size: 20),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              d.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: isSelected
                                                    ? FontWeight.bold
                                                    : FontWeight.w600,
                                                fontFamily: 'Cairo',
                                                color: isSelected
                                                    ? theme.colorScheme.primary
                                                    : theme
                                                        .colorScheme.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Text(
                                                  '${d.dealPrice.toStringAsFixed(0)} ج',
                                                  style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF16A34A),
                                                      fontFamily: 'Cairo'),
                                                ),
                                                const Spacer(),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        Colors.amber.shade100,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4),
                                                  ),
                                                  child: Text(
                                                    '${d.currentCount}/${d.targetCount}',
                                                    style: TextStyle(
                                                        fontSize: 9,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: Colors
                                                            .amber.shade900,
                                                        fontFamily: 'Cairo'),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 1. تفاصيل الصفقة والمنتج
                _buildDealHeader(theme, deal),
                const SizedBox(height: 14),

                // 2. حالة حجز المستخدم إذا كان مشتركاً بالفعل
                if (userBooking != null) ...[
                  _buildUserClaimCodeCard(theme, deal, userBooking),
                  const SizedBox(height: 14),
                ] else if (_isBookingOpen) ...[
                  _buildBookingForm(theme, deal, uid),
                  const SizedBox(height: 14),
                ],

                // 3. أزرار الإجراءات
                if (userBooking == null && !_isBookingOpen) ...[
                  if (deal.isAvailableForBooking)
                    FilledButton.icon(
                      icon: const Icon(Icons.how_to_reg_rounded),
                      label: const Text(
                        'احجز حصتك الآن بسعر الجملة',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => setState(() => _isBookingOpen = true),
                    )
                  else ...[
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            const Color(0xFFD97706).withValues(alpha: 0.15),
                        foregroundColor: const Color(0xFFD97706),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => _requestReopenDeal(context, deal),
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(
                        'طلب فتح الصفقة من جديد (${deal.reopenRequestsCount} طلبات) 🔄',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                            fontSize: 13),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                ],

                // زر المشاركة مع الجيران عبر واتساب
                OutlinedButton.icon(
                  icon:
                      const Icon(Icons.share_rounded, color: Color(0xFF25D366)),
                  label: const Text(
                    'شارك مع جيرانك لتكتمل الصفقة 🔥',
                    style: TextStyle(
                      color: Color(0xFF1B4D3E),
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    side: BorderSide(
                        color: const Color(0xFF25D366).withValues(alpha: 0.6),
                        width: 1.5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _shareWithNeighbors(deal),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDealHeader(ThemeData theme, GroupDealModel deal) {
    final images = deal.allImages;
    final hasMultipleImages = images.length > 1;

    return Container(
      decoration: BoxDecoration(
        color:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasMultipleImages) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 160,
                width: double.infinity,
                child: AppImageCache.image(
                  url: images[_currentImageIndex.clamp(0, images.length - 1)],
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) =>
                      const Icon(Icons.inventory_2_outlined, size: 48),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final isSel = i == _currentImageIndex;
                  return GestureDetector(
                    onTap: () => setState(() => _currentImageIndex = i),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSel
                              ? const Color(0xFFD97706)
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: AppImageCache.image(
                          url: images[i],
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              const Icon(Icons.broken_image, size: 20),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Text(
              deal.title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo'),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '${deal.dealPrice.toStringAsFixed(0)} جنيه',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.primary,
                    fontFamily: 'Cairo',
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${deal.marketPrice.toStringAsFixed(0)} ج',
                  style: TextStyle(
                    fontSize: 12,
                    decoration: TextDecoration.lineThrough,
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFamily: 'Cairo',
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'وفر ${deal.savingsPerUnit.toStringAsFixed(0)} ج لكل ${deal.unitName} (خصم ${deal.discountPercentage}%)',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF16A34A),
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: deal.primaryImage.isNotEmpty
                        ? AppImageCache.image(
                            url: deal.primaryImage,
                            fit: BoxFit.cover,
                            width: 80,
                            height: 80,
                            errorWidget: (_, __, ___) => const Icon(
                                Icons.inventory_2_outlined,
                                size: 36),
                          )
                        : const Icon(Icons.inventory_2_outlined, size: 36),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deal.title,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo'),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '${deal.dealPrice.toStringAsFixed(0)} جنيه',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: theme.colorScheme.primary,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${deal.marketPrice.toStringAsFixed(0)} ج',
                            style: TextStyle(
                              fontSize: 12,
                              decoration: TextDecoration.lineThrough,
                              color: theme.colorScheme.onSurfaceVariant,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFF16A34A).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'وفر ${deal.savingsPerUnit.toStringAsFixed(0)} جنيه لكل ${deal.unitName} (خصم ${deal.discountPercentage}%)',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF16A34A),
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (deal.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              deal.description,
              style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFamily: 'Cairo'),
            ),
          ],
          const SizedBox(height: 12),
          // العداد ونسبة التقدم
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'المشتركون: ${deal.currentCount} من ${deal.targetCount}',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo'),
              ),
              Text(
                deal.remainingCount > 0
                    ? 'باقي ${deal.remainingCount} وتصل الشحنة'
                    : 'اكتملت الحصة المطلوبة ✅',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: deal.remainingCount > 0
                      ? const Color(0xFFD97706)
                      : const Color(0xFF16A34A),
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: deal.progressRatio,
              minHeight: 8,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(
                deal.progressRatio >= 1.0
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFD97706),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // شريط التفاعل الاجتماعي الحي (Live Social Proof Ticker)
          StreamBuilder<List<DealParticipantModel>>(
            stream: _service.watchParticipants(deal.id),
            builder: (context, snap) {
              final list = snap.data ?? [];
              if (list.isEmpty) return const SizedBox.shrink();
              final latest = list.first;
              // إخفاء اللقب لحماية الخصوصية
              final nameParts = latest.userName.trim().split(' ');
              final privacyName = nameParts.length > 1
                  ? '${nameParts[0]} ${nameParts[1][0]}.'
                  : latest.userName;

              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bolt_rounded,
                        size: 16, color: Color(0xFFD97706)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '🔥 آخر الحجوزات: حجز $privacyName (${latest.quantity} ${deal.unitName}) منذ قليل • باقي ${deal.remainingCount} وتصل الشحنة!',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF92400E),
                          fontFamily: 'Cairo',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // زر شير الصفقة مع جيرانك على واتساب بنقرة واحدة
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF16A34A), width: 1.2),
                foregroundColor: const Color(0xFF16A34A),
                padding: const EdgeInsets.symmetric(vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _shareWithNeighbors(deal),
              icon: const Icon(Icons.share_rounded, size: 17),
              label: const Text(
                'شير الصفقة مع جيرانك على واتساب 📲',
                style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserClaimCodeCard(
    ThemeData theme,
    GroupDealModel deal,
    DealParticipantModel booking,
  ) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFD97706).withValues(alpha: 0.15),
            theme.colorScheme.surface,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD97706), width: 1.8),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                booking.isDelivered
                    ? Icons.check_circle_rounded
                    : (booking.isConfirmedByAdmin
                        ? Icons.vpn_key_rounded
                        : Icons.pending_rounded),
                color: booking.isDelivered
                    ? const Color(0xFF16A34A)
                    : (booking.isConfirmedByAdmin
                        ? const Color(0xFFD97706)
                        : Colors.orange),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                booking.isDelivered
                    ? 'تم تسليم حصتك بنجاح ✅'
                    : (booking.isConfirmedByAdmin
                        ? 'حجزك مؤكد — كود الاستلام الخاص بك:'
                        : 'طلبك قيد المراجعة وتأكيد العربون ⏳'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: booking.isDelivered
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFB45309),
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // كود الـ 4 أرقام بالأرقام الكبيرة
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: const Color(0xFFD97706).withValues(alpha: 0.4),
                  width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < booking.claimCode.length; i++) ...[
                  Container(
                    width: 38,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFD97706)),
                    ),
                    child: Text(
                      booking.claimCode[i],
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ),
                  if (i < booking.claimCode.length - 1)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            booking.isDelivered
                ? 'استلمت: ${booking.quantity} ${deal.unitName} • شكراً لمشاركتك معنا!'
                : 'قدم هذا الكود المكون من 4 أرقام لمندوب القرية عند الاستلام لتأكيد الحصة.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
                fontFamily: 'Cairo'),
          ),
          const SizedBox(height: 8),

          // بطاقة إجمالي المبلغ الموفر للمستخدم بناءً على كمية الحجز
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF16A34A), Color(0xFF15803D)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.savings_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إجمالي المبلغ الموفر بحجزك: ${(booking.quantity * deal.savingsPerUnit).toStringAsFixed(0)} جنيه 🎉',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'حجزت ${booking.quantity} ${deal.unitName} (سعر السوق: ${(booking.quantity * deal.marketPrice).toStringAsFixed(0)} ج • سعر جملتك: ${(booking.quantity * deal.dealPrice).toStringAsFixed(0)} ج)',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10.5,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          // تفاصيل الحجز المالية للمشترك (بدون عربون - الدفع بالكامل عند الاستلام)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الحصة: ${booking.quantity} ${deal.unitName}',
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo'),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color:
                            theme.colorScheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        booking.statusLabelArabic,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'الإجمالي عند الاستلام: ${booking.totalAmount(deal.dealPrice).toStringAsFixed(0)} ج${booking.deliveryFee > 0 ? ' (شامل ${booking.deliveryFee.toStringAsFixed(0)} ج توصيل)' : ''}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                    fontFamily: 'Cairo',
                  ),
                ),
                if (booking.agentName.isNotEmpty) ...[
                  const Divider(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.delivery_dining_rounded,
                          size: 16, color: Color(0xFF16A34A)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'المندوب: ${booking.agentName} (${booking.agentPhone})',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      if (booking.agentPhone.isNotEmpty)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'اتصال بالمندوب',
                          icon: const Icon(Icons.call_rounded,
                              size: 18, color: Color(0xFF16A34A)),
                          onPressed: () => launchContactUrl(
                            Uri(scheme: 'tel', path: booking.agentPhone)
                                .toString(),
                            unavailable: 'لا يمكن الاتصال على هذا الجهاز.',
                            failed: 'تعذّر بدء المكالمة.',
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // زر طباعة ومشاركة الفاتورة للمشترك (بدون كود الاستلام)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => CommercialReceiptDialog.showDealReceipt(
              context,
              deal: deal,
              participant: booking,
            ),
            icon: const Icon(Icons.print_rounded,
                size: 16, color: Color(0xFF16A34A)),
            label: const Text(
              'طباعة ومشاركة فاتورة الحجز 🖨️',
              style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final wa = egyptianWhatsAppUrl('01032231330');
              if (wa != null) {
                launchContactUrl(
                  wa,
                  unavailable: 'واتساب غير متاح على هذا الجهاز.',
                  failed: 'تعذّر فتح واتساب.',
                );
              }
            },
            icon: const Icon(Icons.support_agent_rounded,
                size: 16, color: Color(0xFF128C7E)),
            label: const Text(
              'تواصل مع الإدارة (شكوى / تعديل) 01032231330',
              style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  fontWeight: FontWeight.bold),
            ),
          ),

          // إمكانية تعديل كمية الحجز أو طلب إلغائه قبل التسليم
          if (!booking.isTerminal && !deal.isCompleted && !deal.isExpired) ...[
            const SizedBox(height: 12),
            _buildBookingEditSection(theme, deal, booking),
          ],
        ],
      ),
    );
  }

  Widget _buildBookingEditSection(
    ThemeData theme,
    GroupDealModel deal,
    DealParticipantModel booking,
  ) {
    final currentQty = _editingQuantity ?? booking.quantity;
    final rawMax = booking.quantity + deal.remainingCount;
    final maxAllowed =
        deal.maxPerUser > 0 ? deal.maxPerUser.clamp(1, rawMax) : rawMax;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'تعديل كمية الحصة:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline,
                        color: Colors.red),
                    onPressed: currentQty > 1 && !_isSubmitting
                        ? () =>
                            setState(() => _editingQuantity = currentQty - 1)
                        : null,
                  ),
                  Text(
                    '$currentQty ${deal.unitName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline,
                        color: Color(0xFF16A34A)),
                    onPressed: (currentQty < maxAllowed) && !_isSubmitting
                        ? () =>
                            setState(() => _editingQuantity = currentQty + 1)
                        : null,
                  ),
                ],
              ),
            ],
          ),
          if (currentQty != booking.quantity) ...[
            const SizedBox(height: 6),
            Text(
              'المبلغ الموفر بالكمية الجديدة: ${(currentQty * deal.savingsPerUnit).toStringAsFixed(0)} جنيه (بدلاً من ${(booking.quantity * deal.savingsPerUnit).toStringAsFixed(0)} ج)',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF16A34A),
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 4),
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                backgroundColor:
                    const Color(0xFF16A34A).withValues(alpha: 0.15),
                foregroundColor: const Color(0xFF16A34A),
              ),
              onPressed: _isSubmitting
                  ? null
                  : () async {
                      setState(() => _isSubmitting = true);
                      try {
                        await _service.updateBookingQuantity(
                          dealId: deal.id,
                          participantId: booking.id,
                          oldQuantity: booking.quantity,
                          newQuantity: currentQty,
                          wasConfirmed: booking.isConfirmedByAdmin,
                        );
                        setState(() {
                          _editingQuantity = null;
                          _isSubmitting = false;
                        });
                        if (mounted) {
                          _messenger.showSnackBar(
                            const SnackBar(
                              content: Text('تم تعديل كمية الحجز بنجاح ✅',
                                  style: TextStyle(fontFamily: 'Cairo')),
                            ),
                          );
                        }
                      } catch (e) {
                        setState(() => _isSubmitting = false);
                        if (mounted) {
                          _messenger.showSnackBar(
                            SnackBar(
                                content: Text('تعذر تعديل الكمية: $e',
                                    style:
                                        const TextStyle(fontFamily: 'Cairo'))),
                          );
                        }
                      }
                    },
              child: Text(
                'حفظ تعديل الكمية ($currentQty ${deal.unitName})',
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                    fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 4),
          Center(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              icon: const Icon(Icons.cancel_outlined, size: 16),
              label: const Text('إلغاء الحجز بالكامل',
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
              onPressed: _isSubmitting
                  ? null
                  : () => _confirmUserCancellation(deal, booking),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmUserCancellation(
    GroupDealModel deal,
    DealParticipantModel booking,
  ) async {
    if (booking.isConfirmedByAdmin || booking.status == 'assigned') {
      final reasonCtrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('طلب إلغاء حجز قيد التجهيز ⚠️',
              style: TextStyle(fontFamily: 'Cairo')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'تم تأكيد تجهيز هذا الحجز أو توجيهه للمندوب بالفعل. يرجى كتابة سبب الإلغاء لإشعار الإدارة:',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'سبب الإلغاء *',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('تراجع')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.orange),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إرسال طلب الإلغاء'),
            ),
          ],
        ),
      );
      if (ok == true && mounted) {
        await _service.requestLateCancel(
          dealId: deal.id,
          participantId: booking.id,
          reason: reasonCtrl.text.trim().isEmpty
              ? 'طلب العميل إلغاء الحجز'
              : reasonCtrl.text.trim(),
        );
        if (mounted) {
          _messenger.showSnackBar(
            const SnackBar(
                content: Text('تم إرسال طلب الإلغاء للإدارة بنجاح',
                    style: TextStyle(fontFamily: 'Cairo'))),
          );
        }
      }
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إلغاء حجز الحصة',
            style: TextStyle(fontFamily: 'Cairo')),
        content: Text(
          'هل أنت متأكد من رغبتك في إلغاء حجز حصتك (${booking.quantity} ${deal.unitName})؟ سيتم إتاحة الحصة لأهالي القرية مجدداً وتعديل العدادات.',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('تراجع')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد الإلغاء',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() => _isSubmitting = true);
      try {
        await _service.cancelUserBooking(
          dealId: deal.id,
          participantId: booking.id,
          quantity: booking.quantity,
          wasConfirmed: booking.isConfirmedByAdmin,
        );
        setState(() {
          _isSubmitting = false;
          _isBookingOpen = false;
        });
        if (mounted) {
          _messenger.showSnackBar(
            const SnackBar(
                content: Text('تم إلغاء حجزك بنجاح',
                    style: TextStyle(fontFamily: 'Cairo'))),
          );
        }
      } catch (e) {
        setState(() => _isSubmitting = false);
        if (mounted) {
          _messenger.showSnackBar(
            SnackBar(
                content: Text('تعذر إلغاء الحجز: $e',
                    style: const TextStyle(fontFamily: 'Cairo'))),
          );
        }
      }
    }
  }

  Widget _buildBookingForm(ThemeData theme, GroupDealModel deal, String uid) {
    final deliveryFee = _deliveryOption == 'home' ? 10.0 : 0.0;
    final total = (_selectedQuantity * deal.dealPrice) + deliveryFee;
    final maxBookable = deal.maxPerUser > 0
        ? deal.maxPerUser.clamp(1, deal.remainingCount)
        : deal.remainingCount;

    return Container(
      decoration: BoxDecoration(
        color:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.3)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: Color(0xFFD97706)),
              const SizedBox(width: 8),
              const Text(
                'استمارة الاشتراك وحجز الحصة',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo'),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => setState(() {
                  _isBookingOpen = false;
                  _bookingStep = 0;
                  _submitError = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ServiceStepHeader(
            title: 'خطوات حجز الصفقة (${_bookingStep + 1} من 2)',
            accentColor: const Color(0xFFD97706),
            activeStep: _bookingStep,
            steps: const [
              'الحجز والاستلام',
              'البيانات والتأكيد',
            ],
          ),
          const SizedBox(height: 12),

          if (_bookingStep == 0) ...[
          // عداد الكمية
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'الكمية المطلوبة:',
                style:
                    TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove, size: 18),
                      onPressed: _selectedQuantity > 1
                          ? () => setState(() => _selectedQuantity--)
                          : null,
                    ),
                    Text(
                      '$_selectedQuantity ${deal.unitName}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add, size: 18),
                      onPressed: _selectedQuantity < maxBookable
                          ? () => setState(() => _selectedQuantity++)
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (deal.maxPerUser > 0) ...[
            const SizedBox(height: 4),
            Text(
              'الحد الأقصى المسموح لكل عميل: ${deal.maxPerUser} ${deal.unitName}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
                fontFamily: 'Cairo',
              ),
            ),
          ],
          const SizedBox(height: 12),

          // طريقة الاستلام والتوصيل
          const Text(
            'طريقة الاستلام والتوصيل:',
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'Cairo'),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('مقر التوزيع بالقرية (مجاناً)',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                selected: _deliveryOption == 'hub',
                onSelected: (_) => setState(() {
                  _deliveryOption = 'hub';
                  _submitError = null;
                }),
              ),
              ChoiceChip(
                label: const Text('توصيل للمنزل (+10 جنيه)',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                selected: _deliveryOption == 'home',
                onSelected: (_) => setState(() {
                  _deliveryOption = 'home';
                  _submitError = null;
                }),
              ),
            ],
          ),
          if (_deliveryOption == 'home') ...[
            const SizedBox(height: 10),
            TextField(
              controller: _deliveryAddressCtrl,
              decoration: InputDecoration(
                labelText: 'عنوان المنزل / علامة مميزة بالقرية',
                labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ],
          ] else ...[
          // الاسم
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              labelText: 'الاسم ثلاثي',
              labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 10),

          // رقم الهاتف
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'رقم الهاتف للتواصل وتأكيد الحجز',
              labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 12),

          // تأكيد الدفع عند الاستلام بدون عربون
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.25)),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_rounded,
                    size: 16, color: Color(0xFF16A34A)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'حجز مجاني بدون عربون — الدفع بالكامل عند الاستلام',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      color: Color(0xFF15803D),
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // الحسبة المالية للحجز
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFD97706).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: const Color(0xFFD97706).withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الحصة المحجوزة:',
                        style: TextStyle(fontSize: 11, fontFamily: 'Cairo')),
                    Text('$_selectedQuantity ${deal.unitName}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                            fontFamily: 'Cairo')),
                  ],
                ),
                const SizedBox(height: 4),
                if (_deliveryOption == 'home') ...[
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('رسوم التوصيل المنزلي:',
                          style: TextStyle(fontSize: 11, fontFamily: 'Cairo')),
                      Text('10 جنيه',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF16A34A),
                              fontFamily: 'Cairo')),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الإجمالي المطلوب عند الاستلام:',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo')),
                    Text('${total.toStringAsFixed(0)} جنيه',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: theme.colorScheme.primary,
                            fontFamily: 'Cairo')),
                  ],
                ),
              ],
            ),
          ),
          ],
          const SizedBox(height: 14),

          ServiceStepNavBar(
            currentStep: _bookingStep,
            totalSteps: 2,
            accentColor: const Color(0xFF16A34A),
            submitLabel: 'تأكيد الحجز وتوليد كود الاستلام 🔑',
            submitIcon: Icons.vpn_key_rounded,
            isSubmitting: _isSubmitting,
            errorMessage: _submitError,
            onBack: () => setState(() {
              _submitError = null;
              _bookingStep = 0;
            }),
            onNext: () {
              if (_deliveryOption == 'home' &&
                  _deliveryAddressCtrl.text.trim().isEmpty) {
                setState(() =>
                    _submitError = 'يرجى إدخال عنوان المنزل للتوصيل قبل المتابعة');
                return;
              }
              setState(() {
                _submitError = null;
                _bookingStep = 1;
              });
            },
            onSubmit: () => _submitBooking(deal, uid),
          ),
        ],
      ),
    );
  }

  Future<void> _submitBooking(GroupDealModel deal, String uid) async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();

    if (name.isEmpty || phone.isEmpty) {
      setState(() => _submitError = 'يرجى إدخال الاسم ورقم الهاتف لتأكيد الحجز');
      _messenger.showSnackBar(
        const SnackBar(
            content: Text('يرجى إدخال الاسم ورقم الهاتف لتأكيد الحجز')),
      );
      return;
    }

    if (_deliveryOption == 'home' && _deliveryAddressCtrl.text.trim().isEmpty) {
      setState(() => _submitError = 'يرجى إدخال عنوان المنزل للتوصيل');
      _messenger.showSnackBar(
        const SnackBar(content: Text('يرجى إدخال عنوان المنزل للتوصيل')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    try {
      final code = await _service.bookDeal(
        dealId: deal.id,
        userId: uid,
        userName: name,
        userPhone: phone,
        quantity: _selectedQuantity,
        paymentMethod: _paymentMethod,
        notes: _notesCtrl.text.trim(),
        deliveryOption: _deliveryOption,
        deliveryAddress:
            _deliveryOption == 'home' ? _deliveryAddressCtrl.text.trim() : '',
        deliveryFee: _deliveryOption == 'home' ? 10.0 : 0.0,
      );

      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isBookingOpen = false;
          _bookingStep = 0;
          _submitError = null;
        });

        _messenger.showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF16A34A),
            content: Text('تم تسجيل حجزك بنجاح! كود استلامك هو: $code'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _submitError = 'حدث خطأ أثناء الحجز: $e';
        });
        _messenger.showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء الحجز: $e')),
        );
      }
    }
  }
}
