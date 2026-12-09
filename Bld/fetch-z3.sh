#!/usr/bin/env bash
# Downloads the official Z3 NuGet package from the Z3 GitHub release into the
# local NuGet feed Ext/Z3/nuget (see nuget.config). Z3 releases after 4.12.2
# are not published on nuget.org, and the GitHub package is the only one that
# ships native libraries for every platform (win/linux/osx, x64 and arm64).
#
# Run once before `dotnet restore` / `dotnet build`. Safe to run repeatedly.
set -euo pipefail

Z3_VERSION="5.5.0"
Z3_SHA256="363adc26030acc8e7d7ea50beff529aa31610dd19eb4116646dde395e1255619"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FEED="$ROOT/Ext/Z3/nuget"
PKG="Microsoft.Z3.$Z3_VERSION.nupkg"
URL="https://github.com/Z3Prover/z3/releases/download/z3-$Z3_VERSION/$PKG"

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

mkdir -p "$FEED"

if [ -f "$FEED/$PKG" ] && [ "$(sha256 "$FEED/$PKG")" = "$Z3_SHA256" ]; then
  echo "Z3 $Z3_VERSION already present in $FEED"
  exit 0
fi

echo "Downloading $URL"
curl -sSfL -o "$FEED/$PKG.part" "$URL"

ACTUAL="$(sha256 "$FEED/$PKG.part")"
if [ "$ACTUAL" != "$Z3_SHA256" ]; then
  rm -f "$FEED/$PKG.part"
  echo "Checksum mismatch for $PKG: expected $Z3_SHA256, got $ACTUAL" >&2
  exit 1
fi

mv "$FEED/$PKG.part" "$FEED/$PKG"
echo "Z3 $Z3_VERSION saved to $FEED"
