#!/usr/bin/env bash
# Obtains Apache DataFusion at the reviewed revision and builds the stock datafusion-cli.
#   scripts/get-datafusion.sh <directory> [--no-build]
# If <directory> does not exist, the release tag is cloned into it. In both cases the commit
# is checked against the reviewed one before anything is built. The build uses the release
# profile of the tree, its Cargo.lock (--locked) and the toolchain pinned by its
# rust-toolchain.toml (rustup selects it; 1.99.1 for 56.0.0).
# Prints the path of the binary: pass it to the other scripts as CLI=<path>.
set -eu
TAG=${DATAFUSION_TAG:-56.0.0}
COMMIT=${DATAFUSION_COMMIT:-7e7ae72a820e2bf87da1205b96639fba334ed2f7}
dir=${1:?usage: get-datafusion.sh <directory> [--no-build]}; nobuild=${2:-}
if [ ! -e "$dir" ]; then
  for attempt in 1 2 3; do   # the clone can fail on a transient network error
    git clone --depth 1 --branch "$TAG" https://github.com/apache/datafusion.git "$dir" && break
    rm -rf "$dir"; [ "$attempt" = 3 ] && { echo "clone failed three times" >&2; exit 1; }; sleep 5
  done
fi
head=$(git -C "$dir" rev-parse HEAD)
[ "$head" = "$COMMIT" ] || { echo "commit mismatch in $dir: $head, expected $COMMIT" >&2; exit 1; }
echo "DataFusion $TAG at $head" >&2
(cd "$dir" && echo "toolchain in tree: $(rustc --version)" >&2)
if [ "$nobuild" != "--no-build" ]; then
  (cd "$dir" && cargo build --release --locked -p datafusion-cli >&2)
fi
echo "$(cd "$dir" && pwd)/target/release/datafusion-cli"
