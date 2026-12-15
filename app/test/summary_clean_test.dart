import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';

void main() {
  test('「点击查看原文」这类导航占位文案不当摘要用', () {
    expect(cleanSummary('点击查看原文>'), '');
    expect(cleanSummary('阅读全文'), '');
    expect(cleanSummary('查看原文 »'), '');
    expect(cleanSummary('Read more'), '');
  });

  test('真实摘要原样保留', () {
    const summary = '罗姆推出 32bit 音频 DAC 芯片 BD34353MWV，封装面积只有旗舰方案的三分之一。';
    expect(cleanSummary(summary), summary);
  });

  test('摘要里残留的标签会被去掉', () {
    expect(cleanSummary('<p>现场报道</p>'), '现场报道');
  });

  test('长句里含「查看原文」不算占位文案', () {
    const summary = '文章结尾提到，读者可以在官网查看原文与完整参数表，链接已在文末列出。';
    expect(cleanSummary(summary), summary);
  });
}
