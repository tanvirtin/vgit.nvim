#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
mkdir -p out/check
tapes=("$@")
if [ ${#tapes[@]} -eq 0 ]; then tapes=($(ls *.tape | grep -v '^settings.tape$')); fi
for tape in "${tapes[@]}"; do
  echo "recording $tape"
  vhs "$tape" >/dev/null
done
