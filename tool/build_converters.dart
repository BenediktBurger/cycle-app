// Builds the hosted converter page for local preview: compile the Dart web
// entrypoint and copy the static page assets into build/converters/.

import 'dart:io';

const _outputDirectory = 'build/converters';
const _pageDirectory = 'pages/converters';
const _entryPoint = 'tool/converters/main.dart';
const _assets = ['index.html', 'styles.css'];

Future<void> main() async {
  final output = Directory(_outputDirectory);
  if (output.existsSync()) output.deleteSync(recursive: true);
  output.createSync(recursive: true);

  final compile = await Process.run(Platform.resolvedExecutable, [
    'compile',
    'js',
    '-O2',
    '--no-source-maps',
    _entryPoint,
    '-o',
    '$_outputDirectory/converter.js',
  ]);
  stdout.write(compile.stdout);
  stderr.write(compile.stderr);
  if (compile.exitCode != 0) {
    stderr.writeln(
      'converter build: dart compile js exited ${compile.exitCode}',
    );
    exitCode = compile.exitCode;
    return;
  }

  // dart compile js also writes a build dependency manifest; only the three
  // page assets are served.
  final dependencies = File('$_outputDirectory/converter.js.deps');
  if (dependencies.existsSync()) dependencies.deleteSync();

  for (final asset in _assets) {
    File('$_pageDirectory/$asset').copySync('$_outputDirectory/$asset');
  }

  final missing = [
    for (final asset in [..._assets, 'converter.js'])
      if (!File('$_outputDirectory/$asset').existsSync()) asset,
  ];
  if (missing.isNotEmpty) {
    stderr.writeln('converter build: missing ${missing.join(', ')}');
    exitCode = 1;
    return;
  }
  stdout.writeln(
    'converter build: $_outputDirectory '
    '(${_assets.join(', ')}, converter.js)',
  );
}
