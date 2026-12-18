import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns a sign-in failure into one short Arabic sentence.
///
/// The sign-in service answers errors with `{ok:false, error:"..."}`; the
/// client library wraps that in a FunctionException whose text is not meant
/// for people, so the message is taken out of it here.
String businessLoginErrorText(Object error) {
  if (error is TimeoutException) {
    return 'الاتصال بطيء. تأكد من الإنترنت وحاول مرة ثانية';
  }
  if (error is FunctionException) {
    final message = _messageFrom(error.details);
    if (message != null) return message;
    if (error.status == 429) {
      return 'محاولات كثيرة. انتظر شوية وحاول مرة ثانية';
    }
    if (error.status >= 500) {
      return 'خدمة الدخول ما تستجيب هسه. حاول بعد دقائق';
    }
    return 'اسم المستخدم أو كلمة المرور غير صحيحة';
  }
  final text = '$error'.replaceFirst('Exception: ', '').trim();
  final lower = text.toLowerCase();
  if (lower.contains('failed host lookup') ||
      lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('xmlhttprequest') ||
      lower.contains('network')) {
    return 'ماكو اتصال بالإنترنت. تأكد من الشبكة وحاول مرة ثانية';
  }
  if (text.isEmpty || text.startsWith('{') || text.length > 160) {
    return 'تعذر تسجيل الدخول حالياً';
  }
  return text;
}

String? _messageFrom(dynamic details) {
  dynamic data = details;
  if (data is String) {
    final trimmed = data.trim();
    if (trimmed.isEmpty) return null;
    try {
      data = jsonDecode(trimmed);
    } catch (_) {
      return trimmed.length <= 160 ? trimmed : null;
    }
  }
  if (data is Map) {
    for (final key in const ['error', 'message', 'msg']) {
      final value = '${data[key] ?? ''}'.trim();
      if (value.isNotEmpty && value != 'null') return value;
    }
  }
  return null;
}
