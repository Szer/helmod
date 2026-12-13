#!/usr/bin/env bash
set -euo pipefail
engine=$(realpath "${1:?Factorio installation directory required}")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
repo=$(git rev-parse --show-toplevel)
cd "$repo"
for source in legacy fork upstream; do
  if [[ $source != upstream ]]; then
    revision=0c2f5d0b5df08c2c5627d2a993b93a45ff79c4df
    if [[ $source == legacy ]]; then revision=5a8db3e22a4e7ebe967267d01b01f71e7e3c9752; fi
    owner=Szer
    mod=helmod-fork
  else
    revision=df9dd3af513f27fabf9810f07f90ca05b15740a6
    owner=Helfima
    mod=helmod
  fi
  echo "Testing plans from $mod at $revision"
  history=$repo
  if ! git cat-file -e "$revision^{commit}" 2>/dev/null; then
    history="$work/$source-history"
    git init -q --bare "$history"
    git -C "$history" fetch -q --no-tags --depth=1 "https://github.com/$owner/helmod.git" "$revision"
  fi
  profile="$work/$source"
  mkdir -p "$profile/source-mods/$mod" "$profile/test-mods"
  git -C "$history" archive "$revision" src | tar -x --strip-components=1 -C "$profile/source-mods/$mod"
  cat test/generator-spent-fluid-prototypes.lua >> "$profile/source-mods/$mod/data-final-fixes.lua"
  cp test/write_compat_plan.lua "$profile/source-mods/$mod/"
  echo 'require "write_compat_plan"' >> "$profile/source-mods/$mod/control.lua"
  printf '[path]\nread-data=%s/data\nwrite-data=%s/write\n' "$engine" "$profile" > "$profile/config.ini"
  factorio=("$engine/bin/x64/factorio" --config "$profile/config.ini")
  "${factorio[@]}" --mod-directory "$profile/source-mods" --create "$profile/source.zip" > "$profile/log" || { cat "$profile/log"; exit 1; }
  cp -R src "$profile/test-mods/helmod-fork"
  cat test/generator-spent-fluid-prototypes.lua >> "$profile/test-mods/helmod-fork/data-final-fixes.lua"
  cp test/test_generator_spent_fluid.lua test/read_compat_plan.lua "$profile/test-mods/helmod-fork/"
  echo 'require "read_compat_plan"' >> "$profile/test-mods/helmod-fork/control.lua"
  playback=$(mktemp -d "$profile/playback.XXXXXX")
  cp "$profile/source.zip" "$playback/test.zip"
  printf '[path]\nread-data=%s/data\nwrite-data=%s/write\n' "$engine" "$playback" > "$playback/config.ini"
  "$engine/bin/x64/factorio" --config "$playback/config.ini" --mod-directory "$profile/test-mods" --benchmark "$playback/test.zip" --benchmark-ticks 125 > "$profile/log" || { cat "$profile/log"; exit 1; }
  grep -F 'PLAN COMPATIBILITY PASSED' "$profile/log"
done
