#!/usr/bin/env bash
set -uo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/sources-boss-girlfriend"; mkdir -p "$ROOT/dist" "$ROOT/sources-boss-girlfriend"
base64 -D -i "$ROOT/sources/boss-girlfriend.zip.b64" -o /tmp/gf.zip || base64 -d "$ROOT/sources/boss-girlfriend.zip.b64" > /tmp/gf.zip
unzip -q /tmp/gf.zip -d "$ROOT/sources-boss-girlfriend"
bash "$ROOT/sources-boss-girlfriend/build-gf.sh"
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*
# race avatar
# fix
# race2

# 1.0.2 model fix

# race 102
