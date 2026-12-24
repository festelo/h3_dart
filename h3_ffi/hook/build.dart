import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:logging/logging.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) {
      return;
    }
    final packageRoot = input.packageRoot;
    final h3Root = packageRoot.resolve('c/h3/');
    final libDir = Directory.fromUri(h3Root.resolve('src/h3lib/lib/'));
    final sources = libDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.c'))
        .map((f) => f.path)
        .toList()
      ..sort();

    final version = File.fromUri(h3Root.resolve('VERSION'))
        .readAsStringSync()
        .trim()
        .split('.');
    final template = File.fromUri(
      h3Root.resolve('src/h3lib/include/h3api.h.in'),
    ).readAsStringSync();
    final generatedInclude = input.outputDirectoryShared.resolve('include/');
    final header = File.fromUri(generatedInclude.resolve('h3api.h'));
    final headerContents = template
        .replaceAll('@H3_VERSION_MAJOR@', version[0])
        .replaceAll('@H3_VERSION_MINOR@', version[1])
        .replaceAll('@H3_VERSION_PATCH@', version[2]);
    // The generated header is passed through flags instead of includes:
    // native_toolchain_c reports every file in includes as a dependency,
    // and a dependency written during the build forces a rebuild on every
    // run. Its inputs (VERSION, h3api.h.in) are reported below instead.
    if (!header.existsSync() || header.readAsStringSync() != headerContents) {
      header.parent.createSync(recursive: true);
      header.writeAsStringSync(headerContents);
    }

    final builder = CBuilder.library(
      name: 'h3',
      assetName: 'src/generated/h3_native.dart',
      sources: sources,
      includes: [
        h3Root.resolve('src/h3lib/include/').toFilePath(),
      ],
      flags: ['-I${generatedInclude.toFilePath()}'],
      defines: {'H3_PREFIX': '', 'BUILD_SHARED_LIBS': '1', 'BUILDING_H3': '1'},
      libraries: [
        if (input.config.code.targetOS != OS.windows &&
            input.config.code.targetOS != OS.iOS &&
            input.config.code.targetOS != OS.macOS)
          'm',
      ],
    );
    await builder.run(
      input: input,
      output: output,
      logger: Logger('')
        ..level = Level.ALL
        ..onRecord.listen((record) => print(record.message)),
    );
    output.dependencies.addAll([
      for (final s in sources) Uri.file(s),
      h3Root.resolve('VERSION'),
      h3Root.resolve('src/h3lib/include/h3api.h.in'),
    ]);
  });
}
