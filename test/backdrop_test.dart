import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/ui/backdrop.dart';

void main() {
  test('texture is fixed, mostly subtle, with a few bronze specks', () {
    final counts = List.filled(backdropShades.length + 1, 0);
    const n = 200;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final s = backdropShade(x, y);
        expect(s, backdropShade(x, y));
        counts[s + 1]++;
      }
    }
    double share(int shade) => counts[shade + 1] / (n * n);
    expect(share(-1), inInclusiveRange(0.2, 0.7), reason: 'bare background');
    for (final s in [0, 1, 2]) {
      expect(share(s), greaterThan(0.03), reason: 'shade $s shows');
    }
    expect(share(3), inExclusiveRange(0, 0.01), reason: 'specks are rare');
  });
}
