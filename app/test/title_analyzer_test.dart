import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/keyword_library.dart';
import 'package:sift/services/title_analyzer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await KeywordLibrary.instance.load();
  });

  test('extracts concrete tech terms from a headline', () {
    final signal =
        TitleAnalyzer.instance.analyzeSync('阿里开源 Qwen4 大模型，推理成本再降一半');
    expect(signal.keywords, isNotEmpty);
    expect(signal.keywords.join(' ').toLowerCase(), contains('qwen'));
    expect(signal.keywordScore, greaterThan(0));
    expect(signal.category, isNot('综合'));
  });

  test('covers life and food headlines, not only tech', () {
    final life = TitleAnalyzer.instance.analyzeSync('厨房油污不用愁，五个小妙招一次讲清');
    expect(life.keywords, isNotEmpty);
    expect(life.category, anyOf('life', '生活', '综合'));

    final food = TitleAnalyzer.instance.analyzeSync('零失败戚风蛋糕配方，空气炸锅也能做');
    expect(food.keywords, isNotEmpty);
    expect(food.keywords.join(' '),
        anyOf(contains('蛋糕'), contains('空气炸锅'), contains('配方')));
  });

  test('keeps academic and English headlines readable', () {
    final academic =
        TitleAnalyzer.instance.analyzeSync('Nature：睡眠如何影响记忆，神经机制有了新证据');
    expect(academic.keywords, isNotEmpty);
    expect(academic.keywords.join(' ').toLowerCase(), contains('nature'));

    final english = TitleAnalyzer.instance
        .analyzeSync('A simple way to bake better sourdough bread at home');
    expect(english.keywords, isNotEmpty);
  });

  test('falls back to a short phrase when the lexicon misses', () {
    final signal = TitleAnalyzer.instance.analyzeSync('周末去江边散步');
    expect(signal.keywords, isNotEmpty);
    expect(signal.keywords.first.length, lessThanOrEqualTo(12));
  });
}
