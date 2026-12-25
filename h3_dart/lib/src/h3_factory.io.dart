import 'package:h3_ffi/h3_ffi.dart';
import 'package:h3_web/constants.dart';

import 'h3_factory.base.dart';

class H3Factory implements BaseH3Factory {
  const H3Factory();

  @override
  H3 process() => H3Ffi();

  @override
  Future<H3> byUrl({String libraryUrl = defaultH3JsUrl}) {
    throw UnsupportedError(
        'H3Factory.byUrl(...) is not supported under Dart VM');
  }
}
