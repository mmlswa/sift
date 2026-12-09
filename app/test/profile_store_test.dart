import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/profile_store.dart';

void main() {
  group('ProfileStore action weights', () {
    test('save and read later outweigh a plain read', () {
      expect(ProfileStore.actionWeight('save'),
          greaterThan(ProfileStore.actionWeight('read')));
      expect(ProfileStore.actionWeight('read_later'),
          greaterThan(ProfileStore.actionWeight('read')));
    });

    test('fast skip is a limited negative signal', () {
      final skip = ProfileStore.actionWeight('skip_fast');
      expect(skip, lessThan(0));
      expect(skip, greaterThan(-0.3));
    });

    test('read duration only slightly boosts a completed read', () {
      final short = ProfileStore.actionWeight('read', dwellMs: 1);
      final long = ProfileStore.actionWeight('read', dwellMs: 60000);
      expect(long, greaterThan(short));
      expect(long, lessThan(ProfileStore.actionWeight('save')));
    });
  });
}
