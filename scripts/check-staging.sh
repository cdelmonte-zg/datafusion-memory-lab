#!/usr/bin/env bash
# Safety check of the staging area, to run before a commit. Exits with a non-zero status,
# and says why, if anything is staged that must not enter the repository:
#   - the complete diagnostic outputs (diagnostic/raw/), release assets (dist/), build
#     directories, caches, archives;
#   - a personal filesystem path, or something that looks like a credential;
#   - a manifest that does not match the files.
#   git add -A && scripts/check-staging.sh && git commit ...
set -u
cd "$(dirname "$0")/.."
fail=0
staged=$(git diff --cached --name-only --diff-filter=ACMR)
[ -n "$staged" ] || { echo "check-staging: nothing is staged" >&2; exit 1; }
bad=$(printf '%s\n' "$staged" | grep -E '^diagnostic/raw/|^dist/|(^|/)target/|__pycache__|\.tar\.(gz|zst)$|\.zip$|diagnostic-original|explainers-folder' || true)
[ -z "$bad" ] || { echo "check-staging: must not be committed:" >&2; printf '  %s\n' $bad >&2; fail=1; }
paths=$(printf '%s\n' "$staged" | xargs -d '\n' grep -IlE '/home/[A-Za-z0-9_.-]+|/Users/[A-Za-z0-9_.-]+' 2>/dev/null | xargs -r -d '\n' grep -IhoE '/(home|Users)/[A-Za-z0-9_.-]+' | sort -u | grep -vx '/home/user' || true)
[ -z "$paths" ] || { echo "check-staging: personal filesystem paths in staged files: $paths" >&2; fail=1; }
secrets=$(printf '%s\n' "$staged" | grep -v '^scripts/check-staging.sh$' | xargs -d '\n' grep -IlE 'gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY|xox[baprs]-[A-Za-z0-9-]{10,}' 2>/dev/null || true)
[ -z "$secrets" ] || { echo "check-staging: possible credentials in: $secrets" >&2; fail=1; }
PYTHONDONTWRITEBYTECODE=1 python3 scripts/make-manifest.py --check >/dev/null || { echo "check-staging: the saved outputs do not give the figures stated" >&2; fail=1; }
git diff --quiet -- manifest.json evidence/SHA256SUMS || { echo "check-staging: manifest.json or evidence/SHA256SUMS changed when regenerated; stage them again" >&2; fail=1; }
[ "$fail" = 0 ] || exit 1
echo "check-staging: $(printf '%s\n' "$staged" | wc -l) staged files, nothing forbidden, manifest consistent"
