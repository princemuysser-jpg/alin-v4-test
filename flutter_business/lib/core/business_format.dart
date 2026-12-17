/// Shared number formatting for business screens.
class BusinessFormat {
  static num number(dynamic value) => num.tryParse('$value') ?? 0;

  /// Groups thousands with a comma: 246000 -> 246,000.
  static String grouped(dynamic value) {
    final rounded = number(value).round();
    final digits = rounded.abs().toString();
    final out = StringBuffer(rounded < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  static String money(dynamic value) => '${grouped(value)} د.ع';
}
