import 'package:cover/src/extensions/double_extension.dart';
import 'package:cover/src/extensions/string_extension.dart';
import 'package:lcov_parser/lcov_parser.dart';

extension RecordExtension on Record {
  List<int> get uncoveredLines {
    final details = lines?.details;
    if (details == null) return [];

    final uncovered = <int>[];
    final len = details.length;
    for (var i = 0; i < len; i++) {
      final detail = details[i];
      if ((detail.hit ?? 0) == 0) {
        final line = detail.line ?? 0;
        if (line != 0) {
          uncovered.add(line);
        }
      }
    }
    return uncovered;
  }

  String _formatUncoveredLines(List<int> lines) {
    if (lines.isEmpty) return '';
    lines.sort();
    final buffer = StringBuffer();
    var start = lines[0];
    var end = lines[0];

    final len = lines.length;
    for (var i = 1; i < len; i++) {
      final current = lines[i];
      if (current == end + 1) {
        end = current;
      } else {
        if (buffer.isNotEmpty) buffer.write(', ');
        buffer.write(start == end ? '$start' : '$start-$end');
        start = current;
        end = current;
      }
    }
    if (buffer.isNotEmpty) buffer.write(', ');
    buffer.write(start == end ? '$start' : '$start-$end');
    return buffer.toString();
  }

  double get coveragePercentage {
    final lines = this.lines;
    final linesHit = lines?.hit ?? 0;
    final linesFound = lines?.found ?? 0;
    if (linesFound == 0) return 0;
    final coveragePercentage = linesHit * 100 / linesFound;
    // Optimization: avoid string allocation and parsing for rounding.
    return (coveragePercentage * 100).roundToDouble() / 100;
  }

  Map<String, dynamic> toJson() {
    return {
      'file': file,
      'coverage': coveragePercentage,
      'lines_found': lines?.found ?? 0,
      'lines_hit': lines?.hit ?? 0,
      'uncovered_lines': uncoveredLines,
    };
  }

  List<Object> toRow({
    bool showUncovered = false,
    double minCoverage = 100.0,
    double? percentage,
    bool useColor = true,
  }) {
    final currentPercentage = percentage ?? coveragePercentage;
    final color = currentPercentage.getCoverageColorAnsi(
      minCoverage: minCoverage,
      useColor: useColor,
    );
    final lines = this.lines;

    // Optimization: Use a fast-path for 100% coverage by using the `green100`
    // constant (a pre-interpolated string from `DoubleExtension`), which
    // eliminates redundant string allocations and interpolations.
    final formattedPercentage = !useColor
        ? '$currentPercentage%'
        : (currentPercentage == 100 ? green100 : '$color$currentPercentage%');

    final fileName = file ?? 'null';
    final sanitizedFile = fileName.sanitize();

    final row = <Object>[
      '$color$sanitizedFile',
      '$color${lines != null ? lines.found : 0}',
      '$color${lines != null ? lines.hit : 0}',
      formattedPercentage,
    ];

    if (showUncovered) {
      row.add('$color${_formatUncoveredLines(uncoveredLines)}');
    }

    return row;
  }

  String toMarkdownRow({
    bool showUncovered = false,
    double minCoverage = 100.0,
    double? percentage,
  }) {
    final currentPercentage = percentage ?? coveragePercentage;
    final emoji = currentPercentage.getCoverageEmoji(minCoverage: minCoverage);
    final lines = this.lines;
    final fileName = file ?? 'null';
    final sanitizedFile = fileName.sanitize();

    final buffer = StringBuffer()
      ..write('| ')
      ..write(emoji)
      ..write(' | ')
      ..write(sanitizedFile)
      ..write(' | ')
      ..write(lines != null ? lines.found : 0)
      ..write(' | ')
      ..write(lines != null ? lines.hit : 0)
      ..write(' | ')
      ..write(currentPercentage)
      ..write('% |');

    if (showUncovered) {
      buffer
        ..write(' ')
        ..write(_formatUncoveredLines(uncoveredLines))
        ..write(' |');
    }

    return buffer.toString();
  }

  List<String> toGitHubAnnotations({double minCoverage = 100.0}) {
    if (coveragePercentage >= minCoverage) return [];

    final uncovered = List<int>.of(uncoveredLines)..sort();
    if (uncovered.isEmpty) return [];

    final fileName = file ?? 'unknown';
    final sanitizedFile = fileName.sanitize();
    final annotations = <String>[];

    var start = uncovered[0];
    var end = uncovered[0];

    final len = uncovered.length;
    for (var i = 1; i < len; i++) {
      final current = uncovered[i];
      if (current == end + 1) {
        end = current;
      } else {
        annotations.add(
          '::warning file=$sanitizedFile,line=$start,endLine=$end:: '
          'Coverage is below threshold ($minCoverage%). '
          'Lines $start-$end are not covered.',
        );
        start = current;
        end = current;
      }
    }

    annotations.add(
      '::warning file=$sanitizedFile,line=$start,endLine=$end:: '
      'Coverage is below threshold ($minCoverage%). '
      'Lines $start-$end are not covered.',
    );

    return annotations;
  }
}

extension RecordListExtension on List<Record> {
  double getCodeCoverageResult() {
    var linesFoundSum = 0;
    var linesHitSum = 0;
    final len = length;
    for (var i = 0; i < len; i++) {
      final lines = this[i].lines;
      if (lines != null) {
        linesFoundSum += lines.found ?? 0;
        linesHitSum += lines.hit ?? 0;
      }
    }
    if (linesFoundSum == 0) return 0;
    final coveragePercentage = linesHitSum * 100 / linesFoundSum;
    // Optimization: avoid string allocation and parsing for rounding.
    return (coveragePercentage * 100).roundToDouble() / 100;
  }
}
