import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../data/business_repository.dart';
import '../models/business_account.dart';
import '../widgets/admin_ui.dart';
import '../widgets/business_brand.dart';
import 'business_notifications_screen.dart';
import 'library_dashboard_screen.dart';
import 'printer_dashboard_screen.dart';
import 'printer_booklet_finance_screen.dart';
import 'printer_settings_screen.dart';

/// Printer home: the two separate systems (book supply and booklet printing)
/// side by side, each with its key money figure and a way in.
class PrinterDualDashboardScreen extends StatefulWidget {
  final BusinessRepository repository;
  final BusinessAccount account;
  final Future<void> Function() onLogout;

  const PrinterDualDashboardScreen({
    super.key,
    required this.repository,
    required this.account,
    required this.onLogout,
  });

  @override
  State<PrinterDualDashboardScreen> createState() =>
      _PrinterDualDashboardScreenState();
}

class _PrinterDualDashboardScreenState
    extends State<PrinterDualDashboardScreen> {
  BusinessRepository get repository => widget.repository;
  BusinessAccount get account => widget.account;
  Future<void> Function() get onLogout => widget.onLogout;

  /// Null until loaded, or when the finance summary is unavailable.
  Map<String, dynamic>? summary;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await repository.dashboardSummary(account);
      if (mounted) setState(() => summary = data);
    } catch (_) {
      if (mounted) setState(() => summary = null);
    }
  }

  num? _value(String key) {
    final source = summary;
    if (source == null || !source.containsKey(key)) return null;
    return num.tryParse('${source[key]}') ?? 0;
  }

  Future<void> _open(BuildContext context, Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BusinessBrand.runtimeBackground,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'نظام المطبعة',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            Text(
              account.name,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: () => _open(
              context,
              BusinessNotificationsScreen(repository: repository),
            ),
            icon: const Icon(Icons.notifications_rounded),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'logout') onLogout();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 850;
              final books = _system(
                title: 'توريد الكتب',
                hint: 'الكتب اللي تجهزها للمنصة',
                figure: 'مستحقك',
                value: _value('book_supply_pending'),
                color: AdminUi.tealText,
                extra: _value('book_orders_count') == null
                    ? null
                    : '${BusinessFormat.grouped(_value('book_orders_count'))} طلب كتب',
                button: 'فتح توريد الكتب',
                onTap: () => _open(
                  context,
                  PrinterDashboardScreen(
                    repository: repository,
                    account: account,
                    onLogout: onLogout,
                  ),
                ),
              );
              final booklets = _system(
                title: 'الملازم والطباعة',
                hint: 'طلبات الطلاب اللي تطبعها وتسلمها',
                figure: 'بذمتك للإدارة',
                value: _value('collector_remaining'),
                color: AdminUi.redText,
                extra: _value('collector_settled') == null
                    ? null
                    : 'سلّمت ${BusinessFormat.money(_value('collector_settled'))}',
                button: 'فتح طلبات الملازم',
                onTap: () => _open(
                  context,
                  LibraryDashboardScreen(
                    repository: repository,
                    account: account,
                    onLogout: onLogout,
                  ),
                ),
              );
              return AdminUi.page(
                wide: wide,
                children: [
                  Text(
                    'هلا ${account.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: wide ? 26 : 22,
                      fontWeight: FontWeight.w800,
                      color: BusinessBrand.ink,
                    ),
                  ),
                  const Text(
                    'حساب الكتب منفصل عن حساب الملازم، وكل واحد إله تسوياته',
                    style: TextStyle(color: BusinessBrand.muted),
                  ),
                  const SizedBox(height: 14),
                  if (wide)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: books),
                          const SizedBox(width: 16),
                          Expanded(child: booklets),
                        ],
                      ),
                    )
                  else ...[
                    books,
                    const SizedBox(height: 12),
                    booklets,
                  ],
                  const SizedBox(height: 16),
                  AdminUi.panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _link(
                          Icons.auto_stories_rounded,
                          'حساب الملازم',
                          'المبيعات والربح والذمة وتسويات الملازم',
                          () => _open(
                            context,
                            PrinterBookletFinanceScreen(
                              repository: repository,
                              account: account,
                            ),
                          ),
                        ),
                        _link(
                          Icons.settings_rounded,
                          'الإعدادات',
                          'استقبال الملازم وبيانات المطبعة',
                          () => _open(
                            context,
                            PrinterSettingsScreen(
                              repository: repository,
                              account: account,
                              onLogout: onLogout,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _system({
    required String title,
    required String hint,
    required String figure,
    required num? value,
    required Color color,
    required String? extra,
    required String button,
    required VoidCallback onTap,
  }) => AdminUi.panel(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: BusinessBrand.ink,
            ),
          ),
          Text(hint, style: const TextStyle(color: BusinessBrand.muted)),
          const SizedBox(height: 12),
          Text(figure, style: const TextStyle(fontWeight: FontWeight.w700)),
          AdminUi.amount(value, size: 24, color: color),
          if (extra != null)
            Text(
              extra,
              style: const TextStyle(fontSize: 13, color: BusinessBrand.muted),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: Text(button),
          ),
        ],
      ),
    ),
  );

  Widget _link(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) => InkWell(
    onTap: onTap,
    child: Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: BusinessBrand.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: BusinessBrand.muted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_left_rounded, color: BusinessBrand.muted),
        ],
      ),
    ),
  );
}
