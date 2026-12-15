import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/typography.dart';

void main() {
  test('西文弯引号拉直，中文引号不动', () {
    expect(fixApostrophes('Xbox’s next Halo game'), 'Xbox\'s next Halo game');
    expect(fixApostrophes('2021’s Halo Infinite'), '2021\'s Halo Infinite');
    expect(fixApostrophes('the studios’ plans'), 'the studios\' plans');
    // 中文里成对的引号必须保留。
    expect(fixApostrophes('他说“苹果很好”'), '他说“苹果很好”');
    expect(fixApostrophes(''), '');
  });

  test('demo 内容进模型时已经过校正', () {
    final item = DigestItem.demo({
      'id': 'a1',
      'title': 'Xbox’s next Halo game',
      'summary': 'Halo fans waited for 2021’s entry',
      'body': ['It’s a remake.'],
    });
    expect(item.title.contains('’'), isFalse);
    expect(item.rawSummary.contains('’'), isFalse);
    expect(item.body.first, 'It\'s a remake.');
    expect(item.aiSummary, isFalse);
  });
}
