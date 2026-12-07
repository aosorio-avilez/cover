# cover 🎯

[![Cover pub.dev badge](https://img.shields.io/pub/v/cover.svg)](https://pub.dev/packages/cover)
[![cover](https://github.com/aosorio-avilez/cover/actions/workflows/cover.yaml/badge.svg?branch=main)](https://github.com/aosorio-avilez/cover/actions/workflows/cover.yaml)
[![codecov](https://codecov.io/gh/aosorio-avilez/cover/branch/main/graph/badge.svg?token=ZWOS98VTND)](https://codecov.io/gh/aosorio-avilez/cover)

`cover` is the simplest and most robust way to check your Dart/Flutter code coverage directly from the terminal or your scripts.

## ✨ Features

- 📊 **Clear Reports**: Generates an elegant table with coverage summaries per file.
- 🚀 **CI/CD Ready**: Returns explicit exit codes to fail pipelines if coverage is insufficient.
- 🔍 **Missing Lines**: Shows exactly which line numbers are missing coverage with `--show-uncovered`.
- 🧹 **Smart Filters**: Ignore generated files (`.g.dart`, `.freezed.dart`, etc.) with `--exclude-generated` or filter failing files with `--failures-only`.
- 🤖 **Multiple Formats**: Output in Terminal Table, `--json`, `--markdown` (PR comments), or `--github-annotations`.
- 📁 **Flexible Inputs**: Supports LCOV (`.info`), Dart VM coverage (`.json`), or entire directories with automatic multi-file merging.
- 📉 **Regression Detection**: Compare current coverage against a baseline file using `--baseline`.
- 🛡️ **Secure**: Protected against ANSI/Bidi injection attacks, path traversal, and features robust error handling.

## 📦 Installation

### Global Usage (Recommended)
```sh
dart install cover
# or
dart pub global activate cover
```

### As a Dev Dependency
Add it to your `pubspec.yaml`:
```yaml
dev_dependencies:
  cover: ^0.10.0
```

## 🚀 CLI Usage

```sh
# Basic check (looks for coverage/lcov.info by default)
$ cover check

# Enforce minimum coverage and show missing lines
$ cover check --min-coverage 90 --show-uncovered

# Enforce minimum individual file coverage
$ cover check --file-min-coverage 80

# Ignore generated files and exclude specific paths
$ cover check --exclude-generated --excluded-paths "lib/generated, lib/src/legacy"

# Get output in JSON format
$ cover check --json

# Generate GitHub Actions annotations
$ cover check --github-annotations

# Compare against a baseline (e.g. from main branch)
$ cover check --baseline coverage/lcov.base.info
# Generate a cover.yaml configuration file
$ cover init

# Check differential coverage for a Pull Request against origin/main
$ cover check --diff origin/main --diff-min-coverage 90 --changed-only

# Export merged Dart VM JSON coverage into a single LCOV file and SVG badge
$ cover check --path coverage --output-lcov coverage/lcov.info --badge coverage/badge.svg
```

### Available Commands & Flags

| Flag | Abbr | Description | Default |
| :--- | :--- | :--- | :--- |
| `--path` | `-p` | Path to `.info`, `.json`, or coverage directory | `coverage/lcov.info` |
| `--min-coverage` | `-m` | Minimum required coverage percentage | `100.0` |
| `--file-min-coverage` | `-c` | Enforce minimum coverage on individual files | `null` |
| `--show-uncovered`| `-u` | Displays line numbers for missing coverage | `false` |
| `--[no-]display-files`| `-d` | Print coverage files table | `true` |
| `--failures-only`| `-f` | Show only files failing the coverage threshold | `false` |
| `--exclude-generated`| | Ignores `.g.dart`, `.freezed.dart`, etc. | `false` |
| `--excluded-paths`| `-e` | Comma-separated paths to exclude | `""` |
| `--json` | `-j` | Output in JSON format | `false` |
| `--markdown` | `-k` | Output in Markdown format | `false` |
| `--github-annotations`| `-g` | Output GitHub Actions annotations | `false` |
| `--baseline` | `-b` | Baseline LCOV/JSON file to compare with | `null` |
| `--config` | | Path to custom `cover.yaml` config file | Auto-detected |
| `--diff` | | Git ref or `.diff`/`.patch` file for diff coverage | `null` |
| `--diff-min-coverage` | | Minimum coverage required on `--diff` lines | `null` |
| `--changed-only` | | Filter checks/reports to files changed in `--diff` | `false` |
| `--output-lcov` | `-l` | Export merged/filtered coverage to LCOV `.info` | `null` |
| `--report-file` | `-o` | Write Markdown (or JSON) report to a file | `null` |
| `--badge` | | Generate an SVG coverage badge at path | `null` |
| `--[no-]color` | | Enable/disable ANSI colors (respects `NO_COLOR`) | `true` |
| `--verbose` | | Print diagnostic details to `stderr` | `false` |
| `--allow-external-paths` | | Allow paths outside the current working directory | `false` |
| `--version` | `-v` | Print the current package version | `false` |

## 🛠️ Programmatic Usage

You can integrate `cover` directly into your Dart logic:

```dart
import 'package:cover/cover.dart';

void main() async {
  final service = CoverageService();
  
  final result = await service.checkCoverage(
    filePath: 'coverage/lcov.info',
    minCoverage: 80.0,
    excludeGenerated: true,
  );

  print('Total coverage: ${result.coverage}%');
}
```

## 📸 Output Example

<img src="https://raw.githubusercontent.com/aosorio-avilez/cover/main/resources/cover_example.png" width="600" />

## 🤝 Issues and Feedback
If you find a bug or have a feature request, please open an issue in our [issue tracker](https://github.com/aosorio-avilez/cover/issues).
