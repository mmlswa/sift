import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/sources.dart';

void main() {
  test('bundled source catalog keeps more than 100 validated feeds', () {
    final file = File('assets/sources/source_catalog.json');
    expect(file.existsSync(), isTrue);
    final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final sources = (map['sources'] as List).cast<Map<String, dynamic>>();
    expect(sources.length, greaterThanOrEqualTo(SourceStore.minSources));

    final urls = sources.map((e) => e['url'].toString()).toList();
    expect(urls.toSet().length, urls.length);
    for (final source in sources) {
      expect(source['name'].toString(), isNotEmpty);
      expect(source['url'].toString(), startsWith('http'));
      expect(source['category'].toString(), isNotEmpty);
    }
  });

  test('catalog covers more than news: life, food, academia and international',
      () {
    final file = File('assets/sources/source_catalog.json');
    final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final sources = (map['sources'] as List).cast<Map<String, dynamic>>();
    final categories = sources.map((e) => e['category'].toString()).toSet();
    final langs = sources.map((e) => e['lang'].toString()).toSet();
    expect(categories.length, greaterThanOrEqualTo(12));
    expect(categories, containsAll(['生活', '美食', '学术']));
    expect(langs.length, greaterThanOrEqualTo(2));
  });

  test('source document keeps the rotation cursor', () {
    final doc = SourceDoc(
      sources: const [SourceEntry(name: 'A', url: 'https://example.com/feed')],
      updatedAt: DateTime(2026),
      discoveredAt: DateTime(2026),
      cursor: 7,
    );
    final restored = SourceDoc.fromJson(doc.toJson());
    expect(restored.cursor, 7);
    expect(restored.sources.single.category, '综合');
  });
}
