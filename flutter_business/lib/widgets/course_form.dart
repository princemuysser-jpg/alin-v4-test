import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'content_identity.dart';

/// Add or edit a teacher course. Returns the row values to save, or null.
///
/// [teachers] is shown to the admin so they can pick whose course it is;
/// a teacher passes their own account in [fixedTeacher] instead.
Future<Map<String, dynamic>?> showCourseForm(
  BuildContext context, {
  required SupabaseClient client,
  Map<String, dynamic>? existing,
  List<Map<String, dynamic>> teachers = const [],
  Map<String, dynamic>? fixedTeacher,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CourseFormDialog(
      client: client,
      existing: existing,
      teachers: teachers,
      fixedTeacher: fixedTeacher,
    ),
  );
}

class _CourseFormDialog extends StatefulWidget {
  final SupabaseClient client;
  final Map<String, dynamic>? existing;
  final List<Map<String, dynamic>> teachers;
  final Map<String, dynamic>? fixedTeacher;

  const _CourseFormDialog({
    required this.client,
    required this.existing,
    required this.teachers,
    required this.fixedTeacher,
  });

  @override
  State<_CourseFormDialog> createState() => _CourseFormDialogState();
}

class _CourseFormDialogState extends State<_CourseFormDialog> {
  static const modes = ['حضوري', 'أونلاين', 'حضوري وأونلاين'];

  late final title = TextEditingController(text: _v('title'));
  late final subject = TextEditingController(text: _v('subject'));
  late final grade = TextEditingController(text: _v('grade'));
  late final schedule = TextEditingController(text: _v('schedule_text'));
  late final location = TextEditingController(text: _v('location'));
  late final price = TextEditingController(text: _num('price'));
  late final seats = TextEditingController(text: _num('seats'));
  late final phone = TextEditingController(text: _v('contact_phone'));
  late final details = TextEditingController(text: _v('details'));

  String? teacherId;
  DateTime? start;
  String mode = 'حضوري';
  String cover = '';
  bool uploading = false;
  String? problem;

  String _v(String key) {
    final t = '${widget.existing?[key] ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  String _num(String key) {
    final n = num.tryParse(_v(key));
    return n == null ? '' : n.round().toString();
  }

  @override
  void initState() {
    super.initState();
    teacherId = widget.fixedTeacher != null
        ? '${widget.fixedTeacher!['id']}'
        : (_v('teacher_id').isEmpty ? null : _v('teacher_id'));
    start = DateTime.tryParse(_v('start_date'));
    if (modes.contains(_v('mode'))) mode = _v('mode');
    cover = _v('cover_image_path');
    if (phone.text.isEmpty) {
      phone.text = '${widget.fixedTeacher?['phone'] ?? ''}'.trim();
    }
  }

  @override
  void dispose() {
    for (final c in [title, subject, grade, schedule, location, price, seats, phone, details]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic>? get _teacher {
    if (widget.fixedTeacher != null) return widget.fixedTeacher;
    for (final t in widget.teachers) {
      if ('${t['id']}' == teacherId) return t;
    }
    return null;
  }

  Future<void> _pickCover() async {
    setState(() {
      uploading = true;
      problem = null;
    });
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
        withData: true,
      );
      final file = picked?.files.single;
      final bytes = file?.bytes;
      if (file == null || bytes == null) return;
      if (bytes.length > 5 * 1024 * 1024) {
        throw Exception('حجم الصورة لازم يكون أقل من 5 ميغا');
      }
      final ext = (file.extension ?? 'jpg').toLowerCase();
      final path = 'courses/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await widget.client.storage.from('alin-files').uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          contentType: ext == 'png'
              ? 'image/png'
              : ext == 'webp'
              ? 'image/webp'
              : 'image/jpeg',
          upsert: false,
          cacheControl: '604800',
        ),
      );
      setState(() => cover = widget.client.storage.from('alin-files').getPublicUrl(path));
    } catch (e) {
      setState(() => problem = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: start ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (value != null) setState(() => start = value);
  }

  void _save() {
    final teacher = _teacher;
    if (teacher == null) return setState(() => problem = 'اختار الأستاذ');
    if (title.text.trim().isEmpty) return setState(() => problem = 'اكتب اسم الدورة');
    if (subject.text.trim().isEmpty) return setState(() => problem = 'اكتب المادة');
    if (start == null) return setState(() => problem = 'اختار تاريخ بداية الدورة');
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final s = start!;
    Navigator.of(context).pop(<String, dynamic>{
      'teacher_id': '${teacher['id']}',
      'teacher_name': '${teacher['name'] ?? ''}'.trim(),
      'title': title.text.trim(),
      'subject': subject.text.trim(),
      'grade': text(grade),
      'start_date':
          '${s.year}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}',
      'schedule_text': text(schedule),
      'mode': mode,
      'location': text(location),
      'price': num.tryParse(price.text.trim()) ?? 0,
      'seats': int.tryParse(seats.text.trim()),
      'contact_phone': text(phone),
      'details': text(details),
      'cover_image_path': cover.isEmpty ? null : cover,
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = ContentIdentity.of(ContentSection.courses);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    Widget pair(Widget a, Widget b) => wide
        ? Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)])
        : Column(children: [a, const SizedBox(height: 10), b]);
    final startText = start == null
        ? 'اختار التاريخ'
        : '${start!.year}/${start!.month.toString().padLeft(2, '0')}/${start!.day.toString().padLeft(2, '0')}';
    return Theme(
      data: id.theme(Theme.of(context)),
      child: AlertDialog(
        title: Text(widget.existing == null ? 'إضافة دورة' : 'تعديل الدورة'),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.fixedTeacher == null) ...[
                  DropdownButtonFormField<String>(
                    initialValue: teacherId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'الأستاذ'),
                    items: [
                      for (final t in widget.teachers)
                        DropdownMenuItem(
                          value: '${t['id']}',
                          child: Text('${t['name'] ?? ''}', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => teacherId = v),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'اسم الدورة', hintText: 'مثلاً: دورة مراجعة وزاري الرياضيات'),
                ),
                const SizedBox(height: 10),
                pair(
                  TextField(controller: subject, decoration: const InputDecoration(labelText: 'المادة')),
                  TextField(controller: grade, decoration: const InputDecoration(labelText: 'الصف')),
                ),
                const SizedBox(height: 10),
                pair(
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_rounded),
                    label: Text('تبدأ: $startText'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: mode,
                    decoration: const InputDecoration(labelText: 'نوع الدورة'),
                    items: [for (final m in modes) DropdownMenuItem(value: m, child: Text(m))],
                    onChanged: (v) => setState(() => mode = v ?? mode),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: schedule,
                  decoration: const InputDecoration(labelText: 'الأوقات', hintText: 'مثلاً: السبت والثلاثاء ٤ العصر'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: location,
                  decoration: const InputDecoration(labelText: 'المكان', hintText: 'اسم المعهد أو المنطقة، أو رابط البث'),
                ),
                const SizedBox(height: 10),
                pair(
                  TextField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'السعر بالدينار', hintText: '0 يعني مجانية'),
                  ),
                  TextField(
                    controller: seats,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'عدد المقاعد'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم التواصل للتسجيل',
                    helperText: 'يطلع للطلاب حتى يتصلون أو يراسلون بالواتساب',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: details,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'تفاصيل الدورة'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 96,
                      height: 54,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: id.soft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: cover.isEmpty
                          ? Icon(Icons.image_rounded, color: id.accent)
                          : Image.network(
                              cover,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, color: id.accent),
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        cover.isEmpty ? 'صورة الدورة (اختياري)' : 'تم اختيار الصورة',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (cover.isNotEmpty)
                      IconButton(
                        tooltip: 'شيل الصورة',
                        onPressed: () => setState(() => cover = ''),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    FilledButton.tonalIcon(
                      onPressed: uploading ? null : _pickCover,
                      icon: uploading
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.add_photo_alternate_rounded),
                      label: Text(uploading ? 'جاري الرفع' : 'صورة'),
                    ),
                  ],
                ),
                if (problem != null) ...[
                  const SizedBox(height: 10),
                  Text(problem!, style: const TextStyle(color: Color(0xFFC43D45), fontWeight: FontWeight.w800)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
          FilledButton(onPressed: uploading ? null : _save, child: const Text('حفظ الدورة')),
        ],
      ),
    );
  }
}
