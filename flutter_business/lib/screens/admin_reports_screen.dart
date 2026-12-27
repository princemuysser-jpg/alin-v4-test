import 'package:flutter/material.dart';

import '../data/business_repository.dart';
import '../widgets/content_identity.dart';
import '../widgets/admin_reports_view.dart';
import '../widgets/app_users_stats.dart';
import '../widgets/business_brand.dart';

class AdminReportsScreen extends StatefulWidget {
  final BusinessRepository repository;

  const AdminReportsScreen({super.key, required this.repository});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> orders = [];
  Map<String, String> names = {};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final values = await Future.wait([
        widget.repository.adminOrders(),
        widget.repository.adminAccounts(),
      ]);
      if (!mounted) return;
      setState(() {
        orders = values[0];
        names = {
          for (final a in values[1])
            '${a['id']}': '${a['name'] ?? a['username'] ?? ''}',
        };
      });
    } catch (e) {
      if (mounted) setState(() => error = businessErrorText(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String nameOf(String id) {
    final name = (names[id] ?? '').trim();
    return name.isEmpty || name == 'null' ? 'حساب محذوف' : name;
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: ContentIdentity.of(ContentSection.reports).theme(Theme.of(context)),
      child: Scaffold(
    backgroundColor: BusinessBrand.runtimeBackground,
    appBar: AppBar(
      title: const Text('التقارير'),
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: loading ? null : load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: load,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          )
        : RefreshIndicator(
            onRefresh: load,
            child: AdminReportsView(
              orders: orders,
              nameOf: nameOf,
              now: DateTime.now(),
              appUsers: AppUsersChart(repository: widget.repository),
            ),
          ),
  ));
}
