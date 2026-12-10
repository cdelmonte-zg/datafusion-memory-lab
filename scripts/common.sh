# Sourced by the runners. CLI must name the datafusion-cli binary; there is no default.
: "${CLI:?set CLI to the datafusion-cli binary (see scripts/get-datafusion.sh)}"
: "${OUT:?set OUT to a new output directory}"
[ -x "$CLI" ] || { echo "CLI is not executable: $CLI" >&2; exit 1; }
[ ! -e "$OUT" ] || { echo "output directory exists: $OUT" >&2; exit 1; }
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SQL=$ROOT/sql
mkdir -p "$OUT"
{ "$CLI" --version; echo "binary: $CLI"; echo "date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"; echo "host toolchain outside the tree: $(rustc --version 2>/dev/null || echo unknown)"; uname -srm; } > "$OUT/version.txt"
cp "$SQL/make_data.sql" "$OUT/"
# run <name> <sql file> <pool> <policy> <first> <last>
# The CLI exits with status 0 when a query fails: outcomes are read from the outputs by
# scripts/tally.py, never from the exit status, so no status is saved.
run() {
  local name=$1 sql=$2 pool=$3 policy=$4 i
  cp -n "$sql" "$OUT/" 2>/dev/null || true
  for i in $(seq "$5" "$6"); do
    "$CLI" -q -m "$pool" --mem-pool-type "$policy" --top-memory-consumers 60 \
      -f "$OUT/make_data.sql" -f "$sql" > "$OUT/$name-$policy-$pool-$i.out" 2> "$OUT/$name-$policy-$pool-$i.err" || true
  done
}
