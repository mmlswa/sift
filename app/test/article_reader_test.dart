import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/article_reader.dart';

void main() {
  test('从新闻页提取正文段落并跳过导航和责任编辑', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response
        ..headers.contentType = ContentType.html
        ..write('''
<!doctype html><html><head><meta charset="utf-8"><title>测试</title>
<script>var hidden = "脚本内容";</script><style>.ad { color: red; }</style></head>
<body><nav>首页 科技 财经</nav>
<article><h1>一个标题</h1>
<p>第一段正文，讲的是端侧模型和本地推理，长度足够被当成正文保留下来。</p>
<p>第二段正文，包含 &amp; 和 &ldquo;引号&rdquo;，也应该被正确还原。</p>
<p>太短</p>
<p>责任编辑：张三</p>
</article><footer>版权声明</footer></body></html>
''');
      request.response.close();
    });

    final url = 'http://127.0.0.1:${server.port}/article.html';
    final paragraphs = await ArticleReader.instance.fetch(url);

    expect(paragraphs.length, 2);
    expect(paragraphs.first, contains('端侧模型'));
    expect(paragraphs.last, contains('&'));
    expect(paragraphs.last, contains('“引号”'));
    expect(paragraphs.any((p) => p.contains('脚本内容')), isFalse);
    expect(paragraphs.any((p) => p.contains('责任编辑')), isFalse);

    await server.close(force: true);
  });

  test('非 2xx 页面安静返回空列表', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response.statusCode = 404;
      request.response.close();
    });

    final result = await ArticleReader.instance
        .fetch('http://127.0.0.1:${server.port}/missing');
    expect(result, isEmpty);

    await server.close(force: true);
  });
}
