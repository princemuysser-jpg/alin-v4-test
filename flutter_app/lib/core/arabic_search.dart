/// Makes Arabic search forgiving: ملزمه finds ملزمة, اسعار finds أسعار,
/// and diacritics, tatweel and extra spaces are ignored.
String normalizeArabicSearch(String value) {
  var text = value.toLowerCase();
  text = text.replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '');
  text = text
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < arabicDigits.length; i++) {
    text = text.replaceAll(arabicDigits[i], '$i');
  }
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}
