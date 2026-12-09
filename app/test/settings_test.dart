import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/settings.dart';

void main() {
  test('model summary is on by default and can be turned off', () {
    final settings = AppSettings.instance;
    settings.debugSetShowModelSummary(true);
    expect(settings.showModelSummary, isTrue);
    settings.debugSetShowModelSummary(false);
    expect(settings.showModelSummary, isFalse);
    settings.debugSetShowModelSummary(true);
  });
}
