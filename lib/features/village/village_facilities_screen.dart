import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/helpers.dart';
import '../../core/utils/launch_link.dart';
import '../../models/village_content_models.dart';
import '../../services/share_service.dart';
import '../../services/village_content_service.dart';
import '../../widgets/qurity_app_bar.dart';
import 'educational_institution_screen.dart';
import 'specialized_facility_screen.dart';
import 'village_content_admin.dart';
import 'youth_center_screen.dart';

/// بيانات المنشأة الأساسية الثابتة في قرية أبودشيشة
class FacilityInfo {
  final String id;
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final Color color;
  final List<String> services;
  final String workingHours;
  final String location;
  final String phone;
  final String typeKey;

  const FacilityInfo({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.color,
    required this.services,
    required this.workingHours,
    required this.location,
    required this.phone,
    required this.typeKey,
  });
}

/// قائمة المنشآت الثمانية المعتمدة لقرية أبودشيشة
const List<FacilityInfo> kVillageFacilities = [
  FacilityInfo(
    id: 'youth_center',
    title: 'مركز الشباب',
    subtitle: 'أنشطة رياضية وثقافية',
    description:
        'مركز شباب قرية أبودشيشة، الملاذ الرياضي والثقافي لشباب وأشبال القرية، يضم ملاعب لممارسة كرة القدم والأنشطة الرياضية، وينظم الدورات والمسابقات الثقافية والاجتماعية على مدار العام.',
    icon: Icons.sports_soccer_rounded,
    color: Color(0xFF2E7D32),
    typeKey: InstitutionType.youth,
    services: [
      'تنظيم الدورات الرمضانية والبطولات الرياضية',
      'تدريب فرق كرة القدم للناشئين والشباب',
      'ندوات توعوية وأنشطة ثقافية واجتماعية',
      'استضافة الفعاليات والمبادرات الشبابية بالقرية',
    ],
    workingHours: 'يومياً: ٨:٠٠ ص - ١٠:٠٠ م',
    location: 'قرية أبودشيشة - المنطقة الرياضية',
    phone: '',
  ),
  FacilityInfo(
    id: 'mosques',
    title: 'مساجد القرية',
    subtitle: 'بيوت الله ومجالس الذكر',
    description:
        'مساجد ومصليات قرية أبودشيشة، منارات الهدى والسكينة والعبادة، تقام فيها الصلوات الخمس والجمعة، وحلقات تحفيظ القرآن ودروس العلم، وملتقيات الخير والمواساة لأهل القرية.',
    icon: Icons.mosque_rounded,
    color: Color(0xFF00897B),
    typeKey: InstitutionType.mosque,
    services: [
      'إقامة الصلوات الخمس وصلاة الجمعة والتراويح',
      'دروس الوعظ والإرشاد وخطب الجمعة المعتمدة',
      'مكاتب وحلقات تحفيظ القرآن الكريم للأطفال',
      'مصليات العيدين والأنشطة الدينية والمجتمعية',
    ],
    workingHours: 'مفتوحة طوال اليوم لأوقات الصلوات',
    location: 'موزعة في كافة أنحاء وأحياء قرية أبودشيشة',
    phone: '',
  ),
  FacilityInfo(
    id: 'schools',
    title: 'مدارس القرية',
    subtitle: 'التعليم العام والأساسي',
    description:
        'مدارس التعليم العام والأساسي بقرية أبودشيشة، تشتمل على المدارس الابتدائية والإعدادية لتعليم أبناء وبنات القرية، وترعى الأنشطة المدرسية والتعليمية والمسابقات التربوية.',
    icon: Icons.school_rounded,
    color: Color(0xFF0277BD),
    typeKey: InstitutionType.schools,
    services: [
      'التعليم الابتدائي والإعدادي المعتمد',
      'تسجيل وقبول التلاميذ الجدد ورياض الأطفال',
      'رعاية الموهوبين والأنشطة الرياضية والمدرسية',
      'مجموعات التقوية المدرسية ودعم الطلاب',
      'مجالس الآباء والمعلمين لتعزيز التواصل المجتمعي',
    ],
    workingHours: 'خلال العام الدراسي: ٧:٣٠ ص - ٢:٠٠ م',
    location: 'قرية أبودشيشة - مجمع المدارس',
    phone: '',
  ),
  FacilityInfo(
    id: 'azhar_institutes',
    title: 'المعاهد الدينية',
    subtitle: 'التعليم الأزهري الشريف',
    description:
        'المعاهد الأزهرية ومكاتب تحفيظ القرآن الكريم بقرية أبودشيشة، تخرّج أجيالاً حافظين لكتاب الله متسلحين بالعلوم الشرعية والعربية والعلوم العامة على منهج الأزهر الشريف الوسطي المستنير.',
    icon: Icons.menu_book_rounded,
    color: Color(0xFF00695C),
    typeKey: InstitutionType.azhar,
    services: [
      'التعليم الأزهري (الابتدائي والإعدادي)',
      'تحفيظ وتجويد القرآن الكريم والحديث النبوي الشريف',
      'تدريس العلوم الشرعية والعربية واللغات',
      'المسابقات السنوية في حفظ وتلاوة كتاب الله',
    ],
    workingHours: 'الأحد - الخميس: ٧:٣٠ ص - ٢:٠٠ م',
    location: 'قرية أبودشيشة - مجمع المعاهد الأزهرية',
    phone: '',
  ),
  FacilityInfo(
    id: 'agricultural_coop',
    title: 'الجمعية الزراعية',
    subtitle: 'خدمات الفلاح ومستلزمات الإنتاج',
    description:
        'الجمعية التعاونية الزراعية بقرية أبودشيشة، مظلة المزارع والفلاح، توفر الأسمدة الزراعية المدعمة، وبطاقات الحيازة الإلكترونية (كارت الفلاح)، وتقدم الإرشاد الزراعي لمكافحة الآفات وتحسين الإنتاجية.',
    icon: Icons.agriculture_rounded,
    color: Color(0xFFEF6C00),
    typeKey: InstitutionType.agri,
    services: [
      'توزيع حصص الأسمدة المدعومة للمزارعين',
      'إصدار وتجديد وتسليم كارت الفلاح الذكي',
      'توفير التقاوي المعتمدة والمبيدات الحشرية الآمنة',
      'حصر المساحات المنزرعة وتسجيل الحيازات الزراعية',
      'الإرشاد الزراعي الدوري للمحاصيل الشتوية والصيفية',
    ],
    workingHours: 'السبت - الخميس: ٨:٠٠ ص - ٢:٠٠ م',
    location: 'قرية أبودشيشة - وسط القرية بجوار الأراضي الزراعية',
    phone: '',
  ),
  FacilityInfo(
    id: 'health_unit',
    title: 'الوحدة الصحية',
    subtitle: 'رعاية صحية وطب أسرة',
    description:
        'الوحدة الصحية لقرية أبودشيشة، تقدم خدمات الرعاية الصحية الأولية والتطعيمات الدورية للأطفال ومتابعة الحوامل وصرف الأدوية الأساسية والمبادرات الرئاسية الصحية لأهالي القرية.',
    icon: Icons.local_hospital_rounded,
    color: Color(0xFFC62828),
    typeKey: InstitutionType.health,
    services: [
      'التطعيمات الدورية الإلزامية للأطفال وحديثي الولادة',
      'متابعة صحة ورعاية السيدات الحوامل والولادة',
      'صرف الألبان المدعمة والأدوية الأساسية',
      'مبادرات فحص الأمراض المزمنة وصحة المرأة والاعتلال الكلوي',
      'خدمات الإسعاف الأولي والعيادات العامة',
    ],
    workingHours: 'السبت - الخميس: ٨:٠٠ ص - ٢:٠٠ م (طوارئ على مدار الساعة)',
    location: 'قرية أبودشيشة - بجوار الكوبري وطريق القرية الرئيسي',
    phone: '',
  ),
  FacilityInfo(
    id: 'post_office',
    title: 'مكتب البريد',
    subtitle: 'خدمات بريدية وحكومية ومالية',
    description:
        'مكتب بريد قرية أبودشيشة، يقدم كافة المعاملات المالية والبريدية، وصرف المعاشات وتكافل وكرامة، وفتح حسابات التوفير، ودفع فواتير الخدمات العامة واستخراج بطاقات الدفع الإلكتروني.',
    icon: Icons.local_post_office_rounded,
    color: Color(0xFF1565C0),
    typeKey: InstitutionType.post,
    services: [
      'صرف المعاشات الشهرية ومعاشات تكافل وكرامة',
      'خدمات حسابات التوفير والإيداع والسحب البريدي',
      'إرسال واستلام الحوالات المالية الفورية والفورية الدولية',
      'سداد فواتير الكهرباء والغاز والمياه وشحن الكروت',
      'إرسال واستقبال الطرود والخطابات المسجلة',
    ],
    workingHours: 'الأحد - الخميس: ٨:٠٠ ص - ٣:٠٠ م',
    location: 'قرية أبودشيشة - الشارع العام',
    phone: '16789',
  ),
  FacilityInfo(
    id: 'awqaf_office',
    title: 'مكتب الأوقاف',
    subtitle: 'إدارة الشؤون الدينية والمساجد',
    description:
        'مكتب شؤون الأوقاف المسؤول عن رعاية وإشراف مساجد القرية وملحقاتها، ومتابعة الأئمة والخطباء ومقيمي الشعائر، وتنظيم القوافل والدروس الدعوية وتوثيق الوقف الخيري.',
    icon: Icons.account_balance_rounded,
    color: Color(0xFF6A1B9A),
    typeKey: InstitutionType.awqaf,
    services: [
      'الإشراف الدعوي والإداري على مساجد القرية',
      'تنظيم قوافل الوعظ والخطابة للأئمة والعلماء',
      'توفير احتياجات المساجد وصيانتها بالتنسيق مع الوزارة',
      'تسجيل ومتابعة مكاتب تحفيظ القرآن المعتمدة بالأوقاف',
    ],
    workingHours: 'الأحد - الخميس: ٨:٣٠ ص - ٢:٠٠ م',
    location: 'قرية أبودشيشة - مكتب التفتيش الوقفي',
    phone: '',
  ),
];

/// بوابة «منشآت القرية» — شبكة أيقونات عصرية 2×4 بخلفيات صور المنشآت المرفوعة من لوحة التحكم
class VillageFacilitiesScreen extends StatefulWidget {
  const VillageFacilitiesScreen({
    super.key,
    this.firestoreOverride,
    this.isAdminOverride,
  });

  final FirebaseFirestore? firestoreOverride;
  final bool? isAdminOverride;

  @override
  State<VillageFacilitiesScreen> createState() =>
      _VillageFacilitiesScreenState();
}

class _VillageFacilitiesScreenState extends State<VillageFacilitiesScreen> {
  late final FirebaseFirestore? _db = _initFirestore();
  final TextEditingController _searchController = TextEditingController();
  bool _isAdmin = false;
  String _searchQuery = '';

  FirebaseFirestore? _initFirestore() {
    if (widget.firestoreOverride != null) return widget.firestoreOverride;
    try {
      if (Firebase.apps.isNotEmpty) return FirebaseFirestore.instance;
    } catch (_) {}
    return null;
  }

  @override
  void initState() {
    super.initState();
    _checkAdmin();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _checkAdmin() async {
    if (widget.isAdminOverride != null) {
      setState(() => _isAdmin = widget.isAdminOverride!);
      return;
    }
    try {
      final ok = await canManageVillageContent();
      if (mounted) setState(() => _isAdmin = ok);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final metaStream = _db?.collection('village_institutions').snapshots();

    return Scaffold(
      appBar: QurityAppBar(
        title: 'منشآت القرية',
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'إدارة صور خلفيات المنشآت',
              icon: const Icon(Icons.add_photo_alternate_rounded),
              onPressed: () =>
                  openFacilityCoverPhotosSheet(context, firestore: _db),
            ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: metaStream,
        builder: (context, snap) {
          if (snap.hasError) {
            return _FacilitiesErrorState(onRetry: () => setState(() {}));
          }

          final coverByFacilityId = <String, String>{};
          final iconByFacilityId = <String, String>{};
          if (snap.hasData) {
            for (final doc in snap.data!.docs) {
              if (doc.id.startsWith('facility_meta_')) {
                final fid = doc.id.substring('facility_meta_'.length);
                final data = doc.data();
                final cover = (data['imageUrl'] as String? ?? '').trim();
                final icon = (data['iconImageUrl'] as String? ?? '').trim();
                if (cover.isNotEmpty) coverByFacilityId[fid] = cover;
                if (icon.isNotEmpty) iconByFacilityId[fid] = icon;
              }
            }
          }

          final query = _searchQuery.trim().toLowerCase();
          final visibleFacilities = query.isEmpty
              ? kVillageFacilities
              : kVillageFacilities.where((facility) {
                  final searchable = [
                    facility.title,
                    facility.subtitle,
                    facility.description,
                    ...facility.services,
                  ].join(' ').toLowerCase();
                  return searchable.contains(query);
                }).toList(growable: false);

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: _FacilitiesIntroCard(
                    totalCount: kVillageFacilities.length,
                    visibleCount: visibleFacilities.length,
                    isAdmin: _isAdmin,
                    onManagePhotos: () => openFacilityCoverPhotosSheet(
                      context,
                      firestore: _db,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    controller: _searchController,
                    textDirection: TextDirection.rtl,
                    textInputAction: TextInputAction.search,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن منشأة أو خدمة...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'مسح البحث',
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                      filled: true,
                      fillColor: isDark
                          ? theme.colorScheme.surfaceContainerHighest
                          : theme.colorScheme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = visibleFacilities[index];
                      return _FacilityGridTile(
                        facility: item,
                        index: index,
                        coverImageUrl: coverByFacilityId[item.id] ?? '',
                        iconImageUrl: iconByFacilityId[item.id] ?? '',
                        isAdmin: _isAdmin,
                        onEditCover: _isAdmin
                            ? () => openFacilityCoverPhotosSheet(
                                  context,
                                  firestore: _db,
                                  focusFacilityId: item.id,
                                )
                            : null,
                      );
                    },
                    childCount: visibleFacilities.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.08,
                  ),
                ),
              ),
              if (visibleFacilities.isEmpty)
                SliverToBoxAdapter(
                  child: _FacilitiesEmptyState(
                    query: _searchQuery,
                    onClear: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FacilitiesIntroCard extends StatelessWidget {
  const _FacilitiesIntroCard({
    required this.totalCount,
    required this.visibleCount,
    required this.isAdmin,
    required this.onManagePhotos,
  });

  final int totalCount;
  final int visibleCount;
  final bool isAdmin;
  final VoidCallback onManagePhotos;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primary,
            Color.lerp(theme.colorScheme.primary, theme.colorScheme.tertiary,
                    .5) ??
                theme.colorScheme.primary,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: .22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.domain_rounded,
                    color: Colors.white, size: 25),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'منشآت القرية',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 19,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'صروح ومنشآت قرية أبودشيشة',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'دليل مختصر للوصول إلى مرافق القرية وخدماتها',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isAdmin)
                IconButton(
                  tooltip: 'إدارة صور المنشآت',
                  onPressed: onManagePhotos,
                  icon: const Icon(Icons.photo_library_rounded,
                      color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _IntroMetric(
                value: '$visibleCount',
                label:
                    visibleCount == totalCount ? 'منشأة متاحة' : 'نتيجة البحث',
              ),
              const SizedBox(width: 8),
              const _IntroMetric(value: 'متنوعة', label: 'مجالات خدمية'),
              const SizedBox(width: 8),
              const _IntroMetric(value: '24/7', label: 'وصول للدليل'),
            ],
          ),
        ],
      ),
    );
  }
}

class _IntroMetric extends StatelessWidget {
  const _IntroMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: Colors.white.withValues(alpha: .14)),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _FacilitiesEmptyState extends StatelessWidget {
  const _FacilitiesEmptyState({required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 40),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded,
              size: 48, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 10),
          const Text('لا توجد منشأة مطابقة للبحث',
              style: TextStyle(fontWeight: FontWeight.w800)),
          if (query.trim().isNotEmpty) ...[
            const SizedBox(height: 5),
            Text('جرّب كلمة أقصر أو امسح البحث لرؤية الدليل كاملاً',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.clear_rounded, size: 18),
              label: const Text('مسح البحث'),
            ),
          ],
        ],
      ),
    );
  }
}

class _FacilitiesErrorState extends StatelessWidget {
  const _FacilitiesErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded,
                size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 10),
            const Text('تعذر تحميل صور المنشآت',
                style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
                'يمكنك المحاولة مرة أخرى، وسيظل الدليل متاحاً عند عودة الاتصال.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

/// نافذة إدارة صور خلفيات منشآت القرية الثماني من لوحة التحكم أو صفحة المنشآت.
Future<void> openFacilityCoverPhotosSheet(
  BuildContext context, {
  FirebaseFirestore? firestore,
  String? focusFacilityId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _FacilityCoverPhotosAdminSheet(
      firestore: firestore ?? FirebaseFirestore.instance,
      focusFacilityId: focusFacilityId,
    ),
  );
}

class _FacilityCoverPhotosAdminSheet extends StatefulWidget {
  const _FacilityCoverPhotosAdminSheet({
    required this.firestore,
    this.focusFacilityId,
  });

  final FirebaseFirestore firestore;
  final String? focusFacilityId;

  @override
  State<_FacilityCoverPhotosAdminSheet> createState() =>
      _FacilityCoverPhotosAdminSheetState();
}

class _FacilityCoverPhotosAdminSheetState
    extends State<_FacilityCoverPhotosAdminSheet> {
  String? _uploadingId;

  Future<void> _pickAndUpload(
      FacilityInfo facility, String field, String label) async {
    setState(() => _uploadingId = facility.id);
    try {
      final url = await pickAndUploadImage(context);
      if (url != null && url.isNotEmpty) {
        await widget.firestore
            .collection('village_institutions')
            .doc('facility_meta_${facility.id}')
            .set({
          field: url,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        if (mounted) {
          AppHelpers.showToast('تم تحديث $label ${facility.title} ✅');
        }
      }
    } catch (e) {
      if (mounted) AppHelpers.showToast('تعذر رفع الصورة: $e');
    } finally {
      if (mounted) setState(() => _uploadingId = null);
    }
  }

  Future<void> _removePhoto(FacilityInfo facility) async {
    await widget.firestore
        .collection('village_institutions')
        .doc('facility_meta_${facility.id}')
        .set({
      'imageUrl': '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (mounted) AppHelpers.showToast('تمت إزالة صورة ${facility.title}');
  }

  @override
  Widget build(BuildContext context) {
    final ordered = [...kVillageFacilities];
    if (widget.focusFacilityId != null) {
      ordered.sort((a, b) {
        if (a.id == widget.focusFacilityId) return -1;
        if (b.id == widget.focusFacilityId) return 1;
        return 0;
      });
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollCtrl) =>
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: widget.firestore.collection('village_institutions').snapshots(),
        builder: (context, snap) {
          final coverUrls = <String, String>{};
          final iconUrls = <String, String>{};
          if (snap.hasData) {
            for (final d in snap.data!.docs) {
              if (d.id.startsWith('facility_meta_')) {
                final fid = d.id.substring('facility_meta_'.length);
                final data = d.data();
                final cover = (data['imageUrl'] as String? ?? '').trim();
                final icon = (data['iconImageUrl'] as String? ?? '').trim();
                if (cover.isNotEmpty) coverUrls[fid] = cover;
                if (icon.isNotEmpty) iconUrls[fid] = icon;
              }
            }
          }

          return ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Row(
                children: [
                  const Icon(Icons.photo_library_rounded,
                      color: Color(0xFF15803D)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'إدارة صور خلفيات منشآت القرية',
                      style: TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'تظهر الصورة المرفوعة كخلفية عصرية لزر المنشأة في صفحة «منشآت القرية».',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              ...ordered.map((f) {
                final coverUrl = coverUrls[f.id] ?? '';
                final iconUrl = iconUrls[f.id] ?? '';
                final busy = _uploadingId == f.id;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: iconUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: iconUrl,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                            )
                          : Container(
                              width: 52,
                              height: 52,
                              color: f.color.withValues(alpha: 0.14),
                              child: Icon(f.icon, color: f.color),
                            ),
                    ),
                    title: Text(f.title,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                      iconUrl.isNotEmpty || coverUrl.isNotEmpty
                          ? 'الأيقونة: ${iconUrl.isNotEmpty ? 'مرفوعة' : 'افتراضية'} • التفاصيل: ${coverUrl.isNotEmpty ? 'مرفوعة' : 'افتراضية'}'
                          : 'بدون صور مخصصة',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: iconUrl.isNotEmpty || coverUrl.isNotEmpty
                            ? const Color(0xFF16A34A)
                            : Colors.grey,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (coverUrl.isNotEmpty)
                          IconButton(
                            tooltip: 'إزالة الصورة',
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red, size: 20),
                            onPressed: busy ? null : () => _removePhoto(f),
                          ),
                        IconButton.filledTonal(
                          tooltip: 'تغيير أيقونة ${f.title}',
                          onPressed: busy
                              ? null
                              : () =>
                                  _pickAndUpload(f, 'iconImageUrl', 'أيقونة'),
                          icon: const Icon(Icons.account_circle_rounded,
                              size: 18),
                        ),
                        const SizedBox(width: 4),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: f.color,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                          ),
                          onPressed: busy
                              ? null
                              : () => _pickAndUpload(
                                  f, 'imageUrl', 'صورة التفاصيل'),
                          icon: busy
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.upload_rounded, size: 16),
                          label: Text(
                              coverUrl.isNotEmpty
                                  ? 'تغيير التفاصيل'
                                  : 'صورة التفاصيل',
                              style: const TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

/// بطاقة المنشأة العصرية في الشبكة 2×4 (تدعم خلفية الصورة المدخلة من لوحة التحكم)
class _FacilityGridTile extends StatelessWidget {
  const _FacilityGridTile({
    required this.facility,
    required this.index,
    required this.coverImageUrl,
    required this.iconImageUrl,
    required this.isAdmin,
    this.onEditCover,
  });

  final FacilityInfo facility;
  final int index;
  final String coverImageUrl;
  final String iconImageUrl;
  final bool isAdmin;
  final VoidCallback? onEditCover;

  @override
  Widget build(BuildContext context) {
    final color = facility.color;
    final hasPhoto = coverImageUrl.isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('facility-tile-${facility.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => switch (facility.id) {
                'youth_center' => const YouthCenterScreen(),
                'schools' ||
                'azhar_institutes' =>
                  EducationalInstitutionScreen(facility: facility),
                _ => SpecializedFacilityScreen(facility: facility),
              },
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: hasPhoto ? 0.28 : 0.16),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasPhoto)
                CachedNetworkImage(
                  imageUrl: coverImageUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => ColoredBox(
                    color: color,
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                  errorWidget: (context, url, error) => DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          color,
                          Color.lerp(color, Colors.black, 0.34) ?? color,
                        ],
                      ),
                    ),
                    child: Center(
                      child: Icon(facility.icon,
                          size: 72, color: Colors.white.withValues(alpha: .16)),
                    ),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        color,
                        Color.lerp(color, Colors.black, 0.34) ?? color,
                      ],
                    ),
                  ),
                ),
              // تدرج سينمائي يضمن وضوح النص فوق أي صورة أو خلفية
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: hasPhoto ? 0.14 : 0.04),
                      Colors.black.withValues(alpha: hasPhoto ? 0.84 : 0.42),
                    ],
                  ),
                ),
              ),
              if (!hasPhoto)
                Positioned(
                  left: -14,
                  bottom: 18,
                  child: Icon(
                    facility.icon,
                    size: 92,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: iconImageUrl.trim().isNotEmpty
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: iconImageUrl,
                                    width: 30,
                                    height: 30,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => Icon(
                                      facility.icon,
                                      size: 22,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              : Icon(
                                  facility.icon,
                                  size: 22,
                                  color: Colors.white,
                                ),
                        ),
                        const Spacer(),
                        if (isAdmin && onEditCover != null)
                          Material(
                            color: Colors.black.withValues(alpha: 0.4),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: onEditCover,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.camera_alt_rounded,
                                  size: 15,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      facility.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      facility.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.86),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'استكشف المنشأة',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 9,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 250.ms, delay: (index * 40).ms).slideY(
          begin: 0.06,
          end: 0,
          duration: 250.ms,
          curve: Curves.easeOutQuad,
        );
  }
}

/// شاشة تفاصيل المنشأة مع إمكانية تعديل بياناتها وإدارة سجلاتها المخصصة
class FacilityDetailScreen extends StatefulWidget {
  const FacilityDetailScreen({super.key, required this.facility});

  final FacilityInfo facility;

  @override
  State<FacilityDetailScreen> createState() => _FacilityDetailScreenState();
}

class _FacilityDetailScreenState extends State<FacilityDetailScreen> {
  VillageContentService? _service;
  Stream<List<VillageInstitution>>? _institutionsStream;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _metaStream;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    try {
      _service = VillageContentService();
      _institutionsStream = _service!.watchInstitutions();
      _metaStream = FirebaseFirestore.instance
          .collection('village_institutions')
          .doc('facility_meta_${widget.facility.id}')
          .snapshots();
      _checkAdmin();
    } catch (_) {
      // Safe fallback when running in tests without initialized Firebase
    }
  }

  Future<void> _checkAdmin() async {
    try {
      final admin = await canManageVillageContent();
      if (mounted) setState(() => _isAdmin = admin);
    } catch (_) {}
  }

  Future<void> _openFacilityEditSheet({
    required String currentDesc,
    required String currentLocation,
    required String currentHours,
    required String currentPhone,
    required String currentSupervisor,
    required List<String> currentServices,
    required String currentImage,
  }) async {
    final f = widget.facility;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: _FacilityEditForm(
            facility: f,
            initialDesc: currentDesc,
            initialLocation: currentLocation,
            initialHours: currentHours,
            initialPhone: currentPhone,
            initialSupervisor: currentSupervisor,
            initialServices: currentServices,
            initialImage: currentImage,
          ),
        ),
      ),
    );
  }

  Future<void> _openRecordFormSheet([VillageInstitution? editing]) async {
    final f = widget.facility;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: _FacilityRecordForm(
            facility: f,
            editing: editing,
          ),
        ),
      ),
    );
  }

  void _showRecordDetail(VillageInstitution item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _FacilityRecordDetailSheet(
        facility: widget.facility,
        item: item,
        isAdmin: _isAdmin,
        onEdit: () {
          Navigator.pop(ctx);
          _openRecordFormSheet(item);
        },
        onDelete: () async {
          Navigator.pop(ctx);
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('تأكيد الحذف'),
              content: Text('هل أنت متأكد من حذف «${item.name}» نهائياً؟'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('حذف'),
                ),
              ],
            ),
          );
          if (ok == true) {
            await _service?.deleteDoc('village_institutions', item.id);
            if (mounted) AppHelpers.showToast('تم حذف السجل بنجاح');
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final f = widget.facility;
    final color = f.color;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _metaStream,
      builder: (context, metaSnap) {
        final metaData = metaSnap.data?.data();

        final desc =
            (metaData?['description'] as String?)?.trim().isNotEmpty == true
                ? (metaData!['description'] as String).trim()
                : f.description;
        final loc =
            (metaData?['location'] as String?)?.trim().isNotEmpty == true
                ? (metaData!['location'] as String).trim()
                : f.location;
        final hours =
            (metaData?['workingHours'] as String?)?.trim().isNotEmpty == true
                ? (metaData!['workingHours'] as String).trim()
                : f.workingHours;
        final phone = (metaData?['phone'] as String?)?.trim().isNotEmpty == true
            ? (metaData!['phone'] as String).trim()
            : f.phone;
        final supervisor = (metaData?['supervisor'] as String?)?.trim() ?? '';
        final imageUrl = (metaData?['imageUrl'] as String?)?.trim() ?? '';
        final rawServices = metaData?['services'] as List<dynamic>?;
        final services = (rawServices != null && rawServices.isNotEmpty)
            ? rawServices.map((e) => e.toString()).toList()
            : f.services;

        return Scaffold(
          appBar: QurityAppBar(
            title: f.title,
            actions: [
              if (_isAdmin) ...[
                IconButton(
                  tooltip: 'تعديل محتوى وبيانات ${f.title}',
                  icon:
                      const Icon(Icons.edit_note_rounded, color: Colors.amber),
                  onPressed: () => _openFacilityEditSheet(
                    currentDesc: desc,
                    currentLocation: loc,
                    currentHours: hours,
                    currentPhone: phone,
                    currentSupervisor: supervisor,
                    currentServices: services,
                    currentImage: imageUrl,
                  ),
                ),
                IconButton(
                  tooltip: 'إضافة سجل جديد في ${f.title}',
                  icon: const Icon(Icons.add_circle_outline_rounded,
                      color: Colors.amber),
                  onPressed: () => _openRecordFormSheet(),
                ),
              ],
              IconButton(
                tooltip: 'مشاركة بيانات المنشأة',
                icon: const Icon(Icons.share_rounded),
                onPressed: () {
                  final body = [
                    f.subtitle,
                    '📍 الموقع: $loc',
                    '⏰ مواعيد العمل: $hours',
                    if (phone.isNotEmpty) '📞 الهاتف: $phone',
                    if (supervisor.isNotEmpty) '👤 المشرف: $supervisor',
                    '',
                    desc,
                    '',
                    'تطبيق قرية أبودشيشة',
                  ].join('\n');
                  ShareService.shareText(
                    title: 'منشآت قرية أبودشيشة - ${f.title}',
                    body: body,
                    imageUrls: imageUrl.isNotEmpty ? [imageUrl] : const [],
                  );
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
            children: [
              // البطاقة العلوية الكبرى
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: isDark ? 0.35 : 0.14),
                      color.withValues(alpha: isDark ? 0.15 : 0.04),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: color.withValues(alpha: 0.3),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(f.icon, size: 36, color: Colors.white),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            f.subtitle,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'قرية أبودشيشة',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                              ),
                              if (supervisor.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'إشراف: $supervisor',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              if (imageUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    height: 170,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // بطاقة النبذة التعريفية
              _buildInfoSection(
                theme: theme,
                title: 'نبذة عن المنشأة',
                icon: Icons.info_outline_rounded,
                color: color,
                child: Text(
                  desc,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.65,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // بطاقة معلومات الاتصال ومواعيد العمل
              _buildInfoSection(
                theme: theme,
                title: 'بيانات الخدمة والموقع',
                icon: Icons.place_rounded,
                color: color,
                child: Column(
                  children: [
                    _buildDataRow(
                      icon: Icons.location_on_outlined,
                      color: color,
                      label: 'الموقع داخل القرية',
                      value: loc,
                    ),
                    const Divider(height: 18),
                    _buildDataRow(
                      icon: Icons.access_time_rounded,
                      color: color,
                      label: 'مواعيد العمل الرسمية',
                      value: hours,
                    ),
                    if (phone.isNotEmpty) ...[
                      const Divider(height: 18),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.phone_rounded,
                                size: 16, color: color),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'رقم التواصل / الخط الساخن',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey,
                                  ),
                                ),
                                Text(
                                  phone,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: color,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _callPhone(phone),
                            icon: const Icon(Icons.call_rounded, size: 16),
                            label: const Text('اتصال',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // الخدمات المقدمة
              _buildInfoSection(
                theme: theme,
                title: 'أبرز الخدمات والأنشطة',
                icon: Icons.checklist_rounded,
                color: color,
                child: Column(
                  children: [
                    for (final s in services) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                s,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // السجلات والوحدات المسجلة في قاعدة بيانات المنشآت لهذا القسم
              if (_institutionsStream != null)
                StreamBuilder<List<VillageInstitution>>(
                  stream: _institutionsStream,
                  builder: (context, snap) {
                    if (!snap.hasData) return const SizedBox.shrink();
                    final all = snap.data!;
                    final matched = all
                        .where((item) =>
                            item.type == f.typeKey &&
                            !item.id.startsWith('facility_meta_'))
                        .toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.list_alt_rounded,
                                color: color, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'السجلات والوحدات التابعة (${matched.length})',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                color: color,
                              ),
                            ),
                            const Spacer(),
                            if (_isAdmin)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: color,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                ),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('إضافة سجل',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800)),
                                onPressed: () => _openRecordFormSheet(),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (matched.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: color.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.folder_open_rounded,
                                    size: 32,
                                    color: color.withValues(alpha: 0.6)),
                                const SizedBox(height: 6),
                                Text(
                                  'لا توجد سجلات مضافة حالياً في ${f.title}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (_isAdmin) ...[
                                  const SizedBox(height: 8),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: color,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 6),
                                    ),
                                    onPressed: () => _openRecordFormSheet(),
                                    icon:
                                        const Icon(Icons.add_rounded, size: 16),
                                    label: const Text('إضافة أول سجل الآن',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          for (final item in matched) ...[
                            Card(
                              elevation: 1,
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: color.withValues(alpha: 0.25),
                                  width: 1.1,
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => _showRecordDetail(item),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      if (item.imageUrl.isNotEmpty)
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: CachedNetworkImage(
                                            imageUrl: item.imageUrl,
                                            width: 56,
                                            height: 56,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) =>
                                                Container(
                                              width: 56,
                                              height: 56,
                                              color:
                                                  color.withValues(alpha: 0.1),
                                              child: Icon(f.icon,
                                                  color: color, size: 24),
                                            ),
                                          ),
                                        )
                                      else
                                        Container(
                                          width: 56,
                                          height: 56,
                                          decoration: BoxDecoration(
                                            color:
                                                color.withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(f.icon,
                                              color: color, size: 26),
                                        ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14,
                                              ),
                                            ),
                                            if (item.supervisor.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                item.supervisor,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: color,
                                                ),
                                              ),
                                            ],
                                            if (item.stage.isNotEmpty ||
                                                item.location.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  if (item
                                                      .stage.isNotEmpty) ...[
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: color.withValues(
                                                            alpha: 0.10),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      child: Text(
                                                        item.stage,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: color,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                  ],
                                                  if (item.location.isNotEmpty)
                                                    Expanded(
                                                      child: Text(
                                                        item.location,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: theme
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                          Icons.arrow_forward_ios_rounded,
                                          size: 14,
                                          color: Colors.grey),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                      ],
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _callPhone(String rawPhone) async {
    final cleaned = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    await launchContactUrl(
      uri.toString(),
      unavailable: 'تعذّر الاتصال على هذا الجهاز',
      failed: 'فشل بدء المكالمة',
      mode: LaunchMode.platformDefault,
    );
  }

  Widget _buildInfoSection({
    required ThemeData theme,
    required String title,
    required IconData icon,
    required Color color,
    required Widget child,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.28)
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildDataRow({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// نافذة عرض تفاصيل السجل بالكامل عند الضغط عليه
class _FacilityRecordDetailSheet extends StatelessWidget {
  const _FacilityRecordDetailSheet({
    required this.facility,
    required this.item,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  final FacilityInfo facility;
  final VillageInstitution item;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = facility.color;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(facility.icon, color: color, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w900),
                        ),
                        Text(
                          '${facility.title} — قرية أبودشيشة',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 14),

              if (item.imageUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CachedNetworkImage(
                    imageUrl: item.imageUrl,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // بطاقات البيانات التفصيلية المخصصة
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (item.supervisor.isNotEmpty)
                    _DetailChip(
                      icon: Icons.person_rounded,
                      label: item.supervisor,
                      color: color,
                    ),
                  if (item.stage.isNotEmpty)
                    _DetailChip(
                      icon: Icons.category_rounded,
                      label: item.stage,
                      color: color,
                    ),
                  if (item.capacity.isNotEmpty)
                    _DetailChip(
                      icon: Icons.groups_rounded,
                      label: item.capacity,
                      color: color,
                    ),
                  if (item.fees.isNotEmpty)
                    _DetailChip(
                      icon: Icons.payments_outlined,
                      label: item.fees,
                      color: color,
                    ),
                  if (item.location.isNotEmpty)
                    _DetailChip(
                      icon: Icons.place_rounded,
                      label: item.location,
                      color: color,
                    ),
                  if (item.workingHours.isNotEmpty)
                    _DetailChip(
                      icon: Icons.access_time_rounded,
                      label: item.workingHours,
                      color: color,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              if (item.description.isNotEmpty) ...[
                const Text(
                  'التفاصيل والنبذة:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.15)),
                  ),
                  child: Text(
                    item.description,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              if (item.services.isNotEmpty) ...[
                const Text(
                  'الخدمات والأنشطة المقدمة:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Column(
                  children: [
                    for (final s in item.services)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 5),
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s,
                                style: const TextStyle(
                                    fontSize: 12.5, height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // أزرار العمل: اتصال، مشاركة، وإدارة
              Row(
                children: [
                  if (item.phone.isNotEmpty) ...[
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: color),
                        onPressed: () {
                          final cleaned =
                              item.phone.replaceAll(RegExp(r'[^0-9+]'), '');
                          if (cleaned.isNotEmpty) {
                            launchUrl(Uri(scheme: 'tel', path: cleaned));
                          }
                        },
                        icon: const Icon(Icons.call_rounded, size: 16),
                        label: const Text('اتصال مباشر'),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: color),
                      onPressed: () {
                        ShareService.shareText(
                          title: '${facility.title} - ${item.name}',
                          body: [
                            if (item.supervisor.isNotEmpty) item.supervisor,
                            if (item.location.isNotEmpty)
                              '📍 الموقع: ${item.location}',
                            if (item.workingHours.isNotEmpty)
                              '⏰ المواعيد: ${item.workingHours}',
                            if (item.phone.isNotEmpty)
                              '📞 الهاتف: ${item.phone}',
                            '',
                            item.description,
                          ].join('\n'),
                          imageUrls: item.imageUrl.isNotEmpty
                              ? [item.imageUrl]
                              : const [],
                        );
                      },
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: const Text('مشاركة'),
                    ),
                  ),
                ],
              ),

              if (isAdmin) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: const Text('تعديل هذا السجل'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style:
                          FilledButton.styleFrom(backgroundColor: Colors.red),
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text('حذف'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// نموذج تعديل بيانات المنشأة الأساسية بالصفحة
class _FacilityEditForm extends StatefulWidget {
  const _FacilityEditForm({
    required this.facility,
    required this.initialDesc,
    required this.initialLocation,
    required this.initialHours,
    required this.initialPhone,
    required this.initialSupervisor,
    required this.initialServices,
    required this.initialImage,
  });

  final FacilityInfo facility;
  final String initialDesc;
  final String initialLocation;
  final String initialHours;
  final String initialPhone;
  final String initialSupervisor;
  final List<String> initialServices;
  final String initialImage;

  @override
  State<_FacilityEditForm> createState() => _FacilityEditFormState();
}

class _FacilityEditFormState extends State<_FacilityEditForm> {
  late final _desc = TextEditingController(text: widget.initialDesc);
  late final _location = TextEditingController(text: widget.initialLocation);
  late final _hours = TextEditingController(text: widget.initialHours);
  late final _phone = TextEditingController(text: widget.initialPhone);
  late final _supervisor =
      TextEditingController(text: widget.initialSupervisor);
  late final _services =
      TextEditingController(text: widget.initialServices.join('\n'));
  late String _imageUrl = widget.initialImage;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _desc.dispose();
    _location.dispose();
    _hours.dispose();
    _phone.dispose();
    _supervisor.dispose();
    _services.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final sList = _services.text
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      await FirebaseFirestore.instance
          .collection('village_institutions')
          .doc('facility_meta_${widget.facility.id}')
          .set({
        'type': 'facility_meta',
        'facilityId': widget.facility.id,
        'description': _desc.text.trim(),
        'location': _location.text.trim(),
        'workingHours': _hours.text.trim(),
        'phone': _phone.text.trim(),
        'supervisor': _supervisor.text.trim(),
        'services': sList,
        'imageUrl': _imageUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      Navigator.pop(context);
      AppHelpers.showToast('تم حفظ تعديلات المنشأة بنجاح');
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'تعذر الحفظ: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.edit_note_rounded,
                color: widget.facility.color, size: 22),
            const SizedBox(width: 8),
            Text(
              'تعديل بيانات ${widget.facility.title}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_error != null) ...[
          Text(_error!,
              style: const TextStyle(color: Colors.red, fontSize: 12)),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: _supervisor,
          decoration: vdec('مثال: أ/ أحمد محمد (مدير المنشأة)',
              label: 'المشرف / المدير المسؤول'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _location,
          decoration: vdec('الموقع داخل القرية', label: 'الموقع'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _hours,
          decoration: vdec('مواعيد العمل الرسمية', label: 'مواعيد العمل'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: vdec('رقم التواصل / الخط الساخن', label: 'الهاتف'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _desc,
          maxLines: 3,
          decoration: vdec('نبذة تعريفية شاملة عن المنشأة', label: 'النبذة'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _services,
          maxLines: 4,
          decoration: vdec('اكتب كل خدمة في سطر مستقل',
              label: 'الخدمات والأنشطة (كل خدمة في سطر)'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final url =
                    await pickAndUploadImage(context, current: _imageUrl);
                if (url != null && mounted) setState(() => _imageUrl = url);
              },
              icon: const Icon(Icons.add_photo_alternate_rounded, size: 16),
              label: Text(_imageUrl.isNotEmpty ? 'تغيير الصورة' : 'إضافة صورة'),
            ),
            if (_imageUrl.isNotEmpty) ...[
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: _imageUrl,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: widget.facility.color),
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.white))
                : const Text('حفظ التعديلات'),
          ),
        ),
      ],
    );
  }
}

/// نموذج إضافة / تعديل سجل تفصيلي مخصص بحسب نوع المنشأة
class _FacilityRecordForm extends StatefulWidget {
  const _FacilityRecordForm({
    required this.facility,
    this.editing,
  });

  final FacilityInfo facility;
  final VillageInstitution? editing;

  @override
  State<_FacilityRecordForm> createState() => _FacilityRecordFormState();
}

class _FacilityRecordFormState extends State<_FacilityRecordForm> {
  late final _name = TextEditingController(text: widget.editing?.name ?? '');
  late final _supervisor =
      TextEditingController(text: widget.editing?.supervisor ?? '');
  late final _stage = TextEditingController(text: widget.editing?.stage ?? '');
  late final _capacity =
      TextEditingController(text: widget.editing?.capacity ?? '');
  late final _fees = TextEditingController(text: widget.editing?.fees ?? '');
  late final _location =
      TextEditingController(text: widget.editing?.location ?? '');
  late final _hours =
      TextEditingController(text: widget.editing?.workingHours ?? '');
  late final _phone = TextEditingController(text: widget.editing?.phone ?? '');
  late final _desc =
      TextEditingController(text: widget.editing?.description ?? '');
  late final _services =
      TextEditingController(text: widget.editing?.services.join('\n') ?? '');
  late List<String> _images = [...?widget.editing?.imageUrls];
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _supervisor.dispose();
    _stage.dispose();
    _capacity.dispose();
    _fees.dispose();
    _location.dispose();
    _hours.dispose();
    _phone.dispose();
    _desc.dispose();
    _services.dispose();
    super.dispose();
  }

  // مسميات مخصصة بحسب نوع المنشأة
  String get _nameLabel {
    switch (widget.facility.typeKey) {
      case InstitutionType.mosque:
        return 'اسم المسجد / المصلى';
      case InstitutionType.schools:
        return 'اسم المدرسة أو الصرح التعليمي';
      case InstitutionType.azhar:
        return 'اسم المعهد الأزهري أو دار التحفيظ';
      case InstitutionType.health:
        return 'اسم العيادة / القسم بالوحدة';
      case InstitutionType.youth:
        return 'اسم الملعب / النشاط / الصالة الرياضية';
      case InstitutionType.post:
        return 'اسم الشباك أو الخدمة البريدية';
      case InstitutionType.agri:
        return 'اسم القسم أو الخدمة الزراعية';
      case InstitutionType.awqaf:
        return 'اسم القسم أو التفتيش الوقفي';
      default:
        return 'اسم المنشأة أو السجل';
    }
  }

  String get _supervisorLabel {
    switch (widget.facility.typeKey) {
      case InstitutionType.mosque:
        return 'الإمام والخطيب / مقيم الشعائر';
      case InstitutionType.schools:
        return 'مدير المدرسة / الناظر';
      case InstitutionType.azhar:
        return 'شيخ المعهد / المحفّظ المشرف';
      case InstitutionType.health:
        return 'الطبيب / الأخصائي المشرف';
      case InstitutionType.youth:
        return 'المدرب / المشرف الرياضي';
      case InstitutionType.post:
        return 'مسؤول الشباك / الموظف المختص';
      case InstitutionType.agri:
        return 'المهندس الزراعي / أمين المخزن';
      case InstitutionType.awqaf:
        return 'المفتش الوقفي المسؤول';
      default:
        return 'المسؤول / المشرف';
    }
  }

  String get _stageLabel {
    switch (widget.facility.typeKey) {
      case InstitutionType.schools:
      case InstitutionType.azhar:
        return 'المرحلة التعليمية (ابتدائي، إعدادي…)';
      case InstitutionType.health:
        return 'التخصص الطبي أو نوع الرعاية';
      case InstitutionType.youth:
        return 'الفئة المستهدفة (ناشئين، شباب، عام)';
      case InstitutionType.agri:
        return 'نوع المحصول أو الخدمة';
      default:
        return 'التصنيف / الفئة';
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'اسم السجل مطلوب');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final sList = _services.text
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      await VillageContentService().saveInstitution(VillageInstitution(
        id: widget.editing?.id ?? '',
        name: _name.text.trim(),
        type: widget.facility.typeKey,
        description: _desc.text.trim(),
        location: _location.text.trim(),
        phone: _phone.text.trim(),
        workingHours: _hours.text.trim(),
        imageUrls: _images,
        supervisor: _supervisor.text.trim(),
        stage: _stage.text.trim(),
        capacity: _capacity.text.trim(),
        fees: _fees.text.trim(),
        services: sList,
        createdAt: widget.editing?.createdAt,
      ));

      if (!mounted) return;
      Navigator.pop(context);
      AppHelpers.showToast('تم حفظ السجل بنجاح');
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'تعذر الحفظ: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.facility.color;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(widget.facility.icon, color: color, size: 22),
            const SizedBox(width: 8),
            Text(
              widget.editing != null
                  ? 'تعديل سجل في ${widget.facility.title}'
                  : 'إضافة سجل جديد في ${widget.facility.title}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_error != null) ...[
          Text(_error!,
              style: const TextStyle(color: Colors.red, fontSize: 12)),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: _name,
          decoration: vdec('', label: _nameLabel),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _supervisor,
          decoration: vdec('', label: _supervisorLabel),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _stage,
                decoration: vdec('', label: _stageLabel),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _capacity,
                decoration:
                    vdec('مثال: 500 مصلي / 6 فصول', label: 'السعة / الاستيعاب'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _fees,
                decoration: vdec('مجاني أو القيمة', label: 'الرسوم / الاشتراك'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: vdec('رقم التواصل', label: 'الهاتف'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _location,
          decoration: vdec('الموقع داخل القرية بالتحديد', label: 'الموقع'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _hours,
          decoration:
              vdec('مواعيد العمل أو الصلاة أو التدريب', label: 'المواعيد'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _desc,
          maxLines: 3,
          decoration: vdec('تفاصيل إضافية ونبذة عن هذا السجل',
              label: 'النبذة والتفاصيل'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _services,
          maxLines: 3,
          decoration: vdec('اكتب كل نشاط أو خدمة في سطر',
              label: 'الأنشطة والخدمات المقدمة'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final url = await pickAndUploadImage(context);
                if (url != null && mounted) {
                  setState(() => _images = [url]);
                }
              },
              icon: const Icon(Icons.add_photo_alternate_rounded, size: 16),
              label: Text(_images.isNotEmpty ? 'تغيير الصورة' : 'إرفاق صورة'),
            ),
            if (_images.isNotEmpty) ...[
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: _images.first,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.white))
                : Text(widget.editing != null ? 'تحديث السجل' : 'إضافة السجل'),
          ),
        ),
      ],
    );
  }
}
