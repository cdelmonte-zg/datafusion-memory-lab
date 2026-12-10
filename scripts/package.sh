#!/usr/bin/env bash
# Builds the release assets into dist/ and verifies them.
#   scripts/package.sh <tag>              final assets, e.g.  scripts/package.sh v1.0.0
#   scripts/package.sh --draft <label>    the same from an uncommitted tree, marked "draft"
#
# Final mode refuses to run unless the working tree is clean (nothing modified, nothing
# untracked that is not ignored) and HEAD is the commit of <tag>. The files packaged are
# exactly those Git tracks at that commit.
#
# source archive:  the tracked files
# full archive:    the tracked files plus diagnostic/raw/, the complete anonymised outputs of
#                  the diagnostic runs. diagnostic/raw/ is not in Git: it must be present in
#                  the checkout, and is verified against diagnostic/checksums-public.sha256.
# SHA256SUMS:      the two archives and the diagnostic patch
set -eu
root=$(cd "$(dirname "$0")/.." && pwd); cd "$root"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if [ "${1:-}" = "--draft" ]; then
  label=${2:?usage: package.sh --draft <label>}; name=datafusion-memory-lab-$label-draft
  find . -type f ! -path './diagnostic/raw/*' ! -path './dist/*' ! -path '*/target/*' ! -path '*/__pycache__/*' ! -path './.git/*' | sed 's|^\./||' > "$tmp/files"
  echo "DRAFT from the working tree: not a release asset" >&2
else
  tag=${1:?usage: package.sh <tag> | package.sh --draft <label>}; name=datafusion-memory-lab-$tag
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "not a Git checkout" >&2; exit 1; }
  [ -z "$(git status --porcelain)" ] || { echo "the working tree is not clean; commit or remove:" >&2; git status --short >&2; exit 1; }
  head=$(git rev-parse HEAD); tagged=$(git rev-parse -q --verify "refs/tags/$tag^{commit}") || { echo "no tag $tag" >&2; exit 1; }
  [ "$head" = "$tagged" ] || { echo "HEAD ($head) is not the commit of $tag ($tagged)" >&2; exit 1; }
  git ls-files > "$tmp/files"
fi
[ -d diagnostic/raw ] && [ -n "$(ls diagnostic/raw)" ] || { echo "diagnostic/raw/ is missing: the full archive needs the preserved anonymised diagnostic outputs" >&2; exit 1; }
(cd diagnostic/raw && sha256sum --quiet -c ../checksums-public.sha256) || { echo "diagnostic/raw/ does not match diagnostic/checksums-public.sha256" >&2; exit 1; }
[ "$(ls diagnostic/raw | wc -l)" = "$(wc -l < diagnostic/checksums-public.sha256)" ] || { echo "diagnostic/raw/ holds files that are not in the checksum list" >&2; exit 1; }
LC_ALL=C sort -o "$tmp/files" "$tmp/files"
{ cat "$tmp/files"; find diagnostic/raw -type f; } | LC_ALL=C sort > "$tmp/full"
rm -rf dist; mkdir dist
opts=(--sort=name --owner=0 --group=0 --numeric-owner --mtime='2026-12-03 00:00:00Z' --transform "s|^|$name/|")
tar "${opts[@]}" -czf "dist/$name-source.tar.gz" -T "$tmp/files"
tar "${opts[@]}" -I 'zstd -19 -T0' -cf "dist/$name-full.tar.zst" -T "$tmp/full"
cp diagnostic/instrumentation.patch dist/
(cd dist && sha256sum "$name-source.tar.gz" "$name-full.tar.zst" instrumentation.patch > SHA256SUMS && sha256sum -c SHA256SUMS)
[ "$(tar -tzf "dist/$name-source.tar.gz" | grep -vc '/$')" = "$(wc -l < "$tmp/files")" ] || { echo "source archive: file count differs" >&2; exit 1; }
[ "$(tar -I zstd -tf "dist/$name-full.tar.zst" | grep -vc '/$')" = "$(wc -l < "$tmp/full")" ] || { echo "full archive: file count differs" >&2; exit 1; }
echo "source: $(wc -l < "$tmp/files") files, $(du -h "dist/$name-source.tar.gz" | cut -f1)"
echo "full:   $(wc -l < "$tmp/full") files, $(du -h "dist/$name-full.tar.zst" | cut -f1)"
