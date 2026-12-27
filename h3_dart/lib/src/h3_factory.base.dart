import 'package:h3_common/h3_common.dart';
import 'package:h3_web/constants.dart';

/// H3Factory is used to build H3 instance
abstract class BaseH3Factory {
  /// Loads H3 for the current platform
  /// ```dart
  /// final h3 = h3Factory.process();
  /// h3.degsToRads(123);
  /// ```
  ///
  /// On the VM, uses the H3 C library that the build hook of h3_ffi compiles
  /// from source and bundles with your app.
  ///
  /// On Web, uses h3-js that is already loaded on the page, so the `<script>`
  /// tag of h3-js must run before your app. Use [byUrl] to load it automatically.
  H3 process();

  /// Loads h3-js from [libraryUrl] if it is not on the page yet, then loads H3
  /// ```dart
  /// final h3 = await h3Factory.byUrl();
  /// h3.degsToRads(123);
  /// ```
  ///
  /// Only available on Web, use [process] on other platforms.
  Future<H3> byUrl({String libraryUrl = defaultH3JsUrl});
}
