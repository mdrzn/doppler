#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Run in a clean x64 Linux checkout. An optional archive argument reuses a
# local download. Its digest is always checked before extraction.
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
tmp=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/doppler-ci.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

archive=${1:-}
if [[ -z $archive ]]; then
    archive="$tmp/blood.tar.gz"
    curl --fail --silent --show-error --location --retry 3 --proto '=https' \
        --output "$archive" \
        https://github.com/anomalyco/blood/releases/download/v0.0.24/blood-0.0.24-linux-x86_64.tar.gz
fi
expected=e17a873659d8efbc8b772a50fdfda5d4caa34918f03d69b7bbc519028aceda94
actual=$(sha256sum < "$archive")
[[ ${actual%% *} == "$expected" ]] || { echo 'Blood archive checksum mismatch.' >&2; exit 1; }
mkdir "$tmp/toolchain"
tar -xzf "$archive" -C "$tmp/toolchain"
export PATH="$tmp/toolchain:$PATH" BLOOD_CACHE_DIR="$tmp/cache"
export BLOOD_OFFLINE=1 BLOOD_CPU=x86-64 BLOOD_CC="${BLOOD_CC:-clang-18}"

blood --version
for pkg in model probe; do
    blood check "$pkg"
    blood lint "$pkg"
    blood test "$pkg"
done
bash tools/build-linux.sh

# Assert ownership without logging a dump of every process on the runner.
python3 - <<'PY'
import json
import os
import socket
import subprocess

with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
    listener.bind(("127.0.0.1", 0))
    listener.listen(1)
    port = listener.getsockname()[1]
    result = subprocess.run(["dist/doppler-probe", "--once"], check=True,
                            stdout=subprocess.PIPE, timeout=15)
    snapshot = json.loads(result.stdout)
    rows = [r for r in snapshot["rows"] if r["pid"] == os.getpid()]
    if snapshot["error"] or not snapshot["tcp_ok"] or len(rows) != 1:
        raise SystemExit("Unable to sample Linux TCP listeners")
    matches = [s for s in rows[0]["listeners"] if s["address"] == "127.0.0.1"
               and not s["v6"] and s["port"] == port]
    if len(matches) != 1:
        raise SystemExit("Unexpected Linux TCP listener ownership")
print("Linux TCP listener ownership verified")
PY
