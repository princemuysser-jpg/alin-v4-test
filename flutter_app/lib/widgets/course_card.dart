import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/alin_theme.dart';
import '../core/app_scope.dart';
import '../models/teacher_course.dart';
import 'alin_network_image.dart';

String _money(num v) {
  final s = v.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '$b د.ع';
}

/// Cover of a course: its picture, or a branded panel with the subject.
class _CourseCover extends StatelessWidget {
  final TeacherCourse course;
  final double radius;
  const _CourseCover({required this.course, this.radius = 18});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [AlinTheme.blueDeep, AlinTheme.blueBright, AlinTheme.cyan],
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            end: -18,
            bottom: -22,
            child: Icon(
              Icons.co_present_rounded,
              size: 120,
              color: Colors.white.withValues(alpha: .12),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                course.subject.isEmpty ? 'دورة' : course.subject,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (course.cover.isEmpty)
            fallback
          else
            AlinNetworkImage(path: course.cover, fit: BoxFit.cover),
          PositionedDirectional(
            top: 8,
            start: 8,
            child: _ModeChip(course: course),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final TeacherCourse course;
  const _ModeChip({required this.course});

  @override
  Widget build(BuildContext context) {
    if (course.mode.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            course.isOnline ? Icons.wifi_rounded : Icons.location_on_rounded,
            size: 13,
            color: AlinTheme.blue,
          ),
          const SizedBox(width: 4),
          Text(
            course.mode,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AlinTheme.blue,
            ),
          ),
        ],
      ),
    );
  }
}

/// Card used on the store home shelf and in the full course list.
class CourseCard extends StatelessWidget {
  final TeacherCourse course;
  const CourseCard({super.key, required this.course});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showCourseDetails(context, course),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AlinTheme.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _CourseCover(course: course, radius: 15),
              ),
              const SizedBox(height: 8),
              Text(
                course.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w900,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.person_rounded, size: 15, color: AlinTheme.muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      course.teacherName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AlinTheme.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  if (course.startText.isNotEmpty) ...[
                    const Icon(Icons.event_rounded, size: 15, color: AlinTheme.blue),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'يبدأ ${course.startText}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AlinTheme.blue,
                        ),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AlinTheme.softOrange,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      course.isFree ? 'مجانية' : _money(course.price),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: AlinTheme.onOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showCourseDetails(BuildContext context, TeacherCourse course) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .86,
      minChildSize: .5,
      maxChildSize: .95,
      builder: (context, scroll) => _CourseDetails(course: course, scroll: scroll),
    ),
  );
}

class _CourseDetails extends StatelessWidget {
  final TeacherCourse course;
  final ScrollController scroll;
  const _CourseDetails({required this.course, required this.scroll});

  Future<void> _open(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final info = <(IconData, String, String)>[
      if (course.subject.isNotEmpty) (Icons.menu_book_rounded, 'المادة', course.subject),
      if (course.grade.isNotEmpty) (Icons.school_rounded, 'الصف', course.grade),
      if (course.startText.isNotEmpty) (Icons.event_rounded, 'تبدأ', course.startText),
      if (course.schedule.isNotEmpty) (Icons.schedule_rounded, 'الأوقات', course.schedule),
      if (course.mode.isNotEmpty)
        (course.isOnline ? Icons.wifi_rounded : Icons.groups_rounded, 'نوع الدورة', course.mode),
      if (course.location.isNotEmpty) (Icons.location_on_rounded, 'المكان', course.location),
      if (course.seats != null) (Icons.event_seat_rounded, 'المقاعد', '${course.seats} مقعد'),
    ];
    final wa = course.whatsappNumber;
    final message = Uri.encodeComponent(
      'هلا أستاذ، شفت دورة «${course.title}» بمنصة آلين وأريد أسجل.',
    );
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        AspectRatio(aspectRatio: 16 / 9, child: _CourseCover(course: course)),
        const SizedBox(height: 14),
        Text(
          course.title,
          style: TextStyle(
            fontSize: 21,
            height: 1.35,
            fontWeight: FontWeight.w900,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AlinTheme.softBlue,
              child: Text(
                course.teacherName.isEmpty ? 'أ' : course.teacherName.characters.first,
                style: const TextStyle(color: AlinTheme.blue, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                course.teacherName,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AlinTheme.orange,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                course.isFree ? 'مجانية' : _money(course.price),
                style: const TextStyle(
                  color: AlinTheme.onOrange,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AlinTheme.softBlue.withValues(alpha: .6),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (var i = 0; i < info.length; i++) ...[
                if (i > 0) Divider(height: 1, color: AlinTheme.line.withValues(alpha: .8)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(info[i].$1, size: 19, color: AlinTheme.blue),
                      const SizedBox(width: 9),
                      SizedBox(
                        width: 82,
                        child: Text(
                          info[i].$2,
                          style: const TextStyle(color: AlinTheme.muted, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          info[i].$3,
                          style: const TextStyle(fontWeight: FontWeight.w800, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (course.details.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('عن الدورة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(course.details, style: const TextStyle(height: 1.75)),
        ],
        if (course.phone.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              if (wa.isNotEmpty) ...[
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1FA855),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      onPressed: () => _open(Uri.parse('https://wa.me/$wa?text=$message')),
                      icon: const Icon(Icons.chat_rounded),
                      label: const Text('سجّل بالواتساب', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    onPressed: () => _open(Uri(scheme: 'tel', path: course.phone)),
                    icon: const Icon(Icons.call_rounded),
                    label: const Text('اتصل بالأستاذ', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// All published courses, opened from "عرض الكل" on the store home.
class CoursesScreen extends StatelessWidget {
  const CoursesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1100 ? 4 : width >= 700 ? 3 : 2;
    final courses = c.courses;
    return Scaffold(
      appBar: AppBar(title: const Text('دورات الأساتذة')),
      body: courses.isEmpty
          ? const Center(child: Text('ماكو دورات منشورة حالياً'))
          : GridView.builder(
              padding: EdgeInsets.all(width >= 700 ? 20 : 12),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: width >= 700 ? .9 : .7,
              ),
              itemCount: courses.length,
              itemBuilder: (_, i) => CourseCard(course: courses[i]),
            ),
    );
  }
}
