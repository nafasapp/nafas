import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core.dart';

void main() {
  test('every breathing pattern has a positive cycle', () {
    for (final p in patterns) {
      expect(p.cycle, greaterThan(0));
    }
  });
}
