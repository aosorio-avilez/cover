class const CoverConfig({
  final String? path,
  final double? minCoverage,
  final double? fileMinCoverage,
  final String? baseline,
  final bool? excludeGenerated,
  final List<String>? excludedPaths,
  final bool? showUncovered,
  final bool? failuresOnly,
  final bool? displayFiles,
  final String? diff,
  final double? diffMinCoverage,
  final bool? changedOnly,
  final String? outputLcov,
  final String? reportFile,
  final String? badge,
  final bool? color,
  final bool? verbose,
  final bool? allowExternalPaths,
}) {
  static const empty = CoverConfig();
}
