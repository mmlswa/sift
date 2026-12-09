import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/image_extractor.dart';

void main() {
  group('ImageExtractor', () {
    test('prefers a large media:content over a thumbnail', () {
      const block = '''
        <media:thumbnail url="https://cdn.example.com/thumb.jpg" width="120" height="90" />
        <media:content url="https://cdn.example.com/cover.jpg" width="1200" height="630" type="image/jpeg" />
      ''';
      expect(
        ImageExtractor.fromFeedBlock(block, 'https://example.com/post/1'),
        'https://cdn.example.com/cover.jpg',
      );
    });

    test('keeps declared image dimensions for layout', () {
      const block = '''
        <media:content url="https://cdn.example.com/cover.jpg" width="320" height="180" type="image/jpeg" />
      ''';
      final image =
          ImageExtractor.pickFromFeedBlock(block, 'https://example.com/post/1');
      expect(image?.url, 'https://cdn.example.com/cover.jpg');
      expect(image?.width, 320);
      expect(image?.height, 180);
      expect(image?.isLowRes, isTrue);
    });

    test('resolves relative and protocol-relative image URLs', () {
      const block = '<img src="/img/hero.webp" width="960" height="540">';
      expect(
        ImageExtractor.fromFeedBlock(block, 'https://example.com/post/1'),
        'https://example.com/img/hero.webp',
      );
      expect(
        ImageExtractor.resolveUrl(
            'https://example.com/post/1', '//cdn.example.com/a.png'),
        'https://cdn.example.com/a.png',
      );
      expect(
        ImageExtractor.resolveUrl(
            'http://example.com/post/1', '//cdn.example.com/a.png'),
        'http://cdn.example.com/a.png',
      );
    });

    test('keeps an http image host instead of forcing https', () {
      expect(
        ImageExtractor.resolveUrl(
            'http://example.com/post/1', 'http://img.example.com/a.jpg'),
        'http://img.example.com/a.jpg',
      );
    });

    test('reads escaped inline images and srcset', () {
      const block = '''
        &lt;img src="/fallback.jpg" srcset="/small.jpg 320w, /large.jpg 1280w"&gt;
      ''';
      expect(
        ImageExtractor.fromFeedBlock(block, 'https://example.com/post/1'),
        'https://example.com/large.jpg',
      );
    });

    test('reads an Atom enclosure link and ignores a logo', () {
      const block = '''
        <link rel="enclosure" type="image/jpeg" href="https://cdn.example.com/photo.jpg" />
        <img src="https://cdn.example.com/logo.png" width="1200" height="800">
        <img src="https://static.oschina.net/new-osc/img/logo_osc.png" width="1200" height="800">
      ''';
      expect(
        ImageExtractor.fromFeedBlock(block, 'https://example.com/post/1'),
        'https://cdn.example.com/photo.jpg',
      );
    });

    test('prefers Open Graph over inline article images', () {
      const html = '''
        <html><head>
        <meta property="og:image" content="https://cdn.example.com/og.jpg" />
        </head><body>
        <img src="/body.jpg" width="1200" height="800">
        </body></html>
      ''';
      expect(
        ImageExtractor.fromHtml(html, 'https://example.com/post/1'),
        'https://cdn.example.com/og.jpg',
      );
    });

    test('reads Open Graph image dimensions for proportional layout', () {
      const html = '''
        <html><head>
        <meta property="og:image" content="https://cdn.example.com/og.jpg" />
        <meta property="og:image:width" content="1200" />
        <meta property="og:image:height" content="630" />
        </head></html>
      ''';
      final image =
          ImageExtractor.pickFromHtml(html, 'https://example.com/post/1');
      expect(image?.url, 'https://cdn.example.com/og.jpg');
      expect(image?.width, 1200);
      expect(image?.height, 630);
      expect(image?.aspect, closeTo(1.904, 0.001));
    });

    test('ignores an Open Graph logo and falls back to an article photo', () {
      const html = '''
        <html><head>
        <meta property="og:image" content="https://cdn.example.com/logo_og.png" />
        </head><body>
        <img src="/body.jpg" width="1200" height="800">
        </body></html>
      ''';
      expect(
        ImageExtractor.fromHtml(html, 'https://example.com/post/1'),
        'https://example.com/body.jpg',
      );
    });

    test('ignores a feed share poster', () {
      const block = '''
        <img src="https://images.example.com/uploads/2023/tkrss/share.png" width="750" height="400">
      ''';
      expect(
        ImageExtractor.fromFeedBlock(block, 'https://example.com/post/1'),
        isEmpty,
      );
    });

    test('decodes ampersands and ignores data URLs', () {
      const html = '''
        <meta property="og:image" content="https://cdn.example.com/a.jpg?x=1&amp;y=2" />
        <img src="data:image/gif;base64,AAAA">
      ''';
      expect(
        ImageExtractor.fromHtml(html, 'https://example.com/post/1'),
        'https://cdn.example.com/a.jpg?x=1&y=2',
      );
    });

    test('fetches a cover from an article page', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        request.response.headers.contentType = ContentType.html;
        request.response.write('''
          <html><head>
          <meta property="og:image" content="/media/cover.webp" />
          </head></html>
        ''');
        request.response.close();
      });
      addTearDown(() => server.close(force: true));
      final url = 'http://127.0.0.1:${server.port}/post/1';
      expect(
        await ImageExtractor.instance.fetchCover(url),
        'http://127.0.0.1:${server.port}/media/cover.webp',
      );
    });
  });
}
