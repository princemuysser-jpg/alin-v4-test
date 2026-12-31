import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Drawn, coloured icons in the منصة آلين colours (blue, turquoise, orange).
class AlinIcons {
  const AlinIcons._();

  static const _b = '#00369A';
  static const _c = '#01B4CB';
  static const _o = '#F8AB2B';

  static const booklet = '''<svg viewBox="0 0 40 40"><rect x="7" y="5" width="26" height="31" rx="4" fill="$_b"/><rect x="7" y="5" width="7" height="31" rx="3" fill="$_c"/><rect x="17" y="12" width="12" height="3" rx="1.5" fill="#fff"/><rect x="17" y="18" width="9" height="2.5" rx="1.25" fill="#9DB9EC"/><path d="M25 5 h6 v10 l-3 -2.4 l-3 2.4z" fill="$_o"/></svg>''';

  static const stationery = '''<svg viewBox="0 0 40 40"><rect x="4" y="26" width="30" height="8" rx="2" fill="$_c" transform="rotate(-20 19 30)"/><g transform="rotate(35 20 20)"><rect x="16" y="3" width="8" height="24" rx="2" fill="$_o"/><rect x="16" y="3" width="8" height="5" rx="2" fill="$_b"/><path d="M16 27 h8 l-4 8z" fill="#FFE2B0"/><path d="M19 32.5 h2 l-1 2.5z" fill="#0E1B33"/></g></svg>''';

  static const books = '''<svg viewBox="0 0 40 40"><rect x="6" y="9" width="8" height="26" rx="2" fill="$_b"/><rect x="15" y="5" width="8" height="30" rx="2" fill="$_c"/><rect x="25" y="11" width="8" height="25" rx="2" fill="$_o" transform="rotate(10 29 23)"/><rect x="6" y="14" width="8" height="2" fill="#7FA2E0"/><rect x="15" y="10" width="8" height="2" fill="#B9EEF4"/></svg>''';

  static const gift = '''<svg viewBox="0 0 40 40"><rect x="6" y="17" width="28" height="19" rx="3" fill="$_o"/><rect x="4" y="12" width="32" height="8" rx="2.5" fill="#FFC662"/><rect x="17" y="12" width="6" height="24" fill="$_b"/><path d="M20 12 C14 4 8 8 12 12z" fill="$_c"/><path d="M20 12 C26 4 32 8 28 12z" fill="$_c"/></svg>''';

  static const deals = '''<svg viewBox="0 0 40 40"><path d="M6 8 a2 2 0 0 1 2 -2 h13 l13 13 a2 2 0 0 1 0 2.8 l-12.2 12.2 a2 2 0 0 1 -2.8 0 l-13 -13z" fill="$_o"/><circle cx="13" cy="13" r="3" fill="#fff"/><path d="M17 27 l10 -10" stroke="$_b" stroke-width="2.6" stroke-linecap="round"/><circle cx="18" cy="20" r="2" fill="$_b"/><circle cx="25" cy="25" r="2" fill="$_b"/></svg>''';

  static const all = '''<svg viewBox="0 0 40 40"><rect x="6" y="6" width="12" height="12" rx="3.5" fill="$_b"/><rect x="22" y="6" width="12" height="12" rx="3.5" fill="$_c"/><rect x="6" y="22" width="12" height="12" rx="3.5" fill="$_o"/><rect x="22" y="22" width="12" height="12" rx="3.5" fill="#9DB9EC"/></svg>''';

  static const banner = '''<svg viewBox="0 0 104 104"><rect x="18" y="22" width="56" height="70" rx="8" fill="$_b" transform="rotate(-8 46 57)"/><rect x="30" y="16" width="56" height="70" rx="8" fill="#fff" stroke="#B9E8EF" stroke-width="2"/><rect x="30" y="16" width="14" height="70" rx="6" fill="$_c"/><rect x="52" y="30" width="26" height="5" rx="2.5" fill="$_b"/><rect x="52" y="41" width="20" height="4" rx="2" fill="#B5C7E6"/><rect x="52" y="50" width="24" height="4" rx="2" fill="#B5C7E6"/><path d="M70 16 h12 v22 l-6 -5 l-6 5 z" fill="$_o"/></svg>''';

  static const scooter = '''<svg viewBox="0 0 50 50"><rect x="22" y="10" width="16" height="13" rx="3" fill="$_o"/><path d="M6 30 H30 L36 23 H44 V32 H6Z" fill="#fff"/><circle cx="13" cy="37" r="6.5" fill="$_c"/><circle cx="38" cy="37" r="6.5" fill="$_c"/><path d="M0 22 H8 M2 27 H7" stroke="#9FE6F0" stroke-width="2.5" stroke-linecap="round"/></svg>''';

  /// White on the blue header: a chat bubble with a smile.
  static const support = '''<svg viewBox="0 0 24 24"><path d="M12 3.2 C6.8 3.2 2.8 6.7 2.8 11.2 C2.8 13.6 3.9 15.7 5.7 17.2 L5 20.8 L9 18.8 C10 19.1 11 19.2 12 19.2 C17.2 19.2 21.2 15.7 21.2 11.2 C21.2 6.7 17.2 3.2 12 3.2Z" fill="none" stroke="#fff" stroke-width="1.9" stroke-linejoin="round"/><circle cx="8.9" cy="9.6" r="1.25" fill="#fff"/><circle cx="15.1" cy="9.6" r="1.25" fill="#fff"/><path d="M8.3 12.8 C9.9 15 14.1 15 15.7 12.8" fill="none" stroke="$_o" stroke-width="2" stroke-linecap="round"/></svg>''';

  static const emptyBag = '''<svg viewBox="0 0 80 80"><circle cx="40" cy="42" r="34" fill="#E7EFFD"/><path d="M20 30 H60 L57 64 a4 4 0 0 1 -4 3.6 H27 a4 4 0 0 1 -4 -3.6Z" fill="$_b"/><path d="M30 30 V25 a10 10 0 0 1 20 0 V30" fill="none" stroke="$_c" stroke-width="4" stroke-linecap="round"/><circle cx="58" cy="22" r="8" fill="$_o"/><path d="M55 22 h6" stroke="#3A2400" stroke-width="2.4" stroke-linecap="round"/></svg>''';

  /// Bottom bar icons: coloured when selected, grey otherwise.
  static String home(bool on, String grey) => on
      ? '''<svg viewBox="0 0 24 24"><path d="M3 11 L12 3.5 L21 11 V20 a1.5 1.5 0 0 1 -1.5 1.5 H15 V15 H9 V21.5 H4.5 A1.5 1.5 0 0 1 3 20Z" fill="$_b" stroke="$_b" stroke-width="1.8" stroke-linejoin="round"/><rect x="10" y="15" width="4" height="6.5" fill="$_o"/></svg>'''
      : '''<svg viewBox="0 0 24 24"><path d="M3 11 L12 3.5 L21 11 V20 a1.5 1.5 0 0 1 -1.5 1.5 H15 V15 H9 V21.5 H4.5 A1.5 1.5 0 0 1 3 20Z" fill="none" stroke="$grey" stroke-width="1.8" stroke-linejoin="round"/></svg>''';

  static String favorite(bool on, String grey) => '''<svg viewBox="0 0 24 24"><path d="M12 20.5 C4 15 2.5 11 2.5 8.2 A4.7 4.7 0 0 1 12 6.3 A4.7 4.7 0 0 1 21.5 8.2 C21.5 11 20 15 12 20.5Z" fill="${on ? '#E0465A' : 'none'}" stroke="${on ? '#E0465A' : grey}" stroke-width="1.8" stroke-linejoin="round"/></svg>''';

  static String tracking(bool on, String grey) {
    final c = on ? _b : grey;
    return '''<svg viewBox="0 0 48 48"><path d="M8 38 C14 30 20 34 24 28 S30 22 32 26" fill="none" stroke="${on ? _c : grey}" stroke-width="3.5" stroke-linecap="round" stroke-dasharray="1 7"/><circle cx="9" cy="38" r="5" fill="${on ? _o : grey}"/><path d="M34 4 C28 4 24 8.5 24 14 C24 21 34 30 34 30 C34 30 44 21 44 14 C44 8.5 40 4 34 4Z" fill="${on ? c : 'none'}" stroke="$c" stroke-width="3.5"/><circle cx="34" cy="14" r="4.5" fill="${on ? '#fff' : c}"/></svg>''';
  }

  static String account(bool on, String grey) {
    final c = on ? _b : grey;
    return '''<svg viewBox="0 0 24 24"><circle cx="12" cy="8" r="4.2" fill="${on ? c : 'none'}" stroke="$c" stroke-width="1.8"/><path d="M4 21 a8 7 0 0 1 16 0Z" fill="${on ? _c : 'none'}" stroke="${on ? _c : c}" stroke-width="1.8" stroke-linejoin="round"/></svg>''';
  }

  static String plus(String color) => '''<svg viewBox="0 0 24 24"><path d="M12 5 V19 M5 12 H19" stroke="$color" stroke-width="2.6" stroke-linecap="round"/></svg>''';

  /// «أ. فلان» unless the stored name already starts with a title.
  static String teacherTitle(String name) {
    final n = name.trim();
    if (n.isEmpty) return '';
    if (RegExp(r'^(أ\.|ا\.|أ\s|استاذ|أستاذ|الأستاذ|الاستاذ|د\.|دكتور|الدكتور|م\.)').hasMatch(n)) return n;
    return 'أ. $n';
  }

  static String bag(String color) => '''<svg viewBox="0 0 24 24"><path d="M5 8 H19 L18 20 a1.5 1.5 0 0 1 -1.5 1.4 H7.5 A1.5 1.5 0 0 1 6 20Z" fill="$color"/><path d="M8.5 8 V6.5 a3.5 3.5 0 0 1 7 0 V8" fill="none" stroke="$color" stroke-width="1.8"/></svg>''';

  /// Picks the drawn icon for a store category.
  static String forCategory(String type, String name) {
    final t = type.trim().toLowerCase();
    final n = name.trim();
    if (t == 'all') return all;
    if (t == 'deal' || n.contains('عروض')) return deals;
    if (t.startsWith('booklet') || n.contains('ملاز') || n.contains('ملزم')) return booklet;
    if (t.startsWith('gift') || n.contains('هدا') || n.contains('هدي')) return gift;
    if (n.contains('كتب') || n.contains('كتاب') || t == 'books' || t == 'book') return books;
    if (t.startsWith('station') || n.contains('قرطاس')) return stationery;
    return all;
  }

  /// Soft background for a category tile.
  static Color tileFor(String svg, bool dark) {
    if (dark) return const Color(0xFF172742);
    if (identical(svg, stationery) || identical(svg, deals)) return const Color(0xFFFFF2DC);
    if (identical(svg, books)) return const Color(0xFFE1F6F9);
    if (identical(svg, gift)) return const Color(0xFFFDE8EA);
    return const Color(0xFFE7EFFD);
  }
}

/// Shows one of [AlinIcons] at the given size.
class AlinSvg extends StatelessWidget {
  final String svg;
  final double size;
  const AlinSvg(this.svg, {super.key, this.size = 24});

  @override
  Widget build(BuildContext context) =>
      SvgPicture.string(svg, width: size, height: size, fit: BoxFit.contain);
}
