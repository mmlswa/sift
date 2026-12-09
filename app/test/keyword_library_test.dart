import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/keyword_library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the bundled lexicon and matches Chinese tech terms', () async {
    await KeywordLibrary.instance.load();
    expect(KeywordLibrary.instance.size, greaterThan(2000));

    final hits = KeywordLibrary.instance.match(
      '阿里开源 Qwen 大模型，模型推理成本下降，芯片供应改善',
    );
    final terms = hits.map((e) => e.term).toList();
    expect(terms, contains('Qwen'));
    expect(terms, anyOf(contains('大模型'), contains('开源模型'), contains('模型推理')));
  });

  test('does not match short latin terms inside unrelated words', () async {
    await KeywordLibrary.instance.load();
    final hits = KeywordLibrary.instance.match('He said the detail is fine');
    final terms = hits.map((e) => e.term.toLowerCase()).toList();
    expect(terms, isNot(contains('ai')));
  });
}
