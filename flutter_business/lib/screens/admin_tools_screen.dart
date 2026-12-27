import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../data/admin_delivery_pricing_repository.dart';
import '../data/admin_growth_repository.dart';
import '../data/business_repository.dart';
import '../widgets/content_identity.dart';
import '../widgets/admin_tools_view.dart';
import '../widgets/admin_ui.dart';
import '../widgets/business_brand.dart';
import 'admin_backup_screen.dart';
import 'admin_branding_screen.dart';
import 'admin_coupons_screen.dart';
import 'admin_delivery_pricing_screen.dart';
import 'admin_growth_controls_screen.dart';
import 'admin_settings_screen.dart';
import 'admin_store_management_screen.dart';

/// Marketing and settings hub: every tool with its live state.
class AdminToolsScreen extends StatefulWidget {
  final BusinessRepository repository;
  final bool canBackup;

  const AdminToolsScreen({
    super.key,
    required this.repository,
    this.canBackup = false,
  });

  /// Coupons that are active and not past their end date.
  static int activeCoupons(List<Map<String, dynamic>> rows, DateTime now) =>
      rows.where((c) {
        if ('${c['status'] ?? 'active'}' != 'active') return false;
        final end = DateTime.tryParse('${c['expires_at'] ?? ''}');
        return end == null || end.isAfter(now);
      }).length;

  static int activeAreas(List<Map<String, dynamic>> rows) => rows
      .where((a) => a['active'] == true || '${a['status']}' == 'active')
      .length;

  @override
  State<AdminToolsScreen> createState() => _AdminToolsScreenState();
}

class _AdminToolsScreenState extends State<AdminToolsScreen> {
  bool? ordersOpen;
  int? coupons;
  int? areas;

  BusinessRepository get repository => widget.repository;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<T?> _maybe<T>(Future<T> future) async {
    try {
      return await future;
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final results = await Future.wait<Object?>([
      _maybe(repository.adminOrderingSettings()),
      _maybe(
        repository.client
            .from('coupons')
            .select('id,status,expires_at')
            .limit(1000),
      ),
      _maybe(repository.adminDeliveryAreas()),
    ]);
    if (!mounted) return;
    setState(() {
      final ordering = results[0] as Map<String, dynamic>?;
      ordersOpen = ordering == null ? null : ordering['enabled'] == true;
      final couponRows = results[1];
      coupons = couponRows is List
          ? AdminToolsScreen.activeCoupons(
              couponRows.cast<Map<String, dynamic>>(),
              DateTime.now(),
            )
          : null;
      final areaRows = results[2] as List<Map<String, dynamic>>?;
      areas = areaRows == null ? null : AdminToolsScreen.activeAreas(areaRows);
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: ContentIdentity.of(ContentSection.marketing).theme(Theme.of(context)),
      child: Scaffold(
    backgroundColor: BusinessBrand.runtimeBackground,
    appBar: AppBar(
      title: const Text('التسويق والإعدادات'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: AdminToolsView(
        groups: [
          AdminToolGroup('البيع والتوصيل', 'شنو يوصل للطالب وبيش', [
            AdminTool(
              icon: Icons.storefront_rounded,
              title: 'استقبال الطلبات',
              subtitle: 'إيقاف الطلبات مؤقتاً والعملاء النشطين',
              status: ordersOpen == null
                  ? null
                  : (ordersOpen! ? 'الطلبات مفتوحة' : 'الطلبات موقّفة'),
              statusColor: ordersOpen == false
                  ? BusinessBrand.danger
                  : BusinessBrand.teal,
              onTap: () => _open(AdminGrowthControlsScreen(repository: repository)),
            ),
            AdminTool(
              icon: Icons.local_shipping_rounded,
              title: 'أسعار التوصيل',
              subtitle: 'سعر الطالب وأجرة المندوب لكل منطقة',
              status: areas == null
                  ? null
                  : '${BusinessFormat.grouped(areas)} منطقة فعّالة',
              statusColor: AdminUi.blue,
              onTap: () => _open(AdminDeliveryPricingScreen(repository: repository)),
            ),
          ]),
          AdminToolGroup('التسويق', 'العروض اللي يشوفها الطالب', [
            AdminTool(
              icon: Icons.confirmation_number_rounded,
              title: 'العروض والكوبونات',
              subtitle: 'أكواد الخصم والعروض',
              status: coupons == null
                  ? null
                  : (coupons == 0
                        ? 'ماكو كوبون فعّال'
                        : '${BusinessFormat.grouped(coupons)} كوبون فعّال'),
              statusColor: coupons == 0 ? BusinessBrand.muted : AdminUi.amber,
              onTap: () => _open(AdminCouponsScreen(repository: repository)),
            ),
            AdminTool(
              icon: Icons.campaign_rounded,
              title: 'الإعلانات والبنرات',
              subtitle: 'بنرات المتجر والعروض المرئية',
              onTap: () => _open(
                AdminStoreManagementScreen(
                  repository: repository,
                  initialTab: StoreManagementTab.banners,
                ),
              ),
            ),
          ]),
          AdminToolGroup('النظام', 'شكل المنصة وإعداداتها', [
            AdminTool(
              icon: Icons.palette_rounded,
              title: 'الهوية البصرية',
              subtitle: 'الشعار والأيقونة والألوان',
              onTap: () => _open(AdminBrandingScreen(repository: repository)),
            ),
            AdminTool(
              icon: Icons.settings_rounded,
              title: 'إعدادات المنصة',
              subtitle: 'الطلبات والتوصيل والتواصل',
              onTap: () => _open(AdminSettingsScreen(repository: repository)),
            ),
            if (widget.canBackup)
              AdminTool(
                icon: Icons.backup_rounded,
                title: 'النسخ الاحتياطي',
                subtitle: 'نسخ واستعادة الكتالوج والإعدادات',
                onTap: () => _open(AdminBackupScreen(repository: repository)),
              ),
          ]),
        ],
      ),
    ),
  ));
}
