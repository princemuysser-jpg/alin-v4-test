/// A teacher's course (in person or online) published by the admin.
class TeacherCourse {
  final String id;
  final String title;
  final String teacherName;
  final String teacherAvatar;
  final String subject;
  final String grade;
  final DateTime? startDate;
  final String schedule;
  final String mode;
  final String location;
  final num price;
  final int? seats;
  final String phone;
  final String details;
  final String cover;

  const TeacherCourse({
    required this.id,
    required this.title,
    required this.teacherName,
    this.teacherAvatar = '',
    this.subject = '',
    this.grade = '',
    this.startDate,
    this.schedule = '',
    this.mode = '',
    this.location = '',
    this.price = 0,
    this.seats,
    this.phone = '',
    this.details = '',
    this.cover = '',
  });

  static String _s(dynamic v) {
    final t = '${v ?? ''}'.trim();
    return t == 'null' ? '' : t;
  }

  factory TeacherCourse.fromMap(Map<String, dynamic> m) => TeacherCourse(
    id: _s(m['id']),
    title: _s(m['title']),
    teacherName: _s(m['teacher_name']),
    teacherAvatar: _s(m['teacher_avatar_path']),
    subject: _s(m['subject']),
    grade: _s(m['grade']),
    startDate: DateTime.tryParse(_s(m['start_date'])),
    schedule: _s(m['schedule_text']),
    mode: _s(m['mode']),
    location: _s(m['location']),
    price: num.tryParse(_s(m['price'])) ?? 0,
    seats: int.tryParse(_s(m['seats'])),
    phone: _s(m['contact_phone']),
    details: _s(m['details']),
    cover: _s(m['cover_image_path']),
  );

  bool get isFree => price <= 0;
  bool get isOnline => mode.contains('أونلاين');

  /// Iraqi mobile number in international form for WhatsApp, or empty.
  String get whatsappNumber {
    var d = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('00964')) d = d.substring(2);
    if (d.startsWith('07') && d.length == 11) d = '964${d.substring(1)}';
    if (d.startsWith('7') && d.length == 10) d = '964$d';
    return d.startsWith('9647') && d.length == 13 ? d : '';
  }

  String get startText {
    final s = startDate;
    if (s == null) return '';
    return '${s.year}/${s.month.toString().padLeft(2, '0')}/${s.day.toString().padLeft(2, '0')}';
  }
}
