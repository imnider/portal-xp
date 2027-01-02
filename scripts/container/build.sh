#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds Portal XP targets inside the development container (see scripts/px build).
# hello, sdbench, ruby and deps do not depend on each other and build in parallel; engine links ruby and
# deps, so it comes last. Full logs: /px-build/logs/.
set -euo pipefail

OUT=/px-build
JOBS="${PX_JOBS:-6}"
TOOLCHAIN="$DEVKITPRO/cmake/3DS.cmake"
mkdir -p "$OUT/logs" dist

build_hello() {
  cmake -S apps/hello -B "$OUT/hello" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN"
  cmake --build "$OUT/hello"
  cp "$OUT/hello/hello.3dsx" dist/
}
build_sdbench() {
  cmake -S apps/sdbench -B "$OUT/sdbench" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN"
  cmake --build "$OUT/sdbench"
  cp "$OUT/sdbench/sdbench.3dsx" dist/
}
build_ruby() { bash engine/3ds/ruby/build.sh --build-dir "$OUT/ruby" --jobs "$JOBS"; }
build_deps() { bash engine/3ds/deps/build.sh --build-dir "$OUT/deps" --jobs "$JOBS"; }
build_engine() {
  cmake -S engine/3ds -B "$OUT/engine" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
    -DRUBY3DS_DIR="$OUT/ruby" -DDEPS3DS_DIR="$OUT/deps/prefix"
  cmake --build "$OUT/engine" -j "$((JOBS * 2))"
  cp "$OUT/engine/mkxp-z.3dsx" dist/portal-xp.3dsx
}

# The engine with remote control for tests (engine/3ds/platform/remote3ds.cpp). Never for a release.
build_remote() {
  cmake -S engine/3ds -B "$OUT/engine-remote" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
    -DRUBY3DS_DIR="$OUT/ruby" -DDEPS3DS_DIR="$OUT/deps/prefix" -DPORTALXP_REMOTE=ON
  cmake --build "$OUT/engine-remote" -j "$((JOBS * 2))"
  cp "$OUT/engine-remote/mkxp-z.3dsx" dist/portal-xp-remote.3dsx
}

# run TARGET: builds it with its output in a log file; prints the end of the log on failure.
run() {
  local start=$SECONDS log="$OUT/logs/build-$1.log"
  # A child shell keeps `set -e` active; it would be ignored inside an `if` condition.
  if bash "$0" --one "$1" >"$log" 2>&1; then
    echo "ok    $1 ($((SECONDS - start)) s)"
  else
    echo "FAIL  $1, see $log:"; tail -n 40 "$log"; return 1
  fi
}

if [ "${1:-}" = --one ]; then "build_$2"; exit; fi

[ $# -gt 0 ] || set -- all
WANT=" $* "
[ "$WANT" != " all " ] || WANT=" hello sdbench ruby deps engine "
for t in $WANT; do
  case "$t" in hello|sdbench|ruby|deps|engine|remote) ;; *) echo "build: unknown target: $t" >&2; exit 2 ;; esac
done

pids=()
for t in hello sdbench ruby deps; do
  case "$WANT" in *" $t "*) run "$t" & pids+=($!) ;; esac
done
status=0
for p in "${pids[@]}"; do wait "$p" || status=1; done
[ "$status" -eq 0 ] || exit 1
case "$WANT" in *" engine "*) run engine ;; esac
case "$WANT" in *" remote "*) run remote ;; esac # not in "all"
