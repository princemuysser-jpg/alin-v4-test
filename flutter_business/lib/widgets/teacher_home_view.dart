import 'package:flutter/material.dart';

import '../core/business_format.dart';
import '../core/teacher_summary.dart';
import 'admin_ui.dart';
import 'business_brand.dart';
import 'content_identity.dart';

/// Teacher home: what you are owed, how your booklets sell, and anything
/// the platform sent back for changes.
class TeacherHomeView extends StatelessWidget {
  final String name;
  final TeacherSummary summary;

  /// Official balance owed to the teacher; null falls back to the local sum.
  final num? officialBalance;
  final VoidCallback onUpload;
  final VoidCallback onOpenBooklets;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenFinance;
  final VoidCallback? onOpenCourses;
  final Future<void> Function()? onRefresh;

  const TeacherHomeView({
    super.key,
    required this.name,
    required this.summary,
    required this.officialBalance,
    required this.onUpload,
    required this.onOpenBooklets,
    required this.onOpenOrders,
    required this.onOpenFinance,
    this.onOpenCourses,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final gap = wide ? 18.0 : 12.0;
      final s = summary;
      final top = _top();
      final recent = _recent();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ContentHero(
            section: ContentSection.teacherHome,
            title: 'هلا أستاذ ${_firstName(name)}',
            tagline: 'ملازمك ومبيعاتك ومستحقاتك بمكان واحد',
            stats: [
              ContentStat('منشورة', BusinessFormat.grouped(s.published),
                  onTap: onOpenBooklets),
              ContentStat('بالمراجعة', BusinessFormat.grouped(s.inReview),
                  onTap: onOpenBooklets),
              ContentStat('نسخ هالشهر', BusinessFormat.grouped(s.copiesThisMonth),
                  onTap: onOpenOrders),
            ],
            actionLabel: 'رفع ملزمة',
            actionIcon: Icons.upload_file_rounded,
            onAction: onUpload,
            onRefresh: onRefresh,
          ),
          SizedBox(height: gap),
          _money(),
          SizedBox(height: gap),
          _shortcuts(wide),
          if (s.rejected.isNotEmpty) ...[
            SizedBox(height: gap),
            _rejected(),
          ],
          SizedBox(height: gap),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: top),
                SizedBox(width: gap),
                Expanded(child: recent),
              ],
            )
          else ...[
            top,
            SizedBox(height: gap),
            recent,
          ],
        ],
      );
    },
  );

  static String _firstName(String full) {
    var n = full.trim();
    for (final p in const ['أستاذ', 'استاذ', 'الأستاذ', 'أ.', 'ا.', 'د.']) {
      if (n.startsWith(p)) n = n.substring(p.length).trim();
    }
    final first = n.split(RegExp(r'\s+')).first;
    return first.isEmpty ? full : first;
  }

  Widget _shortcuts(bool wide) {
    final items = [
      ContentShortcut(section: ContentSection.teacherBooklets, label: 'ملازمي',
        hint: 'النشر والمراجعة', onTap: onOpenBooklets),
      ContentShortcut(section: ContentSection.teacherOrders, label: 'المبيعات',
        hint: 'طلبات الطلاب', onTap: onOpenOrders),
      ContentShortcut(section: ContentSection.teacherFinance, label: 'الأرباح',
        hint: 'التسويات والوصولات', onTap: onOpenFinance),
      if (onOpenCourses != null)
        ContentShortcut(section: ContentSection.courses, label: 'دوراتي',
          hint: 'حضوري أو أونلاين', onTap: onOpenCourses!),
    ];
    final perRow = wide ? items.length : 2;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += perRow) {
      final chunk = items.sublist(i, (i + perRow).clamp(0, items.length));
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      rows.add(Row(children: [
        for (var j = 0; j < perRow; j++) ...[
          if (j > 0) const SizedBox(width: 10),
          Expanded(child: j < chunk.length ? chunk[j] : const SizedBox()),
        ],
      ]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _money() {
    final balance = officialBalance ?? summary.balance;
    return AdminUi.panel(
      child: InkWell(
        onTap: onOpenFinance,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'مستحقك',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: BusinessBrand.ink,
                      ),
                    ),
                    AdminUi.amount(balance, size: 22, color: AdminUi.tealText),
                    const Text(
                      'أرباح بعدك ما استلمتها',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: BusinessBrand.muted),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 54,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: BusinessBrand.border,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ربحك هالشهر',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: BusinessBrand.ink,
                      ),
                    ),
                    AdminUi.amount(summary.profitThisMonth, size: 22),
                    Text(
                      'الكلي ${BusinessFormat.money(summary.earned)}',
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _rejected() => AdminUi.panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminUi.panelTitle(
          'ملازم ترجعت إلك',
          hint: 'عدّلها حسب ملاحظة الإدارة وارفعها من جديد',
          trailing: TextButton(
            onPressed: onOpenBooklets,
            child: const Text('ملازمي'),
          ),
        ),
        for (final b in summary.rejected.take(3))
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: BusinessBrand.border)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${b['title'] ?? 'ملزمة'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if ('${b['admin_note'] ?? ''}'.trim().isNotEmpty &&
                    '${b['admin_note']}' != 'null')
                  Text(
                    '${b['admin_note']}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AdminUi.redText,
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _top() => AdminUi.panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminUi.panelTitle('أكثر ملازمك مبيعاً', hint: 'من الطلبات المسلّمة'),
        if (summary.top.isEmpty)
          AdminUi.empty('بعد ما انباعت نسخ', icon: Icons.menu_book_outlined),
        for (final t in summary.top)
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: BusinessBrand.border)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${BusinessFormat.grouped(t.copies)} نسخة',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: BusinessBrand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: AdminUi.amount(
                    t.profit,
                    size: 15,
                    color: AdminUi.tealText,
                    alignment: AlignmentDirectional.centerEnd,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _recent() => AdminUi.panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminUi.panelTitle(
          'آخر المبيعات',
          trailing: TextButton(
            onPressed: onOpenOrders,
            child: const Text('كل المبيعات'),
          ),
        ),
        if (summary.recent.isEmpty)
          AdminUi.empty('ماكو مبيعات مسلّمة بعد', icon: Icons.receipt_long_outlined),
        for (final o in summary.recent)
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: BusinessBrand.border)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${o['title'] ?? 'ملزمة'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        AdminUi.date(o['updated_at'] ?? o['created_at']),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: BusinessBrand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: AdminUi.amount(
                    num.tryParse('${o['teacher_profit']}') ?? 0,
                    size: 15,
                    color: AdminUi.tealText,
                    alignment: AlignmentDirectional.centerEnd,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
