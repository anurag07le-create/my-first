import 'package:flutter_test/flutter_test.dart';
import 'package:my_first/core/format.dart';
import 'package:my_first/models/lot.dart';

void main() {
  group('money', () {
    test('whole rupees, no paise', () {
      expect(money(42500), '₹42,500');
    });
    test('fractional shows paise', () {
      expect(money(42500.5), contains('42,500.5'));
    });
  });

  group('lot label', () {
    test('pads to 3 digits', () => expect(lotLabel(14), '014'));
  });

  group('line quantity carry-forward', () {
    LotLine line({required int qty, int? rs, int? rt, int? ri, int stage = 0}) => LotLine(
          id: '1', lotId: 'l', groupId: 'g', idx: 0, size: 'L', qty: qty, stage: stage,
          recvStitch: rs, recvTrim: rt, recvIron: ri,
        );

    test('q2 uses received-at-stitching when present', () {
      expect(line(qty: 40, rs: 38).q2, 38);
      expect(line(qty: 40).q2, 40);
    });
    test('shortage carried forward through trimming and ironing', () {
      final l = line(qty: 40, rs: 38, rt: 37, ri: 36, stage: 5);
      expect(l.q2, 38);
      expect(l.q3, 37);
      expect(l.q4, 36);
      expect(l.currentQty, 36);
    });
    test('effective qty before QC is the cut quantity', () {
      expect(line(qty: 40, stage: 1).effectiveQty, 40);
    });
  });
}
