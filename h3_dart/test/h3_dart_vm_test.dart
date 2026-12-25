@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:h3_dart/h3_dart.dart';
import 'package:h3_ffi/h3_ffi.dart';

void main() async {
  final h3Factory = const H3Factory();

  test('H3Factory tests', () async {
    expect(
      () => h3Factory.byUrl(),
      throwsA(isA<UnsupportedError>()),
      reason: 'H3Factory.byUrl throws error',
    );

    final h3 = h3Factory.process();
    expect(
      h3,
      isA<H3Ffi>(),
      reason: 'H3Factory.process returns H3Ffi',
    );
    expect(
      h3.isValidCell(BigInt.parse('0x85283473fffffff')),
      true,
      reason: 'H3 built by the build hook is loaded without a library path',
    );
  });
}
