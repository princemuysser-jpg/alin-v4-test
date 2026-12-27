import 'package:flutter/material.dart';

import 'admin_ui.dart';
import 'content_identity.dart';
import 'business_brand.dart';

/// One tool with a live status line, such as "8 كوبونات فعّالة".
class AdminTool {
  final IconData icon;
  final String title;
  final String subtitle;

  /// Null while loading or when the status could not be read.
  final String? status;
  final Color statusColor;
  final VoidCallback onTap;

  const AdminTool({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.status,
    this.statusColor = BusinessBrand.muted,
  });
}

class AdminToolGroup {
  final String title;
  final String hint;
  final List<AdminTool> tools;

  const AdminToolGroup(this.title, this.hint, this.tools);
}

/// Marketing, delivery and system tools in one place, each with its state.
class AdminToolsView extends StatelessWidget {
  final List<AdminToolGroup> groups;

  const AdminToolsView({super.key, required this.groups});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final panels = [for (final g in groups) _group(g)];
      return AdminUi.page(
        wide: wide,
        children: [
          const ContentHero(
            section: ContentSection.marketing,
            title: 'التسويق والإعدادات',
            tagline: 'استقبال الطلبات والتوصيل والعروض وإعدادات المنصة',
          ),
          SizedBox(height: wide ? 22 : 14),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < panels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 18),
                  Expanded(child: panels[i]),
                ],
              ],
            )
          else
            for (final p in panels) ...[p, const SizedBox(height: 14)],
        ],
      );
    },
  );

  Widget _group(AdminToolGroup group) => AdminUi.panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminUi.panelTitle(group.title, hint: group.hint),
        for (final tool in group.tools) _tile(tool),
      ],
    ),
  );

  Widget _tile(AdminTool tool) => InkWell(
    onTap: tool.onTap,
    child: Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: BusinessBrand.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 10, 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: BusinessBrand.pastel(BusinessBrand.navy),
            child: Icon(tool.icon, size: 20, color: BusinessBrand.navy),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tool.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: BusinessBrand.ink,
                  ),
                ),
                Text(
                  tool.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: BusinessBrand.muted,
                  ),
                ),
                if (tool.status != null) ...[
                  const SizedBox(height: 4),
                  AdminUi.pill(tool.status!, tool.statusColor),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_left_rounded, color: BusinessBrand.muted),
        ],
      ),
    ),
  );
}
