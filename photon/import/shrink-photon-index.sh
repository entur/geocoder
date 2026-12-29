#!/usr/bin/env bash
# Rebuilds the imported index with one shard. Photon creates five, and each shard scores terms
# with its own document frequencies, so a rare name ranks by the shard it lands in.
# Run from the directory that holds photon.jar and photon_data.

set -euo pipefail

PHOTON_JAR=photon.jar
DATA_DIR=photon_data
PORT="${SHRINK_PHOTON_PORT:-2399}"
OS=http://127.0.0.1:9201
LOG=$(mktemp)

fail() {
    echo "Error: $*" >&2
    exit 1
}

req() {
    curl -sf -X "$1" -H 'Content-Type: application/json' "$OS/$2" -d "${3:-}" > /dev/null || fail "$1 $2"
}

count() {
    curl -sf "$OS/$1/_count" | jq -r .count
}

[ -d "$DATA_DIR" ] || fail "$DATA_DIR not found"

# Without synonyms, serve leaves the index settings alone.
java -jar "$PHOTON_JAR" serve -listen-ip 127.0.0.1 -listen-port "$PORT" > "$LOG" 2>&1 &
PID=$!
trap 'kill "$PID" 2> /dev/null; wait "$PID" 2> /dev/null || true; rm -f "$LOG"' EXIT

for _ in $(seq 1 150); do
    curl -sf "http://127.0.0.1:$PORT/status" > /dev/null && break
    kill -0 "$PID" 2> /dev/null || { tail -20 "$LOG"; fail "photon serve exited"; }
    sleep 2
done
curl -sf "http://127.0.0.1:$PORT/status" > /dev/null || fail "photon serve did not start"

# The steps below delete indices, so make sure this is our node and not another local Photon.
NODE_DATA=$(curl -sf "$OS/_nodes/_local/settings" | jq -r '.nodes[].settings.path.data | if type == "array" then .[0] else . end')
case "$NODE_DATA" in
    "$(pwd -P)/$DATA_DIR/"* | "$(pwd)/$DATA_DIR/"*) ;;
    *) fail "OpenSearch at $OS serves $NODE_DATA" ;;
esac

DOCS=$(count photon)

# Shrink places the new shard like an existing one, so the low disk watermark applies.
# Transient: not saved in photon_data.
req PUT _cluster/settings '{"transient":{"cluster.routing.allocation.disk.threshold_enabled":false}}'

req PUT photon/_settings '{"index.blocks.write":true}'
req POST 'photon/_shrink/photon_1?wait_for_active_shards=1' \
    '{"settings":{"index.number_of_shards":1,"index.number_of_replicas":0,"index.blocks.write":null}}'
req GET '_cluster/health/photon_1?wait_for_status=green&timeout=300s'
req DELETE photon
req PUT photon_1/_settings '{"index.blocks.write":true}'
req POST 'photon_1/_clone/photon?wait_for_active_shards=1' '{"settings":{"index.number_of_replicas":0,"index.blocks.write":null}}'
req GET '_cluster/health/photon?wait_for_status=green&timeout=300s'
req DELETE photon_1

SHARDS=$(curl -sf "$OS/photon/_settings" | jq -r '.photon.settings.index.number_of_shards')
[ "$SHARDS" = 1 ] || fail "photon has $SHARDS shards"
[ "$(count photon)" = "$DOCS" ] || fail "document count changed from $DOCS"

echo "Shrunk photon index to 1 shard ($DOCS documents)."
