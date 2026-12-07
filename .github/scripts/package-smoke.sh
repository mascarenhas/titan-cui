#!/usr/bin/env bash
# Install titan-cui through LuaRocks into a dedicated scratch Titan SDK, check
# the published provider and rock payload, build and run outside consumers
# that find `cui` only through that SDK (no -I, no checkout on any path), then
# remove the rock with titan-uninstall.
#
#   TITAN_PREFIX=/path/to/scratch-sdk .github/scripts/package-smoke.sh [ABSENT_WORKSPACE]
#   .github/scripts/package-smoke.sh --preflight-only     (checks only; never mutates)
#
# TITAN_PREFIX must be a Titan SDK *installed* at that prefix (Lua, LuaRocks and
# the titan rock built there). A copied SDK is refused: its launchers embed the
# original tree, so installing through them would write into the original.
# Before anything is installed or removed the preflight proves that every tool
# this script runs, and every place it writes, resolves inside TITAN_PREFIX.
# It always refuses the developer's SDK (~/.local/titan) and the Titan 0.6.5
# integration prefix (/tmp/titan-065/int/prefix); add more with
# CUI_SMOKE_REFUSE=dir1:dir2.
set -euo pipefail

preflight_only=0
if [ "${1:-}" = "--preflight-only" ]; then preflight_only=1; shift; fi

repo=$(cd "$(dirname "$0")/../.." && pwd)
rockspec=titan-cui-0.1.0-1.rockspec

case $(uname -s) in
  MINGW* | MSYS*) windows=1 ;;
  *) windows=0 ;;
esac

die() { echo "package-smoke: $*" >&2; exit 1; }

canon() {   # an existing directory's physical absolute path
  if ((windows)); then cygpath -m "$(cd "$1" && pwd -P)"; else (cd "$1" && pwd -P); fi
}

# ---------------------------------------------------------------- preflight

[ -n "${TITAN_PREFIX:-}" ] || die "set TITAN_PREFIX to a dedicated scratch Titan SDK (see the header of this script)"
[ -d "$TITAN_PREFIX" ] || die "TITAN_PREFIX=$TITAN_PREFIX is not a directory"
sdk=$(canon "$TITAN_PREFIX")
bin=$sdk/bin

# 1. Never a protected tree, nor inside one, nor containing one.
refuse="$HOME/.local/titan:/tmp/titan-065/int/prefix${CUI_SMOKE_REFUSE:+:$CUI_SMOKE_REFUSE}"
IFS=: read -r -a refused <<< "$refuse"
for r in "${refused[@]}"; do
  [ -n "$r" ] || continue
  if [ -d "$r" ]; then rc=$(canon "$r"); else rc=$r; fi
  case "$sdk/" in "$rc"/*) die "refusing protected SDK $rc (TITAN_PREFIX=$sdk)" ;; esac
  case "$rc/" in "$sdk"/*) die "TITAN_PREFIX=$sdk contains protected SDK $rc" ;; esac
done

# 2. The SDK's own tools exist and the compiler reports this root.
exe=""; ((windows)) && exe=.exe
for tool in "titanc$exe" "luarocks$exe" titan-install titan-uninstall; do
  [ -x "$bin/$tool" ] || [ -f "$bin/$tool" ] || [ -f "$bin/$tool.bat" ] || die "missing $bin/$tool"
done
root=$("$bin/titanc$exe" --print-root | tr -d '\r')
[ -d "$root" ] || die "titanc --print-root printed $root"
[ "$(canon "$root")" = "$sdk" ] || die "titanc --print-root is $(canon "$root"), not $sdk"

# 3. Every absolute path written into the launchers points inside the SDK
#    (system shells in a #! line are allowed). This is what rejects a copied SDK.
canon_path() {   # physical form of an absolute path whose tail may not exist (e.g. ".../?.lua")
  local d=$1 tail=""
  while [ ! -d "$d" ] && [ "$d" != "/" ] && [ "$d" != "." ]; do tail="/$(basename "$d")$tail"; d=$(dirname "$d"); done
  local base; base=$(cd "$d" && pwd -P)
  if ((windows)); then base=$(cygpath -m "$base"); fi
  printf '%s%s\n' "${base%/}" "$tail"
}
inside() { local c; c=$(canon_path "$1"); case "$c" in "$sdk" | "$sdk"/*) return 0 ;; esac; return 1; }
for launcher in luarocks titan-install titan-uninstall titanc; do
  f=$bin/$launcher
  [ -f "$f" ] || continue
  shebang=$(head -n 1 "$f")
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if inside "$p"; then continue; fi
    case "$shebang" in "#!$p" | "#!$p "*) case "$p" in /bin/sh | /bin/bash | /usr/bin/sh | /usr/bin/bash | /usr/bin/env) continue ;; esac ;; esac
    die "$f refers to $p, outside $sdk (a copied or foreign SDK?)"
  done < <(grep -oE "(^#!|[\"'= \[;(])/[A-Za-z0-9_.+/-]*[A-Za-z0-9_.+-]" "$f" | sed -E "s/^(#!|[\"'= \[;(])//" | sort -u)
done

# 4. LuaRocks, forced to this tree, deploys only inside it. (Unrelated default
#    user-tree entries in its config are ignored: --tree is always passed.)
lr() {
  if ((windows)); then
    "$bin/luarocks.exe" --lua-version=5.5 --tree="$sdk" "$@"
  else
    "$bin/luarocks" --tree="$sdk" "$@"
  fi
}
for key in deploy_lib_dir deploy_bin_dir deploy_lua_dir; do
  v=$(lr config "$key" | tr -d '\r')
  ((windows)) && v=$(cygpath -m "$v")
  inside "$v" || die "luarocks --tree=$sdk config $key is $v, outside $sdk"
done
lua_interp=$(lr config variables.LUA | tr -d '\r')
((windows)) && lua_interp=$(cygpath -m "$lua_interp")
inside "$lua_interp" || die "luarocks variables.LUA is $lua_interp, outside $sdk"

# 5. With the SDK first on PATH, the commands used below resolve inside it.
export PATH="$bin:$PATH"
for cmd in titanc luarocks titan-install titan-uninstall; do
  w=$(command -v "$cmd" || true)
  [ -n "$w" ] || continue
  inside "$(cd "$(dirname "$w")" && pwd -P)/$(basename "$w")" || die "$cmd resolves to $w, outside $sdk"
done
unset ROCKS_TREE TITAN_ROOT TITANC TITAN_PATH TITAN_PATH_0_6 TITAN_EXTRA_CPPFLAGS TITAN_TARGET LUA_PATH LUA_CPATH
echo "package-smoke: preflight passed for $sdk"
((preflight_only)) && exit 0

# ---------------------------------------------------------------- install

workspace=${1:-$(mktemp -d "${TMPDIR:-/tmp}/cui-package-smoke.XXXXXX")}
[ -e "$workspace" ] && [ -n "$(ls -A "$workspace" 2>/dev/null)" ] && die "$workspace is not empty"
mkdir -p "$workspace"
lib=$sdk/lib/titan/0.6

# Build from a copy of the checkout (without build products), so the shared
# working copy is never written.
src=$workspace/src
mkdir "$src"
(cd "$repo" && tar --exclude=./build --exclude=./.git -cf - .) | (cd "$src" && tar -xf -)
(cd "$src" && lr make "$rockspec")

rock_dir=$(lr show --rock-dir titan-cui | tr -d '\r')
((windows)) && rock_dir=$(cygpath -u "$rock_dir")
test -s "$rock_dir/doc/index.md"
test -s "$rock_dir/skills/titan-cui/SKILL.md"
paths_file=$sdk/lib/titan/.module-rocks/titan-cui.paths
test -s "$paths_file"
if ((windows)); then
  test -f "$lib/cui.dll"
  test ! -e "$lib/cui.so" && test ! -e "$lib/cui.a"
  grep -qx "lib/titan/0.6/cui.dll" "$paths_file"
else
  test -f "$lib/cui.so" && test ! -L "$lib/cui.so"
  test -f "$lib/cui.a" && test ! -L "$lib/cui.a"
  grep -qx "lib/titan/0.6/cui.so" "$paths_file"
  grep -qx "lib/titan/0.6/cui.a" "$paths_file"
fi
test ! -e "$sdk/include/cui"   # header-free: no headers are published

# ---------------------------------------------------------------- consumers

consumer=$workspace/consumer
mkdir "$consumer"
cat > "$consumer/main.titan" <<'TITAN'
local io = import "io"
local strings = import "string"
local cui = import "cui"
local layout = import "cui.layout"
local controls = import "cui.controls"

function main(_args: {string}): integer
  const ui = cui.Context.offscreen(320, 200)
  defer ui:close()
  for _ = 1, 3 do
    ui:begin_frame()
    layout.column { ui = ui, pad = 16.0, gap = 8.0, body = function()
      controls.heading(ui, "Package smoke", 2)
      controls.button(ui, "Hello")
    end }
    ui:end_frame()
  end
  const rgba = ui:render_rgba()
  if #rgba ~= 320 * 200 * 4 then io.print("bad frame size " .. #rgba); return 1 end
  if rgba == strings.rep(strings.sub(rgba, 1, 4), 320 * 200) then io.print("blank frame"); return 1 end
  io.print("cui consumer: " .. #rgba .. " bytes")
  return 0
end
TITAN
expected="cui consumer: $((320 * 200 * 4)) bytes"
static_libs=$(cd "$src" && "$lua_interp" scripts/build_cui.lua print-static-libs --titanc "$bin/titanc$exe")
(
  cd "$consumer"
  if ((windows)); then
    titanc --output build --exe build/consumer.exe main
    test "$(./build/consumer.exe | tr -d '\r')" = "$expected"
  else
    titanc --output build --exe build/consumer main
    test "$(./build/consumer)" = "$expected"
    # shellcheck disable=SC2086  # the flags are separate words
    titanc --static $static_libs --output build-static --exe build-static/consumer main
    test "$(./build-static/consumer)" = "$expected"
  fi
)

# ---------------------------------------------------------------- uninstall

if ((windows)); then
  MSYS2_ARG_CONV_EXCL='*' cmd.exe /d /c "titan-uninstall.bat titan-cui"
else
  titan-uninstall titan-cui
fi
test ! -e "$rock_dir"
test ! -e "$lib/cui.so" && test ! -e "$lib/cui.a" && test ! -e "$lib/cui.dll"
test ! -e "$paths_file"
if lr show titan-cui > /dev/null 2>&1; then exit 1; fi
echo "PASS: titan-cui install, payload, outside consumers and uninstall in $sdk"
