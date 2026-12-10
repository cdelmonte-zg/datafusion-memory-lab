#!/usr/bin/env bash
# Builds the diagnostic datafusion-cli in its own directory, apart from any stock build.
#   diagnostic/build-diagnostic.sh <new directory> [--check]
# Clones DataFusion at the reviewed tag, checks the commit, applies instrumentation.patch and
# builds with the tree's release profile plus line tables and no stripping, so that a refused
# request can print its call stack. With --check and an existing checkout of the commit, it
# only verifies that the patch applies. Prints the path of the binary.
set -eu
TAG=56.0.0; COMMIT=7e7ae72a820e2bf87da1205b96639fba334ed2f7
here=$(cd "$(dirname "$0")" && pwd)
dir=${1:?usage: build-diagnostic.sh <directory> [--check]}; mode=${2:-}
if [ "$mode" = "--check" ]; then
  [ "$(git -C "$dir" rev-parse HEAD)" = "$COMMIT" ] || { echo "not at $COMMIT: $dir" >&2; exit 1; }
  git -C "$dir" apply --check "$here/instrumentation.patch" && echo "patch applies cleanly to $COMMIT"
  exit 0
fi
[ ! -e "$dir" ] || { echo "exists: $dir (the diagnostic build needs its own directory)" >&2; exit 1; }
for attempt in 1 2 3; do   # the clone can fail on a transient network error
  git clone --depth 1 --branch "$TAG" https://github.com/apache/datafusion.git "$dir" && break
  rm -rf "$dir"; [ "$attempt" = 3 ] && { echo "clone failed three times" >&2; exit 1; }; sleep 5
done
[ "$(git -C "$dir" rev-parse HEAD)" = "$COMMIT" ] || { echo "commit mismatch" >&2; exit 1; }
git -C "$dir" apply "$here/instrumentation.patch"
(cd "$dir" && echo "toolchain in tree: $(rustc --version)" >&2 && \
  CARGO_PROFILE_RELEASE_STRIP=false CARGO_PROFILE_RELEASE_DEBUG=line-tables-only cargo build --release --locked -p datafusion-cli >&2)
echo "$(cd "$dir" && pwd)/target/release/datafusion-cli"
