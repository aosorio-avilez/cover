import 'package:cover/src/extensions/double_extension.dart';
import 'package:cover/src/extensions/record_extension.dart';
import 'package:cover/src/models/diff_coverage_result.dart';
import 'package:lcov_parser/lcov_parser.dart';

class const CoverageResult({
  required final double coverage,
  required final List<Record> files,
  final double? baselineCoverage,
  final DiffCoverageResult? diffResult,
}) {
  bool passesThresholds({
    required double minCoverage,
    double? fileMinCoverage,
    double? diffMinCoverage,
  }) {
    if (coverage < minCoverage) return false;
    if (baselineCoverage != null && coverage < baselineCoverage!) {
      return false;
    }
    if (fileMinCoverage != null) {
      for (final file in files) {
        if (file.coveragePercentage < fileMinCoverage) {
          return false;
        }
      }
    }
    if (diffMinCoverage != null &&
        diffResult != null &&
        diffResult!.coverage < diffMinCoverage) {
      return false;
    }
    return true;
  }

  Map<String, dynamic> toJson({
    required double minCoverage,
    double? fileMinCoverage,
    double? diffMinCoverage,
    List<String> excludePaths = const [],
    bool excludeGenerated = false,
    bool failuresOnly = false,
    bool changedOnly = false,
  }) {
    final delta = baselineCoverage != null
        ? (coverage - baselineCoverage!).roundToDoubleWithPrecision(2)
        : null;

    final threshold = fileMinCoverage ?? minCoverage;
    final filesToSerialize = failuresOnly
        ? files.where((f) => f.coveragePercentage < threshold).toList()
        : files;

    return {
      'coverage': coverage,
      'min_coverage': minCoverage,
      'file_min_coverage': ?fileMinCoverage,
      'baseline_coverage': baselineCoverage,
      'delta': delta,
      'passed': passesThresholds(
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
        diffMinCoverage: diffMinCoverage,
      ),
      'timestamp': DateTime.now().toIso8601String(),
      'files_count': files.length,
      'exclude_generated': excludeGenerated,
      'excluded_paths': excludePaths,
      'failures_only': failuresOnly,
      if (diffResult != null) ...{
        'diff_coverage': diffResult!.coverage,
        'diff_lines_found': diffResult!.linesFound,
        'diff_lines_hit': diffResult!.linesHit,
        'diff_min_coverage': ?diffMinCoverage,
        if (changedOnly) 'changed_only': true,
      },
      'files': filesToSerialize.map((file) => file.toJson()).toList(),
    };
  }
}
