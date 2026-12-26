#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
if [[ $(uname -sm) != 'Linux x86_64' ]]; then
    echo 'Build doppler-probe on x86-64 Linux or WSL.' >&2
    exit 1
fi

# WSL --exec starts a non-interactive shell with no profile.
if ! command -v blood >/dev/null 2>&1; then
    export PATH="$HOME/.blood/bin:$PATH"
fi
if ! command -v blood >/dev/null 2>&1; then
    echo 'Put Blood on PATH or in ~/.blood/bin inside WSL.' >&2
    exit 1
fi

out=${1:-dist/doppler-probe}
if [[ -L dist || -L "$out" || -d "$out" ]]; then
    echo 'Refusing a linked dist directory or non-regular output path.' >&2
    exit 1
fi
mkdir -p -- "$(dirname -- "$out")"
BLOOD_CPU=x86-64 blood build --release probe.main -o "$out"
