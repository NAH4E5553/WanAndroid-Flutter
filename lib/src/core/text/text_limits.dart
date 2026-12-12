const int maxSearchLength = 200;

String limitSearchText(String text) => _utf16Prefix(text, maxSearchLength);

String limitHistoryTitle(String title) => _utf16Prefix(title, 200);

/// 按 UTF-16 代码单元限制长度，避免截断后留下孤立的高代理项。
String _utf16Prefix(String text, int maxLength) {
  if (text.length <= maxLength) return text;
  final last = text.codeUnitAt(maxLength - 1);
  final splitsPair = last >= 0xD800 && last <= 0xDBFF;
  return text.substring(0, splitsPair ? maxLength - 1 : maxLength);
}
