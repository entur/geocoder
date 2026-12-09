#!/usr/bin/env bash

set -euo pipefail

PHOTON_JAR=https://github.com/entur/photon/releases/download/1.3.0-bca194d/photon-1.3.0-bca194d.jar
PHOTON_JAR_SHA256=18882d1f2ff4b712f738cee5ca15ed5766b8b6d54a80bfb0767d91614ad031ce

curl -sfL --retry 2 -A "entur-geocoder" -o photon.jar "$PHOTON_JAR" || { echo "ERROR: failed downloading photon.jar from $PHOTON_JAR"; exit 1; }

# Release assets are mutable; the pin makes a replaced or corrupt jar fail here
# rather than produce an index nothing can open.
ACTUAL=$(sha256sum photon.jar | awk '{print $1}')
[ "$ACTUAL" = "$PHOTON_JAR_SHA256" ] || { echo "ERROR: photon.jar sha256 $ACTUAL, expected $PHOTON_JAR_SHA256"; exit 1; }

echo "photon.jar downloaded successfully from $PHOTON_JAR"
