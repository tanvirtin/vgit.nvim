#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
scene="$1"
dir="$2"
shift 2
"$here/demo.sh" "$scene"
export XDG_CONFIG_HOME=/tmp/vgit-demo-xdg/config XDG_DATA_HOME=/tmp/vgit-demo-xdg/data XDG_STATE_HOME=/tmp/vgit-demo-xdg/state XDG_CACHE_HOME=/tmp/vgit-demo-xdg/cache
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
cd "/tmp/vgit-demo/$dir"
clear
exec nvim -u "$here/init.lua" "$@"
