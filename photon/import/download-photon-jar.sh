#!/usr/bin/env bash

set -euo pipefail

PHOTON_JAR=https://github.com/entur/photon/releases/download/1.3.0-aa0312e/photon-1.3.0-aa0312e.jar
PHOTON_JAR_SHA256=235a28d1e495fdfd862200cc6cc6dd94df86fd69a43387766392193b2beefce5

curl -sfL --retry 2 -A "entur-geocoder" -o photon.jar "$PHOTON_JAR" || { echo "ERROR: failed downloading photon.jar from $PHOTON_JAR"; exit 1; }

# Release assets are mutable; the pin makes a replaced or corrupt jar fail here
# rather than produce an index nothing can open.
ACTUAL=$(sha256sum photon.jar | awk '{print $1}')
[ "$ACTUAL" = "$PHOTON_JAR_SHA256" ] || { echo "ERROR: photon.jar sha256 $ACTUAL, expected $PHOTON_JAR_SHA256"; exit 1; }

echo "photon.jar downloaded successfully from $PHOTON_JAR"
