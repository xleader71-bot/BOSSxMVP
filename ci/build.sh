#!/usr/bin/env bash
# BOSS Keys 2.1.0 Liquid Glass + BOSSxMVP 141 Liquid Glass (137 functionality)
set -uo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/build-both"; mkdir -p "$ROOT/dist" "$ROOT/build-both"
FAIL=0
xcodebuild -version || true

echo "=== TRACK1 BOSS Keys 2.1.0 ==="
(
  set -e
  cd "$ROOT/build-both"
  base64 -D -i "$ROOT/sources/BOSSKeys-LiquidGlass-2.1.0.zip.b64" -o keys.zip || base64 -d "$ROOT/sources/BOSSKeys-LiquidGlass-2.1.0.zip.b64" > keys.zip
  unzip -q keys.zip
  # Generate Secrets.swift in CI from existing split token in repo (no new secret committed)
  python3 - <<'PY'
import re, pathlib
old = pathlib.Path("../../../sources/boss-keys-panel/BossKeysApp.swift")
# build-both is $ROOT/build-both, so repo sources is ../sources
old = pathlib.Path("../sources/boss-keys-panel/BossKeysApp.swift").read_text()
parts = re.findall(r'"([^"]+)"', re.search(r'let token: String = \[(.*?)\]\.joined', old, re.S).group(1))
tok = "".join(parts)
assert len(tok) > 20
p = pathlib.Path("keys21/BOSSKeys/Secrets.swift")
p.write_text('import Foundation\n\nenum AppSecrets {\n    static let adminToken = "' + tok + '"\n}\n')
print("Secrets.swift generated in CI (value not printed)")
PY
  cd keys21
  bash scripts/build-ipa.sh
  cp build/BOSSKeys-LiquidGlass-unsigned.ipa "$ROOT/dist/BOSS-Keys-2.1.0-LiquidGlass-unsigned.ipa"
) || FAIL=1

echo "=== TRACK2 BOSSxMVP 141 ==="
(
  set -e
  cd "$ROOT/build-both"
  base64 -D -i "$ROOT/sources/WQFiles-0.9.61-141-liquid.zip.b64" -o b141.zip || base64 -d "$ROOT/sources/WQFiles-0.9.61-141-liquid.zip.b64" > b141.zip
  unzip -q b141.zip
  cd WQFiles-0.9.61
  WQ_SKIP_PREFLIGHT=1 WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-141-LiquidGlass-unsigned.ipa" bash build.sh
  WQ_SKIP_PREFLIGHT=1 WQ_ENTITLEMENTS="$PWD/entitlements-hotd0g.plist" WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-141-LiquidGlass-hotd0g-unsigned.ipa" bash build.sh
) || FAIL=1

ls -lh "$ROOT/dist/" || true
shasum -a 256 "$ROOT/dist/"* || true
exit $FAIL
# race 1797511321
# race2 1797511673
