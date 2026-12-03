// Fails (exit 1) when line coverage in coverage/lcov.info is below the
// threshold. Usage: dart run ci/check_coverage.dart [minPercent]
import 'dart:io';

/// Raise this when coverage grows; never lower it to get a PR through.
const defaultMin = 50.0;

/// Native-only code that unit tests cannot reach.
const excluded = [
  'lib/features/scanner/scanner_screen.dart',
  'lib/main.dart',
];

void main(List<String> args) {
  final min = args.isEmpty ? defaultMin : double.parse(args.first);
  final file = File('coverage/lcov.info');
  if (!file.existsSync()) {
    stderr.writeln('coverage/lcov.info not found: run `flutter test --coverage` first.');
    exit(1);
  }

  var found = 0, hit = 0;
  var skip = false;
  for (final line in file.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      final path = line.substring(3).replaceAll(r'\', '/');
      skip = excluded.any(path.endsWith);
    } else if (!skip && line.startsWith('LF:')) {
      found += int.parse(line.substring(3));
    } else if (!skip && line.startsWith('LH:')) {
      hit += int.parse(line.substring(3));
    }
  }

  final pct = found == 0 ? 0.0 : hit * 100 / found;
  stdout.writeln('Line coverage: ${pct.toStringAsFixed(1)}% ($hit/$found lines), '
      'minimum ${min.toStringAsFixed(1)}%');
  if (pct < min) {
    stderr.writeln('Coverage is below the minimum.');
    exit(1);
  }
}
