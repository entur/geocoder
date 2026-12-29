#!/usr/bin/env sh

set -eu

NOMINATIM_FILE="${1:-nominatim.ndjson}"
PHOTON_JAR=photon.jar
ANALYZER="$(dirname "$0")/analyzer.yaml"

fail() {
    echo "Error: $*"
    exit 1
}

command -v gzip >/dev/null || fail "gzip not found. Please install it to proceed."
command -v java >/dev/null || fail "java not found. Please install it to proceed."

if [ ! -f "$PHOTON_JAR" ]; then
  fail "PHOTON_JAR must be a valid file path"
fi

[ -f "$NOMINATIM_FILE" ] || fail "Nominatim file '$NOMINATIM_FILE' not found. Please run import/create-nominatim-data.sh first."

IMPORT_FILE="$NOMINATIM_FILE"
if echo "$NOMINATIM_FILE" | grep -q '\.gz$'; then
  echo "Decompressing $NOMINATIM_FILE..."
  gzip -d -f -k "$NOMINATIM_FILE"
  IMPORT_FILE="${NOMINATIM_FILE%.gz}"
fi

# Photon importer is memory-hungry per worker (~1-2GB each). 5 is tuned for the
# CI/build runners (8 vCPU / 16GB+); reduce to 3 on smaller hosts or laptops.
IMPORT_THREADS="${PHOTON_IMPORT_THREADS:-5}"

START_TIME=$(date +%s)
# scandinavian_folding replaces german_normalization, which applies German aa/ae/oe rules to
# Norwegian names; it folds aa like å, so "aal" finds Ål. asciifolding still has to run after it
# to strip Sámi and allé accents. Baked into the index settings, so changing it needs a reimport.
# -extra-tags ALL is load-bearing: the v3 proxy reads extra.* fields (source, stop_place_role,
# fare_zones, ...). Narrowing it to an allowlist would drop those from every response.
# analyzer.yaml: lowercase-only input normalization (the default turns punctuation into spaces),
# reranking rules, and a few Norwegian abbreviation variants. Import-only: serve reads the rules
# from the index.
java -jar "$PHOTON_JAR" \
        import \
        -j "$IMPORT_THREADS" \
        -import-file "$IMPORT_FILE" \
        -languages no,en \
        -normalization-filters lowercase,scandinavian_folding,asciifolding \
        -extra-tags ALL \
        -analyzer "$ANALYZER"
"$(dirname "$0")/shrink-photon-index.sh"
END_TIME=$(date +%s)
echo "Created photon_data in $((END_TIME - START_TIME)) seconds."
