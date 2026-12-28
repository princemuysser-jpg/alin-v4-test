import 'package:flutter/material.dart';

/// Visual identity of the "store & content" pages.
///
/// Every section keeps the ALIN family look (deep gradient hero, glass
/// tiles, rounded cards) but owns one colour and one symbol, so the admin
/// knows at a glance where they are: products are orange, categories cyan,
/// banners violet, booklets royal blue, books green, teacher courses rose,
/// the overview ALIN blue.
enum ContentSection {
  overview,
  products,
  categories,
  banners,
  booklets,
  books,
  courses,
  financeSummary,
  financeAdvanced,
  statement,
  teacherHome,
  teacherBooklets,
  teacherOrders,
  teacherFinance,
  courierHome,
  courierActive,
  courierCompleted,
  courierReceipts,
  adminHome,
  orders,
  receipts,
  accounts,
  couriers,
  delivery,
  marketing,
  reports,
  system,
  libraryHome,
  libraryWork,
  libraryReady,
  libraryDone,
  supplierHome,
  supplierOrders,
  supplierProducts,
}

class ContentIdentity {
  final String title;
  final String tagline;
  final IconData icon;
  final Color deep;
  final Color accent;
  final Color soft;

  const ContentIdentity({
    required this.title,
    required this.tagline,
    required this.icon,
    required this.deep,
    required this.accent,
    required this.soft,
  });

  static const alinBlue = Color(0xFF00369A);
  static const alinCyan = Color(0xFF01B4CB);
  static const alinOrange = Color(0xFFF8AB2B);

  static ContentIdentity of(ContentSection section) => switch (section) {
    ContentSection.overview => const ContentIdentity(
      title: 'نظرة المحتوى',
      tagline: 'كل محتوى المتجر وشنو يحتاج انتباهك',
      icon: Icons.space_dashboard_rounded,
      deep: Color(0xFF001E5C),
      accent: alinBlue,
      soft: Color(0xFFE6EEFB),
    ),
    ContentSection.products => const ContentIdentity(
      title: 'المنتجات',
      tagline: 'القرطاسية والهدايا، الأسعار والمخزون',
      icon: Icons.shopping_bag_rounded,
      deep: Color(0xFF8A3F00),
      accent: Color(0xFFE67E00),
      soft: Color(0xFFFFF1DF),
    ),
    ContentSection.categories => const ContentIdentity(
      title: 'أقسام المتجر',
      tagline: 'الأقسام والشعب وترتيب ظهورها للطالب',
      icon: Icons.category_rounded,
      deep: Color(0xFF00525F),
      accent: Color(0xFF0497AC),
      soft: Color(0xFFDDF6F9),
    ),
    ContentSection.banners => const ContentIdentity(
      title: 'الإعلانات والبنرات',
      tagline: 'واجهة المتجر وترتيب الإعلانات',
      icon: Icons.campaign_rounded,
      deep: Color(0xFF3B1683),
      accent: Color(0xFF7C4DDB),
      soft: Color(0xFFF0E9FF),
    ),
    ContentSection.booklets => const ContentIdentity(
      title: 'إدارة الملازم',
      tagline: 'ملازم الأساتذة، النشر والمراجعة والأسعار',
      icon: Icons.auto_stories_rounded,
      deep: Color(0xFF0A2463),
      accent: Color(0xFF2257D6),
      soft: Color(0xFFE5EDFF),
    ),
    ContentSection.books => const ContentIdentity(
      title: 'إدارة الكتب',
      tagline: 'الكتب والمخزون وحسابات المطابع',
      icon: Icons.menu_book_rounded,
      deep: Color(0xFF0A4D3C),
      accent: Color(0xFF0E9F6E),
      soft: Color(0xFFDDF5EC),
    ),
    ContentSection.courses => const ContentIdentity(
      title: 'دورات المدرسين',
      tagline: 'دروس الأساتذة، المراجعة والنشر والإخفاء',
      icon: Icons.video_library_rounded,
      deep: Color(0xFF6E0F33),
      accent: Color(0xFFD23C6E),
      soft: Color(0xFFFCE7EF),
    ),
    // Money pages: gold for the summary, emerald-teal for settlements,
    // indigo for a single account's statement.
    ContentSection.financeSummary => const ContentIdentity(
      title: 'الملخص المالي',
      tagline: 'الأرصدة الرسمية، من الطلبات المكتملة والسندات',
      icon: Icons.account_balance_wallet_rounded,
      deep: Color(0xFF5C3D00),
      accent: Color(0xFFB7860B),
      soft: Color(0xFFFFF4D6),
    ),
    ContentSection.financeAdvanced => const ContentIdentity(
      title: 'المالية والتسويات',
      tagline: 'الذمم والتسويات والأرباح لكل حساب',
      icon: Icons.account_balance_rounded,
      deep: Color(0xFF04443F),
      accent: Color(0xFF0F8F84),
      soft: Color(0xFFDDF4F1),
    ),
    ContentSection.statement => const ContentIdentity(
      title: 'كشف حساب',
      tagline: 'حركات الحساب وسندات التسوية',
      icon: Icons.receipt_long_rounded,
      deep: Color(0xFF1C1A63),
      accent: Color(0xFF4F46E5),
      soft: Color(0xFFE9E8FF),
    ),
    // Teacher portal: teal home, royal-blue booklets, violet sales,
    // gold earnings; «دوراتي» reuses the rose courses identity.
    ContentSection.teacherHome => const ContentIdentity(
      title: 'الرئيسية',
      tagline: 'ملازمك ومبيعاتك ومستحقاتك',
      icon: Icons.dashboard_customize_rounded,
      deep: Color(0xFF033F45),
      accent: Color(0xFF0EA99B),
      soft: Color(0xFFDDF6F2),
    ),
    ContentSection.teacherBooklets => const ContentIdentity(
      title: 'ملازمي',
      tagline: 'ملفاتك وحالات النشر والمراجعة',
      icon: Icons.auto_stories_rounded,
      deep: Color(0xFF0A2463),
      accent: Color(0xFF2257D6),
      soft: Color(0xFFE5EDFF),
    ),
    ContentSection.teacherOrders => const ContentIdentity(
      title: 'المبيعات والطلاب',
      tagline: 'طلبات الطلاب على ملازمك',
      icon: Icons.receipt_long_rounded,
      deep: Color(0xFF34145F),
      accent: Color(0xFF7C4DCC),
      soft: Color(0xFFF0E9FC),
    ),
    ContentSection.teacherFinance => const ContentIdentity(
      title: 'الأرباح والتسويات',
      tagline: 'أرباحك وتسوياتك ووصولاتك',
      icon: Icons.account_balance_wallet_rounded,
      deep: Color(0xFF5C3D00),
      accent: Color(0xFFB7860B),
      soft: Color(0xFFFFF4D6),
    ),
    // Courier portal: ocean home, orange deliveries, green completed,
    // indigo receipts.
    ContentSection.courierHome => const ContentIdentity(
      title: 'الرئيسية',
      tagline: 'شغلك وأجورك وحالتك بمكان واحد',
      icon: Icons.delivery_dining_rounded,
      deep: Color(0xFF07394F),
      accent: Color(0xFF0E8CAB),
      soft: Color(0xFFDFF3F8),
    ),
    ContentSection.courierActive => const ContentIdentity(
      title: 'طلبات التوصيل',
      tagline: 'الجديدة والمقبولة واللي بالطريق',
      icon: Icons.local_shipping_rounded,
      deep: Color(0xFF7A2E00),
      accent: Color(0xFFE8730C),
      soft: Color(0xFFFFEEDD),
    ),
    ContentSection.courierCompleted => const ContentIdentity(
      title: 'الطلبات المكتملة',
      tagline: 'كل الطلبات اللي سلّمتها',
      icon: Icons.task_alt_rounded,
      deep: Color(0xFF0B4F33),
      accent: Color(0xFF16A34A),
      soft: Color(0xFFE3F7EA),
    ),
    ContentSection.courierReceipts => const ContentIdentity(
      title: 'الوصولات',
      tagline: 'وصولات التسليم والبحث بيها',
      icon: Icons.receipt_long_rounded,
      deep: Color(0xFF1E2370),
      accent: Color(0xFF4F5BD5),
      soft: Color(0xFFE9EBFF),
    ),
    // Admin sections outside store and finance.
    ContentSection.adminHome => const ContentIdentity(
      title: 'الرئيسية',
      tagline: 'نظرة سريعة على شغل اليوم',
      icon: Icons.dashboard_rounded,
      deep: Color(0xFF0E2A5A),
      accent: Color(0xFF1F7AE0),
      soft: Color(0xFFE3EFFD),
    ),
    ContentSection.orders => const ContentIdentity(
      title: 'الطلبات',
      tagline: 'كل طلبات الطلاب وحالاتها',
      icon: Icons.receipt_long_rounded,
      deep: Color(0xFF7A2E00),
      accent: Color(0xFFE8730C),
      soft: Color(0xFFFFEEDD),
    ),
    ContentSection.receipts => const ContentIdentity(
      title: 'الوصولات',
      tagline: 'وصولات الطلبات المكتملة',
      icon: Icons.receipt_long_rounded,
      deep: Color(0xFF1E2370),
      accent: Color(0xFF4F5BD5),
      soft: Color(0xFFE9EBFF),
    ),
    ContentSection.accounts => const ContentIdentity(
      title: 'الحسابات',
      tagline: 'المدرسون والمكتبات والمندوبون والمطابع والإدارة',
      icon: Icons.groups_rounded,
      deep: Color(0xFF3B1773),
      accent: Color(0xFF8B5CF6),
      soft: Color(0xFFF1EBFF),
    ),
    ContentSection.couriers => const ContentIdentity(
      title: 'مركز المندوبين',
      tagline: 'المندوبون ومناطقهم وحالاتهم',
      icon: Icons.delivery_dining_rounded,
      deep: Color(0xFF07394F),
      accent: Color(0xFF0E8CAB),
      soft: Color(0xFFDFF3F8),
    ),
    ContentSection.delivery => const ContentIdentity(
      title: 'التوصيل والعملاء',
      tagline: 'أسعار المناطق والعملاء والطلبات',
      icon: Icons.local_shipping_rounded,
      deep: Color(0xFF064E4A),
      accent: Color(0xFF0D9488),
      soft: Color(0xFFDDF5F2),
    ),
    ContentSection.marketing => const ContentIdentity(
      title: 'التسويق',
      tagline: 'العروض والكوبونات والإعلانات',
      icon: Icons.campaign_rounded,
      deep: Color(0xFF5B0F6B),
      accent: Color(0xFFC026D3),
      soft: Color(0xFFFAE8FF),
    ),
    ContentSection.reports => const ContentIdentity(
      title: 'التقارير',
      tagline: 'المبيعات والأرباح والأكثر مبيعاً',
      icon: Icons.analytics_rounded,
      deep: Color(0xFF0C4A6E),
      accent: Color(0xFF0284C7),
      soft: Color(0xFFE0F2FE),
    ),
    ContentSection.system => const ContentIdentity(
      title: 'النظام',
      tagline: 'إعدادات المنصة والهوية والنسخ الاحتياطي',
      icon: Icons.settings_rounded,
      deep: Color(0xFF1F2937),
      accent: Color(0xFF475569),
      soft: Color(0xFFEEF2F6),
    ),
    // Library and printer portal: warm amber home, orange work, teal ready, green done.
    ContentSection.libraryHome => const ContentIdentity(
      title: 'الرئيسية',
      tagline: 'طلبات الاستلام والتجهيز والحساب',
      icon: Icons.local_library_rounded,
      deep: Color(0xFF4A2A0A),
      accent: Color(0xFFC27C0E),
      soft: Color(0xFFFFF3DC),
    ),
    ContentSection.libraryWork => const ContentIdentity(
      title: 'للتجهيز',
      tagline: 'الطلبات الجديدة واللي بالطباعة',
      icon: Icons.print_rounded,
      deep: Color(0xFF7C2D12),
      accent: Color(0xFFEA580C),
      soft: Color(0xFFFFEDD5),
    ),
    ContentSection.libraryReady => const ContentIdentity(
      title: 'جاهزة للتسليم',
      tagline: 'تنتظر الطالب يستلمها',
      icon: Icons.inventory_2_rounded,
      deep: Color(0xFF115E59),
      accent: Color(0xFF14B8A6),
      soft: Color(0xFFCCFBF1),
    ),
    ContentSection.libraryDone => const ContentIdentity(
      title: 'المسلّمة',
      tagline: 'الطلبات اللي سلّمتها',
      icon: Icons.task_alt_rounded,
      deep: Color(0xFF14532D),
      accent: Color(0xFF16A34A),
      soft: Color(0xFFDCFCE7),
    ),
    // Stationery supplier portal: olive home, orange orders, teal stock.
    ContentSection.supplierHome => const ContentIdentity(
      title: 'الموردون',
      tagline: 'بضاعتك بالمتجر وحقك من كل بيعة',
      icon: Icons.storefront_rounded,
      deep: Color(0xFF3B450C),
      accent: Color(0xFF7C9A12),
      soft: Color(0xFFF1F7D9),
    ),
    ContentSection.supplierOrders => const ContentIdentity(
      title: 'طلبات للتجهيز',
      tagline: 'المندوب يمر ياخذها منك',
      icon: Icons.local_shipping_rounded,
      deep: Color(0xFF7C2D12),
      accent: Color(0xFFEA580C),
      soft: Color(0xFFFFEDD5),
    ),
    ContentSection.supplierProducts => const ContentIdentity(
      title: 'موادي',
      tagline: 'موادك بالمتجر ومخزونها',
      icon: Icons.inventory_2_rounded,
      deep: Color(0xFF115E59),
      accent: Color(0xFF14B8A6),
      soft: Color(0xFFCCFBF1),
    ),
  };

  LinearGradient get gradient => LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [deep, accent],
  );

  /// Restyles a page for its section: app bar, tabs, buttons, chips, FAB.
  ThemeData theme(ThemeData base) => base.copyWith(
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: deep,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    tabBarTheme: base.tabBarTheme.copyWith(
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white.withValues(alpha: .72),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      indicator: BoxDecoration(
        color: Colors.white.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: .28)),
      ),
      labelStyle: const TextStyle(fontWeight: FontWeight.w800),
    ),
    floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
      backgroundColor: accent,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: (base.filledButtonTheme.style ?? const ButtonStyle()).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? accent.withValues(alpha: .35)
              : accent,
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Colors.white,
      selectedColor: soft,
      side: BorderSide(color: accent.withValues(alpha: .22)),
      checkmarkColor: deep,
    ),
    progressIndicatorTheme: base.progressIndicatorTheme.copyWith(
      color: accent,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? soft : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? deep : const Color(0xFF475467),
        ),
        side: WidgetStatePropertyAll(
          BorderSide(color: accent.withValues(alpha: .30)),
        ),
      ),
    ),
  );
}

/// One headline number in the hero.
class ContentStat {
  final String label;
  final String value;
  final IconData? icon;
  final VoidCallback? onTap;

  const ContentStat(this.label, this.value, {this.icon, this.onTap});
}

/// Big section header: gradient, symbol, short promise, live numbers and
/// the main action. Used at the top of every store & content page.
class ContentHero extends StatelessWidget {
  final ContentSection section;
  final String? title;
  final String? tagline;
  final List<ContentStat> stats;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;
  final VoidCallback? onRefresh;

  const ContentHero({
    super.key,
    required this.section,
    this.title,
    this.tagline,
    this.stats = const [],
    this.actionLabel,
    this.actionIcon = Icons.add_rounded,
    this.onAction,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(section);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: id.gradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: id.deep.withValues(alpha: .18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative shapes: a faint giant symbol and two soft rings.
          PositionedDirectional(
            end: -28,
            bottom: -34,
            child: Transform.rotate(
              angle: -.18,
              child: Icon(
                id.icon,
                size: 170,
                color: Colors.white.withValues(alpha: .08),
              ),
            ),
          ),
          PositionedDirectional(
            start: -40,
            top: -46,
            child: _ring(130, .10),
          ),
          PositionedDirectional(
            end: 70,
            top: -24,
            child: _ring(60, .12),
          ),
          PositionedDirectional(
            start: 18,
            bottom: 0,
            child: Container(
              width: 46,
              height: 5,
              decoration: BoxDecoration(
                color: ContentIdentity.alinOrange,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(5),
                ),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, box) {
            final wide = box.maxWidth >= 700;
            final hasAction = actionLabel != null && onAction != null;
            Widget actionButton() => SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: id.deep,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: Icon(actionIcon, size: 20),
                label: Text(
                  actionLabel!,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            );
            return Padding(
            padding: EdgeInsets.all(wide ? 22 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .30),
                        ),
                      ),
                      child: Icon(id.icon, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title ?? id.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tagline ?? id.tagline,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .82),
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (wide && hasAction) ...[
                      const SizedBox(width: 12),
                      actionButton(),
                    ],
                    if (onRefresh != null) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'تحديث',
                        onPressed: onRefresh,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: .14),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ],
                ),
                if (stats.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (var i = 0; i < stats.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: _statTile(stats[i])),
                      ],
                    ],
                  ),
                ],
                if (!wide && hasAction) ...[
                  const SizedBox(height: 14),
                  actionButton(),
                ],
              ],
            ),
            );
            },
          ),
        ],
      ),
    );
  }

  Widget _ring(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white.withValues(alpha: alpha), width: 14),
    ),
  );

  Widget _statTile(ContentStat s) {
    final tile = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: .20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              s.value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            s.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: .80),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    if (s.onTap == null) return tile;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: s.onTap,
        child: tile,
      ),
    );
  }
}

/// Status label with one shared colour language across content pages.
class ContentStatusPill extends StatelessWidget {
  final String status;
  final String? label;

  const ContentStatusPill(this.status, {super.key, this.label});

  static (String, Color) styleOf(String status) => switch (status) {
    'published' || 'active' => ('منشور', const Color(0xFF0E8A5F)),
    'review' || 'pending' => ('للمراجعة', const Color(0xFF2257D6)),
    'draft' => ('مسودة', const Color(0xFFB45F07)),
    'archived' => ('مؤرشف', const Color(0xFF475467)),
    'rejected' => ('مرفوض', const Color(0xFFC43D45)),
    _ => ('مخفي', const Color(0xFF7A869A)),
  };

  @override
  Widget build(BuildContext context) {
    final (text, color) = styleOf(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: .28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label ?? text,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Coloured shortcut to a content section (used on the overview).
class ContentShortcut extends StatelessWidget {
  final ContentSection section;
  final String label;
  final String? hint;
  final VoidCallback onTap;

  const ContentShortcut({
    super.key,
    required this.section,
    required this.label,
    required this.onTap,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(section);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: id.accent.withValues(alpha: .22)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: id.gradient,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(id.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: id.deep,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    if (hint != null)
                      Text(
                        hint!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF667085),
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_left_rounded,
                color: id.accent.withValues(alpha: .7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
