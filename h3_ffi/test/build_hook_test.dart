import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

@Native<Double Function(Double)>(
  symbol: 'degsToRads',
  assetId: 'package:h3_ffi/src/generated/h3_native.dart',
)
external double _degsToRads(double degrees);

@Native<Int32 Function(Int32, Pointer<Int64>)>(
  symbol: 'getNumCells',
  assetId: 'package:h3_ffi/src/generated/h3_native.dart',
)
external int _getNumCells(int res, Pointer<Int64> out);

void main() {
  test('H3 built by the build hook is callable through @Native', () {
    expect(_degsToRads(180), closeTo(3.141592653589793, 1e-12));
    final out = calloc<Int64>();
    try {
      expect(_getNumCells(0, out), 0);
      expect(out.value, 122);
      expect(_getNumCells(15, out), 0);
      expect(out.value, 569707381193162);
    } finally {
      calloc.free(out);
    }
  });
}
