---
name: pr-reviewer
description: >-
  Use this skill when reviewing code changes, diffs, or Pull Requests in the
  cover repository to enforce architecture, security, backward compatibility,
  and testing standards.
---

# Automated Pull Request Reviewer (`cover`)

Act as a Staff Software Engineer and Dart CLI specialist reviewing changes against `.agents/rules/guidelines.md`.

## Steps

1. **Load Project Rules:** Read `.agents/rules/guidelines.md` to confirm current architecture, SemVer, and security invariants.
2. **Inspect Diff:** Run `git status` and `git diff` (or `git diff main...HEAD`) to inspect all modified files.
3. **Audit Architecture (Thin Command / Fat Service):**
   - Confirm `Command.run()` methods stay concise (~50 lines or less) and delegate I/O, parsing, and math to `lib/src/services/`.
   - Confirm options work both before and after subcommands (`cover -m 80 check` and `cover check -m 80`) and appear in `cover check --help`.
4. **Audit Production Backward Compatibility:**
   - Verify no existing CLI flags, short abbreviations, default values, JSON keys, or `ExitCode` mappings were broken.
   - Verify `environment.sdk` was not raised in a patch release (`0.x.y`).
5. **Audit Security & Stream Hygiene:**
   - Verify `.sanitize()` is applied to filenames, error messages, and external outputs.
   - Verify path confinement / ancestor symlink resolution and `RegExp.escape()` for user patterns.
   - Verify `Process.run` uses argument lists (no shell strings) and guards against `-` flag injection.
   - Verify no raw stack traces leak without `--verbose` and no raw `exit()` calls exist in `bin/`.
6. **Audit Testing & Quality Gate:**
   - Run `fvm dart format --output=none --set-exit-if-changed .`, `fvm dart analyze .`, and `fvm dart test -j 8 --coverage=coverage`.
   - Confirm new code maintains 100% coverage (`fvm dart bin/cover.dart check --path coverage -u --min-coverage 100`).
7. **Publish Review Artifact:** Write `pr_review_report.md` in the artifact directory (`write_file` with `ArtifactMetadata`) containing:
   - **Final Verdict** (`APPROVED` or `CHANGES REQUESTED`)
   - **Architectural & Compatibility Analysis**
   - **Security & Error Handling**
   - **Testing & Coverage Results**
   - **Specific File Feedback**
