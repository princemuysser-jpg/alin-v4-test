import 'package:flutter/material.dart';

import '../data/business_repository.dart';
import '../models/business_account.dart';
import '../widgets/content_identity.dart';
import '../widgets/course_form.dart';

/// A teacher's own courses: add, follow review, edit before approval.
class TeacherCoursesScreen extends StatefulWidget {
  final BusinessRepository repository;
  final BusinessAccount account;

  const TeacherCoursesScreen({
    super.key,
    required this.repository,
    required this.account,
  });

  @override
  State<TeacherCoursesScreen> createState() => _TeacherCoursesScreenState();
}

class _TeacherCoursesScreenState extends State<TeacherCoursesScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> courses = [];

  Map<String, dynamic> get me => {
    'id': widget.account.id,
    'name': widget.account.name,
    'phone': widget.account.phone,
  };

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
      final raw = await widget.repository.client
          .from('teacher_courses')
          .select()
          .eq('teacher_id', widget.account.id)
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        courses = (raw as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      });
    } catch (e) {
      if (mounted) setState(() => error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  bool _editable(Map<String, dynamic> c) =>
      const {'draft', 'pending', 'rejected'}.contains('${c['status']}');

  Future<void> edit([Map<String, dynamic>? course]) async {
    final values = await showCourseForm(
      context,
      client: widget.repository.client,
      existing: course,
      fixedTeacher: me,
    );
    if (values == null || !mounted) return;
    try {
      final table = widget.repository.client.from('teacher_courses');
      // Every new or edited course goes back to the admin for review.
      final row = {...values, 'status': 'pending', 'admin_note': null};
      if (course == null) {
        await table.insert(row);
      } else {
        await table.update(row).eq('id', '${course['id']}');
      }
      await load();
      _toast('انرسلت الدورة للإدارة حتى توافق عليها');
    } catch (e) {
      if (mounted) _toast('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> remove(Map<String, dynamic> course) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الدورة'),
        content: Text('تريد تحذف «${course['title'] ?? 'الدورة'}»؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repository.client.from('teacher_courses').delete().eq('id', '${course['id']}');
      await load();
    } catch (e) {
      if (mounted) _toast('$e'.replaceFirst('Exception: ', ''));
    }
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(ContentSection.courses);
    int count(String s) => courses.where((c) => '${c['status']}' == s).length;
    return Theme(
      data: id.theme(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('دوراتي'),
          actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh_rounded))],
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ContentHero(
                      section: ContentSection.courses,
                      title: 'دوراتي',
                      tagline: 'أضف دورتك، والإدارة توافق عليها وتطلع للطلاب بالمتجر',
                      stats: [
                        ContentStat('منشورة', '${count('published')}'),
                        ContentStat('للمراجعة', '${count('pending')}'),
                        ContentStat('مرفوضة', '${count('rejected')}'),
                      ],
                      actionLabel: 'إضافة دورة',
                      onAction: () => edit(),
                    ),
                    const SizedBox(height: 12),
                    if (courses.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(28),
                          child: Center(child: Text('بعدك ما ضفت دورة')),
                        ),
                      )
                    else
                      for (final c in courses) _card(c, id),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> c, ContentIdentity id) {
    final status = '${c['status']}';
    final note = '${c['admin_note'] ?? ''}'.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: id.soft, borderRadius: BorderRadius.circular(13)),
                  child: Icon(Icons.video_library_rounded, color: id.accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${c['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      Text(
                        [c['subject'], c['grade'], c['start_date']]
                            .where((e) => '${e ?? ''}'.trim().isNotEmpty)
                            .join(' • '),
                        style: const TextStyle(color: Color(0xFF667085), fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                ContentStatusPill(
                  status,
                  label: switch (status) {
                    'published' => 'منشورة',
                    'pending' => 'للمراجعة',
                    'rejected' => 'مرفوضة',
                    'hidden' => 'مخفية',
                    _ => 'مسودة',
                  },
                ),
              ],
            ),
            if (status == 'rejected' && note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('ملاحظة الإدارة: $note', style: const TextStyle(color: Color(0xFFC43D45), fontWeight: FontWeight.w700)),
            ],
            if (_editable(c)) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => remove(c),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('حذف'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    onPressed: () => edit(c),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('تعديل'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
