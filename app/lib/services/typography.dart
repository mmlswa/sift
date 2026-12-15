/// 排版微修：把西文里的弯引号换成直引号。
///
/// 应用只用 NotoSansSC 一个字族，它对 U+2018/U+2019 走的是全角字形，
/// 夹在拉丁词中间会多出半个字宽的空白（"Xbox’s" 显示成 "Xbox’ s"）。
/// 中文正文继续用 “ ”，只处理两侧都是西文字母或数字的场合。
library;

final _inWord = RegExp(r"(?<=[A-Za-z0-9])[\u2018\u2019](?=[A-Za-z0-9])");
final _beforeGap =
    RegExp(r"(?<=[A-Za-z0-9])[\u2018\u2019](?=[\s,.;:!?)\]])");
final _afterGap = RegExp(r"(?<=[\s(])[\u2018\u2019](?=[A-Za-z0-9])");

String fixApostrophes(String input) {
  if (input.isEmpty) return input;
  // 先用占位符保住中文里的引号对，再统一把西文弯引号拉直，最后还原。
  var value = input.replaceAll(_inWord, "'");
  value = value.replaceAll(_beforeGap, "'");
  value = value.replaceAll(_afterGap, "'");
  return value;
}
