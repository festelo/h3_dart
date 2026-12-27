import 'package:h3_dart/h3_dart.dart';

void main() {
  final h3 = const H3Factory().process();

  final isValid = h3.isValidCell(BigInt.parse('0x85283473fffffff'));
  print('0x85283473fffffff is valid hex: $isValid');
}
