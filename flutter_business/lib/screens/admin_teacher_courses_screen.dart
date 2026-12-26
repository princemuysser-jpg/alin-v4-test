import 'package:flutter/material.dart';

import '../data/business_repository.dart';
import '../widgets/business_brand.dart';
import '../widgets/content_identity.dart';
import '../widgets/course_form.dart';

class AdminTeacherCoursesScreen extends StatefulWidget {
  final BusinessRepository repository;

  const AdminTeacherCoursesScreen({super.key, required this.repository});

  @override
  State<AdminTeacherCoursesScreen> createState() =>
      _AdminTeacherCoursesScreenState();
}

class _AdminTeacherCoursesScreenState extends State<AdminTeacherCoursesScreen> {
  bool loading = true;
  bool savingVisibility = false;
  bool sectionVisible = true;
  String? error;
  String filter = 'all';
  String search = '';
  List<Map<String, dynamic>> courses = [];
  List<Map<String, dynamic>> teachers = [];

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
      final client = widget.repository.client;
      final values = await Future.wait([
        client
            .from('teacher_courses')
            .select()
            .order('created_at', ascending: false),
        client
            .from('teacher_courses_settings')
            .select()
            .eq('id', 'main')
            .limit(1),
        client
            .from('accounts')
            .select('id,name,phone,status,deleted_at')
            .eq('role', 'teacher')
            .isFilter('deleted_at', null)
            .order('name'),
      ]);
      if (!mounted) return;
      final rows = (values[0] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final settings = (values[1] as List).whereType<Map>().toList();
      setState(() {
        teachers = (values[2] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        courses = rows;
        sectionVisible =
            settings.isEmpty || settings.first['section_visible'] != false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String statusLabel(String value) => switch (value) {
    'draft' => 'مسودة',
    'pending' => 'بانتظار المراجعة',
    'published' => 'منشورة',
    'rejected' => 'مرفوضة',
    'hidden' => 'مخفية',
    _ => value.isEmpty ? '—' : value,
  };

  List<Map<String, dynamic>> get visibleRows {
    final q = search.trim().toLowerCase();
    return courses.where((row) {
      final status = '${row['status'] ?? ''}';
      if (filter != 'all' && status != filter) return false;
      if (q.isEmpty) return true;
      final text =
          '${row['subject'] ?? ''} ${row['title'] ?? ''} ${row['teacher_name'] ?? ''} ${row['grade'] ?? ''}'
              .toLowerCase();
      return text.contains(q);
    }).toList();
  }

  Future<void> toggleVisibility() async {
    if (savingVisibility) return;
    setState(() => savingVisibility = true);
    try {
      await widget.repository.client.from('teacher_courses_settings').upsert({
        'id': 'main',
        'section_visible': !sectionVisible,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'id');
      if (!mounted) return;
      setState(() => sectionVisible = !sectionVisible);
      _toast(
        sectionVisible ? 'تم إظهار بطاقات الدورات' : 'تم إخفاء بطاقات الدورات',
      );
    } catch (e) {
      if (mounted) _toast('$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => savingVisibility = false);
    }
  }

  Future<void> updateCourse(
    Map<String, dynamic> course,
    Map<String, dynamic> values,
    String success,
  ) async {
    final id = '${course['id'] ?? ''}';
    if (id.isEmpty) return;
    try {
      await widget.repository.client
          .from('teacher_courses')
          .update(values)
          .eq('id', id);
      await load();
      if (mounted) _toast(success);
    } catch (e) {
      if (mounted) _toast('$e'.replaceFirst('Exception: ', ''));
    }
  }

  /// Admin adds a course for a teacher (published right away) or edits one.
  Future<void> editCourse([Map<String, dynamic>? course]) async {
    final values = await showCourseForm(
      context,
      client: widget.repository.client,
      existing: course,
      teachers: teachers,
    );
    if (values == null || !mounted) return;
    try {
      final table = widget.repository.client.from('teacher_courses');
      if (course == null) {
        final now = DateTime.now().toUtc().toIso8601String();
        await table.insert({
          ...values,
          'status': 'published',
          'approved_at': now,
          'published_at': now,
        });
      } else {
        await table.update(values).eq('id', '${course['id']}');
      }
      await load();
      _toast(course == null ? 'تمت إضافة الدورة ونشرها' : 'تم حفظ التعديل');
    } catch (e) {
      if (mounted) _toast('$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> publish(Map<String, dynamic> course) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await updateCourse(course, {
      'status': 'published',
      'approved_at': now,
      'published_at': now,
      'admin_note': null,
    }, 'تمت الموافقة ونشر الدورة');
  }

  Future<void> hide(Map<String, dynamic> course) =>
      updateCourse(course, {'status': 'hidden'}, 'تم إخفاء الدورة');

  Future<void> show(Map<String, dynamic> course) => updateCourse(course, {
    'status': 'published',
    'published_at': DateTime.now().toUtc().toIso8601String(),
  }, 'تم إظهار الدورة');

  Future<void> reject(Map<String, dynamic> course) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('رفض الدورة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'سبب الرفض أو الملاحظة للمدرس',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('تأكيد الرفض'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null) return;
    await updateCourse(course, {
      'status': 'rejected',
      'admin_note': note.isEmpty ? 'يرجى تعديل بيانات الدورة' : note,
    }, 'تم رفض الدورة وإضافة الملاحظة');
  }

  Future<void> deleteCourse(Map<String, dynamic> course) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('حذف الدورة'),
            content: Text(
              'حذف دورة «${course['title'] ?? course['subject'] ?? ''}» نهائياً؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('حذف'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    final id = '${course['id'] ?? ''}';
    if (id.isEmpty) return;
    try {
      await widget.repository.client
          .from('teacher_courses')
          .delete()
          .eq('id', id);
      await load();
      if (mounted) _toast('تم حذف الدورة');
    } catch (e) {
      if (mounted) _toast('$e'.replaceFirst('Exception: ', ''));
    }
  }

  void _toast(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) {
    final pending = courses.where((e) => '${e['status']}' == 'pending').length;
    final published = courses
        .where((e) => '${e['status']}' == 'published')
        .length;
    final hidden = courses.where((e) => '${e['status']}' == 'hidden').length;
    final id = ContentIdentity.of(ContentSection.courses);
    return Theme(data: id.theme(Theme.of(context)), child: Scaffold(
      appBar: AppBar(
        title: const Text('دورات المدرسين'),
        actions: [
          IconButton(onPressed: load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(error!, textAlign: TextAlign.center),
              ),
            )
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ContentHero(
                    section: ContentSection.courses,
                    actionLabel: 'إضافة دورة',
                    onAction: () => editCourse(),
                    stats: [
                      ContentStat('الكل', '${courses.length}',
                          onTap: () => setState(() => filter = 'all')),
                      ContentStat('للمراجعة', '$pending',
                          onTap: () => setState(() => filter = 'pending')),
                      ContentStat('منشورة', '$published',
                          onTap: () => setState(() => filter = 'published')),
                      ContentStat('مخفية', '$hidden',
                          onTap: () => setState(() => filter = 'hidden')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: SwitchListTile(
                      value: sectionVisible,
                      onChanged: savingVisibility ? null : (_) => toggleVisibility(),
                      secondary: Icon(
                        sectionVisible ? Icons.storefront_rounded : Icons.visibility_off_rounded,
                        color: id.accent,
                      ),
                      title: const Text(
                        'قسم الدورات بالمتجر',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      subtitle: Text(
                        sectionVisible
                            ? 'ظاهر للطلاب، الدورات المنشورة تطلع بواجهة المتجر'
                            : 'مخفي عن الطلاب حتى لو اكو دورات منشورة',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _filters(),
                  const SizedBox(height: 12),
                  if (visibleRows.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                          child: Text('لا توجد دورات ضمن هذا الفلتر'),
                        ),
                      ),
                    )
                  else
                    ...visibleRows.map(_courseCard),
                ],
              ),
            ),
    ));
  }

  Widget _filters() => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, c) {
          final dropdown = DropdownButtonFormField<String>(
            value: filter,
            decoration: const InputDecoration(labelText: 'الحالة'),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('الكل')),
              DropdownMenuItem(
                value: 'pending',
                child: Text('بانتظار المراجعة'),
              ),
              DropdownMenuItem(value: 'published', child: Text('منشورة')),
              DropdownMenuItem(value: 'hidden', child: Text('مخفية')),
              DropdownMenuItem(value: 'rejected', child: Text('مرفوضة')),
              DropdownMenuItem(value: 'draft', child: Text('مسودة')),
            ],
            onChanged: (value) => setState(() => filter = value ?? 'all'),
          );
          final field = TextField(
            onChanged: (value) => setState(() => search = value),
            decoration: const InputDecoration(
              labelText: 'بحث',
              hintText: 'المادة أو اسم المدرس أو عنوان الدورة',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          );
          if (c.maxWidth >= 700)
            return Row(
              children: [
                SizedBox(width: 230, child: dropdown),
                const SizedBox(width: 10),
                Expanded(child: field),
              ],
            );
          return Column(
            children: [dropdown, const SizedBox(height: 10), field],
          );
        },
      ),
    ),
  );

  Widget _courseCard(Map<String, dynamic> row) {
    final status = '${row['status'] ?? ''}';
    final cover = '${row['cover_image_path'] ?? ''}'.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, c) {
            final info = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 70,
                  height: 82,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: ContentIdentity.of(ContentSection.courses).soft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: cover.isEmpty
                      ? Icon(
                          Icons.video_library_rounded,
                          color: ContentIdentity.of(ContentSection.courses).accent,
                          size: 32,
                        )
                      : Image.network(
                          cover,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.school_rounded,
                            color: BusinessBrand.navy,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 5,
                        children: [
                          Chip(label: Text(statusLabel(status))),
                          if ('${row['grade'] ?? ''}'.trim().isNotEmpty)
                            Chip(label: Text('${row['grade']}')),
                        ],
                      ),
                      Text(
                        '${row['subject'] ?? 'دورة'}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${row['teacher_name'] ?? '—'} — ${row['title'] ?? '—'}',
                      ),
                      if ('${row['start_date'] ?? ''}'.isNotEmpty)
                        Text(
                          'البداية: ${row['start_date']}',
                          style: const TextStyle(color: BusinessBrand.muted),
                        ),
                      if ('${row['admin_note'] ?? ''}'.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            'ملاحظة الإدارة: ${row['admin_note']}',
                            style: const TextStyle(color: BusinessBrand.orange),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
            final actions = Wrap(
              spacing: 7,
              runSpacing: 7,
              alignment: WrapAlignment.end,
              children: [
                if (status != 'published' && status != 'hidden')
                  FilledButton.icon(
                    onPressed: () => publish(row),
                    icon: const Icon(Icons.publish_rounded),
                    label: const Text('موافقة ونشر'),
                  ),
                if (status == 'published')
                  OutlinedButton.icon(
                    onPressed: () => hide(row),
                    icon: const Icon(Icons.visibility_off_rounded),
                    label: const Text('إخفاء'),
                  ),
                if (status == 'hidden')
                  FilledButton.icon(
                    onPressed: () => show(row),
                    icon: const Icon(Icons.visibility_rounded),
                    label: const Text('إظهار'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => editCourse(row),
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('تعديل'),
                ),
                OutlinedButton.icon(
                  onPressed: () => reject(row),
                  icon: const Icon(Icons.block_rounded),
                  label: const Text('رفض'),
                ),
                IconButton(
                  onPressed: () => deleteCourse(row),
                  tooltip: 'حذف',
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            );
            if (c.maxWidth >= 800)
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: info),
                  const SizedBox(width: 12),
                  Flexible(child: actions),
                ],
              );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [info, const SizedBox(height: 12), actions],
            );
          },
        ),
      ),
    );
  }
}
