#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the emulator checks inside the development container (see scripts/px check).
# Every check has its own Azahar, display and virtual SD card, so several run at the same time.
# They prove correctness, never performance. Logs: /px-build/logs/, screenshots: dist/checks/.
set -euo pipefail

OUT=/px-build
ENGINE=dist/portal-xp.3dsx
ESSENTIALS=games/essentials-v21.1
mkdir -p "$OUT/logs" dist/checks

# smoke NAME APP RESULT [ARG...]: RESULT is the name the app reports under.
smoke() {
  local name="$1" app="$2" result="$3"; shift 3
  bash tests/smoke/azahar-smoke.sh --3dsx "$app" --result "portal-xp/test/$result.txt" \
    --expect "^PORTALXP_TEST $result PASS" --screenshot "dist/checks/$name.png" --timeout 300 "$@"
}
# engine_smoke NAME RESULT [ARG...]: boots the engine with tests/engine/<NAME>check.
engine_smoke() {
  local name="$1" result="$2" dir="tests/engine/$1check"; shift 2
  smoke "$name" "$ENGINE" "$result" --sd-file "$dir/mkxp.json=portal-xp/game/mkxp.json" \
    --sd-file "$dir/${name}check.rb=portal-xp/game/${name}check.rb" "$@"
}

check_hello() { smoke hello dist/hello.3dsx hello; }
check_engine() { engine_smoke engine mkxp --allow-lost-images; } # fills the memory on purpose
# An error that no script handles ends in a message and an orderly exit.
check_error() {
  local dir=tests/engine/errorcheck
  bash tests/smoke/azahar-smoke.sh --3dsx "$ENGINE" --result portal-xp/mkxp-stderr.txt --until '^exit: clean shutdown' \
    --expect "^mkxp-z-3ds: .*Unplaced occurred" --screenshot dist/checks/error.png --timeout 60 \
    --sd-file "$dir/mkxp.json=portal-xp/game/mkxp.json" --sd-file "$dir/errorcheck.rb=portal-xp/game/errorcheck.rb"
}
check_render() {
  ruby tests/engine/rendercheck/make-transmap.rb --out "$OUT/trans-map.png"
  engine_smoke render render --sd-file "$OUT/trans-map.png=portal-xp/game/trans-map.png"
}
check_title() {
  local a="$OUT/titlecheck" g=portal-xp/game/Graphics
  ruby tests/engine/titlecheck/make-assets.rb --out-dir "$a"
  engine_smoke title title --sd-file "$a/title.png=$g/Titles/title.png" \
    --sd-file "$a/windowskin.png=$g/Windowskins/windowskin.png"
}
check_tile() {
  local a="$OUT/tilecheck" g=portal-xp/game/Graphics
  ruby tests/engine/tilecheck/make-assets.rb --out-dir "$a"
  engine_smoke tile tile --sd-file "$a/tileset.png=$g/Tilesets/tileset.png" \
    --sd-file "$a/autotile.png=$g/Autotiles/autotile.png" \
    --sd-file "$a/single.png=$g/Autotiles/single.png" \
    --sd-file "$a/autotile192.png=$g/Autotiles/autotile192.png"
}

# Converter: host tests, then a converted synthetic game booted from the games directory.
check_converter() {
  ruby tests/converter/convert_test.rb
  ruby tests/fixtures/make-rmxp-game.rb --out "$OUT/convert/game"
  ruby converter/portal-xp-convert --game "$OUT/convert/game" --out "$OUT/convert/sd" \
    --id portal-xp-convert-test --patch-set tests/converter/patches --clean
  smoke converter "$ENGINE" convert --sd-dir "$OUT/convert/sd/portal-xp=portal-xp"
}
# File cache: written, cut in the middle and damaged, on the PC with memory checks.
check_filecache() {
  local a="$OUT/filecache" m=engine/3ds/platform
  mkdir -p "$a"
  g++ -std=c++14 -O1 -g -Wall -Wextra -fsanitize=address,undefined -I"$m" tests/filecache/filecache_test.cpp "$m/filecache.cpp" -lz -o "$a/test"
  "$a/test" "$a"
}
# Map scanner: the same names as Ruby finds, on the PC with memory checks. Also the maps of the real game, if it is there.
check_mapscan() {
  local a="$OUT/mapscan" m=engine/3ds/platform
  mkdir -p "$a"
  g++ -std=c++14 -O1 -g -Wall -Wextra -fsanitize=address,undefined -I"$m" tests/mapscan/scan.cpp "$m/mapscan.cpp" -o "$a/scan"
  if [ -d "$ESSENTIALS" ]; then ruby tests/mapscan/mapscan_test.rb "$a/scan" "$a/files" "$ESSENTIALS"
  else ruby tests/mapscan/mapscan_test.rb "$a/scan" "$a/files"; fi
}
# PNG reader: every kind of file and damaged ones, on the PC with memory checks.
check_png() {
  local a="$OUT/png" m=engine/3ds/display
  mkdir -p "$a"
  g++ -std=c++14 -O1 -g -Wall -Wextra -fsanitize=address,undefined -I"$m" tests/png/read.cpp "$m/pngreader.cpp" -lz -o "$a/read"
  ruby tests/png/png_test.rb "$a/read" "$a/files"
}
# MIDI player: on the PC with memory checks, then on the emulator (without sound: it has no DSP).
check_midi() {
  local a="$OUT/midi" m=engine/3ds/platform/midi g=portal-xp/game
  ruby tests/midi/make-assets.rb --out-dir "$a"
  g++ -std=c++14 -O1 -g -Wall -Wextra -fsanitize=address,undefined -I"$m" tests/midi/render.cpp "$m/midisynth.cpp" -o "$a/render"
  ruby tests/midi/midi_test.rb "$a/render" "$a"
  engine_smoke midi midi --sd-file "$a/bank.sf2=$g/bank.sf2" --sd-file "$a/tone.mid=$g/tone.mid"
}
# Local only, not part of "all": Essentials v21.1 from games/, walking on two maps.
# essentials NAME RESULT PROBE...: converts a copy on the volume, because reading thousands of files
# through a Windows mount is slow. The lock keeps checks that run together from copying at once.
essentials() {
  local name="$1" result="$2" probe args=(); shift 2
  [ -f "$ESSENTIALS/Game.ini" ] || { echo "$ESSENTIALS: no game there"; return 1; }
  for probe in "$@"; do args+=(--preload "tests/probes/$probe.rb"); done
  mkdir -p "$OUT/$ESSENTIALS"
  flock "$OUT/games/.lock" cp -ru --preserve=timestamps "$ESSENTIALS/." "$OUT/$ESSENTIALS/"
  ruby converter/portal-xp-convert --game "$OUT/$ESSENTIALS" --out "$OUT/$name/sd" --id essentials "${args[@]}"
  [ -z "${REMOTE:-}" ] || cp "$OUT/remote/remote.key" "$OUT/$name/sd/portal-xp/"
  smoke "$name" "$ENGINE" "$result" --sd-dir "$OUT/$name/sd/portal-xp=portal-xp" --timeout 600
}
check_map() { essentials map realmap map_probe; }
# What the patch off_screen leaves out must not be noticed: everything on the screen is in its place.
check_visible() { essentials visible realmap visible_probe map_probe; }
# The session probe records while the map probe walks.
check_session() { essentials session session map_probe session_probe; }
# In and out of a house: the largest images of the game must fit in memory.
check_doors() { essentials doors doors door_probe; }
# A wild battle and its bag: the most textures at once.
check_battle() { essentials battle battle battle_probe; }
# Remote control for tests: the PC's side against the app in the emulator (scripts/px build remote first).
check_remote() {
  local key client status=0
  # the code must not be in the normal app
  if grep -qa 'PORTALXP-REMOTE' "$ENGINE"; then echo "$ENGINE has remote control"; return 1; fi
  key="$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  mkdir -p "$OUT/remote" && echo "$key" > "$OUT/remote/remote.key"
  PX_TEST_KEY="$key" timeout 400 ruby tests/remote/remote_test.rb & client=$!
  REMOTE=1 ENGINE=dist/portal-xp-remote.3dsx essentials remote remote map_start_probe remote_probe || status=1
  kill "$client" 2>/dev/null || true
  return "$status"
}
# Many battles and maps: what stays in memory.
check_leak() { essentials leak leak leak_probe; }
# Overlapping grass animations: no image stays behind.
check_grass() { essentials grass grass grass_probe; }
# Attacks with the largest images, with the heap as after a long session.
check_attack() { essentials attack attack attack_probe; }

if [ "${1:-}" = --one ]; then
  start=$SECONDS log="$OUT/logs/check-$2.log"
  if bash "$0" --body "$2" >"$log" 2>&1; then
    echo "PASS  $2 ($((SECONDS - start)) s) $(grep -m1 PORTALXP_TEST "$log" | xargs)"
  else
    echo "FAIL  $2, see $log:"; tail -n 30 "$log"; exit 1
  fi
  exit 0
fi
if [ "${1:-}" = --body ]; then "check_$2"; exit; fi

[ $# -gt 0 ] || set -- all
[ "$*" != all ] || set -- hello engine error render title tile converter midi png filecache mapscan
for c in "$@"; do
  case "$c" in hello|engine|error|render|title|tile|converter|midi|png|filecache|mapscan|map|visible|session|doors|battle|leak|grass|attack|remote) ;; *) echo "check: unknown check: $c" >&2; exit 2 ;; esac
done
printf '%s\n' "$@" | xargs -P "${PX_CHECKS:-3}" -I{} bash "$0" --one {}
