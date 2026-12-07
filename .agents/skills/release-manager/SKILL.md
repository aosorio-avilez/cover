---
name: release-manager
description: >-
  Use this skill when preparing a new release of cover, determining the SemVer
  bump, synchronizing version files and docs, or running publication dry-runs.
---

# Automated Release Manager (`cover`)

Prepare a production-safe release following `.agents/rules/guidelines.md` and `.github/workflows/release.yml` / `publish.yml`.

## Steps

1. **Inspect Commit History:**
   - Find the latest tag: `git describe --tags --abbrev=0`.
   - List commits since that tag: `git log <last_tag>..HEAD --pretty=format:"%s"`.
2. **Determine SemVer Bump:**
   - **Major (`X.0.0`)**: Any `BREAKING CHANGE` to CLI flags, JSON schema, exit codes, or `lib/cover.dart` public signatures.
   - **Minor (`0.Y.0`)**: Any new `feat` or `environment.sdk` constraint increase.
   - **Patch (`0.x.y`)**: Strictly backward-compatible `fix`, `perf`, `docs`, or `chore` changes with no SDK floor increase.
3. **Synchronize Version & Documentation (4-Way Sync):**
   - Update `version:` in `pubspec.yaml`.
   - Update `packageVersion` in `lib/src/version.dart`.
   - Add a chronological descending entry in `CHANGELOG.md` (`- **Feat**: ...`, `- **Fix**: ...`).
   - Update `README.md` (installation snippet, flags table, and examples).
4. **Run Full Quality Gate:**
   - `fvm dart format --output=none --set-exit-if-changed .`
   - `fvm dart analyze .`
   - `fvm dart test -j 8 --test-randomize-ordering-seed random --coverage=coverage`
   - `fvm dart bin/cover.dart check --path coverage -u --min-coverage 100`
5. **Verify AOT & Dry-Run Publication:**
   - Compile AOT binary and test `--version` and `check --help`:
     `fvm dart compile exe bin/cover.dart -o /tmp/cover_release && /tmp/cover_release --version && /tmp/cover_release check --help && rm /tmp/cover_release`
   - Run `fvm dart pub publish --dry-run`.
6. **Generate Release Readiness Report:** Save `release_preparation_report.md` as a user-facing artifact summarizing status (`READY` / `BLOCKED`), proposed version, modified files, changelog entry, and dry-run output.
