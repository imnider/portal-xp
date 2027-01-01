#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the emulator checks inside the development container (see scripts/px check).
# Every check has its own Azahar, display and virtual SD card, so several run at the same time.
# They prove correctness, never performance. Logs: /px-build/logs/, screenshots: dist/checks/.
set -euo pipefail

OUT=/px-build
ENGINE=dist/mkxp-z.3dsx
mkdir -p "$OUT/logs" dist/checks

# smoke NAME APP RESULT [ARG...]: RESULT is the name the app reports under.
smoke() {
  local name="$1" app="$2" result="$3"; shift 3
  bash tests/smoke/azahar-smoke.sh --3dsx "$app" --result "rmxp3ds/test/$result.txt" \
    --expect "^RMXP3DS_TEST $result PASS" --screenshot "dist/checks/$name.png" --timeout 300 "$@"
}
# engine_smoke NAME RESULT [ARG...]: boots the engine with tests/engine/<NAME>check.
engine_smoke() {
  local name="$1" result="$2" dir="tests/engine/$1check"; shift 2
  smoke "$name" "$ENGINE" "$result" --sd-file "$dir/mkxp.json=rmxp3ds/game/mkxp.json" \
    --sd-file "$dir/${name}check.rb=rmxp3ds/game/${name}check.rb" "$@"
}

check_hello() { smoke hello dist/hello.3dsx hello; }
check_engine() { engine_smoke engine mkxp; }
check_render() {
  ruby tests/engine/rendercheck/make-transmap.rb --out "$OUT/trans-map.png"
  engine_smoke render render --sd-file "$OUT/trans-map.png=rmxp3ds/game/trans-map.png"
}
check_title() {
  local a="$OUT/titlecheck" g=rmxp3ds/game/Graphics
  ruby tests/engine/titlecheck/make-assets.rb --out-dir "$a"
  engine_smoke title title --sd-file "$a/title.png=$g/Titles/title.png" \
    --sd-file "$a/windowskin.png=$g/Windowskins/windowskin.png"
}
check_tile() {
  local a="$OUT/tilecheck" g=rmxp3ds/game/Graphics
  ruby tests/engine/tilecheck/make-assets.rb --out-dir "$a"
  engine_smoke tile tile --sd-file "$a/tileset.png=$g/Tilesets/tileset.png" \
    --sd-file "$a/autotile.png=$g/Autotiles/autotile.png" \
    --sd-file "$a/single.png=$g/Autotiles/single.png" \
    --sd-file "$a/autotile192.png=$g/Autotiles/autotile192.png"
}

if [ "${1:-}" = --one ]; then
  start=$SECONDS log="$OUT/logs/check-$2.log"
  if bash "$0" --body "$2" >"$log" 2>&1; then
    echo "PASS  $2 ($((SECONDS - start)) s) $(grep -m1 RMXP3DS_TEST "$log" | xargs)"
  else
    echo "FAIL  $2, see $log:"; tail -n 30 "$log"; exit 1
  fi
  exit 0
fi
if [ "${1:-}" = --body ]; then "check_$2"; exit; fi

[ $# -gt 0 ] || set -- all
[ "$*" != all ] || set -- hello engine render title tile
for c in "$@"; do
  case "$c" in hello|engine|render|title|tile) ;; *) echo "check: unknown check: $c" >&2; exit 2 ;; esac
done
printf '%s\n' "$@" | xargs -P "${PX_CHECKS:-3}" -I{} bash "$0" --one {}
