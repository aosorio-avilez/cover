import 'package:cover/src/extensions/double_extension.dart';
import 'package:cover/src/extensions/record_extension.dart';
import 'package:lcov_parser/lcov_parser.dart';

class CoverageResult {
  const CoverageResult({
    required this.coverage,
    required this.files,
    this.baselineCoverage,
  });

  final double coverage;
  final List<Record> files;
  final double? baselineCoverage;

  bool passesThresholds({
    required double minCoverage,
    double? fileMinCoverage,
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
    return true;
  }

  Map<String, dynamic> toJson({
    required double minCoverage,
    double? fileMinCoverage,
    List<String> excludePaths = const [],
    bool excludeGenerated = false,
    bool failuresOnly = false,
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
      if (fileMinCoverage != null) 'file_min_coverage': fileMinCoverage,
      'baseline_coverage': baselineCoverage,
      'delta': delta,
      'passed': passesThresholds(
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
      ),
      'timestamp': DateTime.now().toIso8601String(),
      'files_count': files.length,
      'exclude_generated': excludeGenerated,
      'excluded_paths': excludePaths,
      'failures_only': failuresOnly,
      'files': filesToSerialize.map((file) => file.toJson()).toList(),
    };
  }
}
