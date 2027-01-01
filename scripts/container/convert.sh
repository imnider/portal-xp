#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Converts a game inside the development container (see scripts/px convert). The game is copied to
# the volume first, and only changed files again later: reading thousands of files through a Windows
# mount for every step is slow. The package goes to /px-build/sd, and to dist/sd with --export.
set -euo pipefail

GAME="${1:?convert: DIR missing}"; shift
EXPORT=0
ARGS=()
for a in "$@"; do
  if [ "$a" = --export ]; then EXPORT=1; else ARGS+=("$a"); fi
done
[ -f "$GAME/Game.ini" ] || { echo "convert: no Game.ini in $GAME" >&2; exit 2; }
COPY="/px-build/games/$(basename "$GAME")"
mkdir -p "$COPY"
cp -ru --preserve=timestamps "$GAME/." "$COPY/"
ruby converter/portal-xp-convert --game "$COPY" --out /px-build/sd --runtime dist/portal-xp.3dsx "${ARGS[@]}"
if [ "$EXPORT" -eq 1 ]; then
  mkdir -p dist/sd
  cp -ru --preserve=timestamps /px-build/sd/. dist/sd/
  echo "copied to dist/sd"
fi
