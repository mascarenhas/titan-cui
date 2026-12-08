#!/usr/bin/env bash
# Install titan-cui through LuaRocks into a dedicated scratch Titan SDK, check
# the published provider and rock payload, build and run outside consumers
# that find `cui` only through that SDK (no -I, no checkout on any path), then
# remove the rock with titan-uninstall. With CUI_SMOKE_BROWSER=1 (needs the
# titan-browser rock in that prefix, wasi-sdk 34, Node 26+ and a headless
# Chromium), also the companion titan-cui-browser: its payload, an offscreen
# consumer of the installed cui.a in Node and Chromium, a real App built against
# it and mounted in Chromium with the installed bindings (pixels, input, and the
# refusals of the confined manifests), and removal in dependency order. On
# Linux, the static consumers must need no window system's library, and
# `build_cui.lua audit-linux` checks the rock's build.
#
#   TITAN_PREFIX=/path/to/scratch-sdk .github/scripts/package-smoke.sh [ABSENT_WORKSPACE]
#   .github/scripts/package-smoke.sh --preflight-only     (checks only; never mutates)
#
# TITAN_PREFIX must be a Titan SDK *installed* at that prefix (Lua, LuaRocks and
# the titan rock built there). A copied SDK is refused: its launchers embed the
# original tree, so installing through them would write into the original.
#
# Before anything is installed or removed, the preflight proves that every tool
# this script and the rock's hooks run, and every place they write, resolves
# inside TITAN_PREFIX, and it reads each launcher before running anything:
#   - the launchers that execute on this platform (Unix: the bin/ scripts;
#     Windows: titan-install.bat, titan-uninstall.bat, titanc.exe, luarocks.exe,
#     lua.exe), resolved through symlinks, and every absolute path written in
#     the scripts, in Unix and drive-letter spellings;
#   - the private installer state titan-uninstall acts on (it takes its tree
#     from its own script's location, not from --tree);
#   - `titanc --print-root`, LuaRocks' deploy directories and interpreter;
#   - command resolution with the SDK first on PATH (unresolved is refused).
# Interpreters in a launcher's #! line may be system shells. It always refuses
# the developer's SDK (~/.local/titan) and the Titan 0.6.5 integration prefix
# (/tmp/titan-065/int/prefix); add more with CUI_SMOKE_REFUSE=dir1:dir2.
# .github/scripts/package-smoke-selftest.sh checks the refusals without an SDK.
set -euo pipefail

# Ambient SDK selection must not reach any check or tool below.
unset ROCKS_TREE TITAN_ROOT TITANC TITAN_PATH TITAN_PATH_0_6 TITAN_EXTRA_CPPFLAGS TITAN_TARGET \
  TITAN_NO_LINE_DIRECTIVES LUA_PATH LUA_CPATH LUA_PATH_5_5 LUA_CPATH_5_5 LUA_INIT LUA_INIT_5_5 \
  LUAROCKS_CONFIG LUAROCKS_CONFIG_5_5 LUAROCKS_SYSCONFDIR

die() { echo "package-smoke: $*" >&2; exit 1; }

preflight_only=0
if [ "${1:-}" = "--preflight-only" ]; then preflight_only=1; shift; fi

repo=$(cd "$(dirname "$0")/../.." && pwd)
rockspec=titan-cui-0.1.0-1.rockspec
browser_rockspec=titan-cui-browser-0.1.0-1.rockspec
smoke_browser=${CUI_SMOKE_BROWSER:-0}
case $smoke_browser in 0 | 1) ;; *) die "CUI_SMOKE_BROWSER must be 0 or 1" ;; esac

case $(uname -s) in
  Linux | Darwin | FreeBSD | NetBSD | OpenBSD | DragonFly) windows=0 ;;
  MINGW* | MSYS*) windows=1 ;;
  *) die "unsupported host $(uname -s) (Linux, macOS, the BSDs, or MSYS2 on Windows)" ;;
esac
# The self-test checks the Windows launcher layout on any host (with a
# stand-in cygpath); it never reaches a mutation.
if [ -n "${CUI_SMOKE_HOST:-}" ]; then
  ((preflight_only)) || die "CUI_SMOKE_HOST is only for --preflight-only self-tests"
  case $CUI_SMOKE_HOST in
    windows) windows=1 ;;
    unix) windows=0 ;;
    *) die "CUI_SMOKE_HOST must be windows or unix" ;;
  esac
fi

# ------------------------------------------------------------ path helpers
# Windows paths are compared in cygpath's mixed form (C:/x), ignoring case.

to_unix() { if ((windows)); then cygpath -u "$1"; else printf '%s\n' "$1"; fi; }
to_mixed() { if ((windows)); then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }
fold() { if ((windows)); then printf '%s\n' "$1" | tr '[:upper:]' '[:lower:]'; else printf '%s\n' "$1"; fi; }

canon_dir() {   # an existing directory's physical absolute path
  local d
  d=$(cd "$(to_unix "$1")" 2> /dev/null && pwd -P) || return 1
  to_mixed "$d"
}

canon_file() {   # an existing file's physical path, through symlinks
  local f t d n=0
  f=$(to_unix "$1")
  while [ -L "$f" ]; do
    n=$((n + 1))
    [ "$n" -le 40 ] || return 1
    t=$(readlink "$f") || return 1
    case $t in
      /*) f=$t ;;
      [A-Za-z]:[/\\]*) f=$(to_unix "$t") ;;
      *) f=$(dirname "$f")/$t ;;
    esac
  done
  [ -f "$f" ] || return 1
  d=$(canon_dir "$(dirname "$f")") || return 1
  printf '%s/%s\n' "${d%/}" "$(basename "$f")"
}

# The physical form of an absolute path whose tail need not exist (".../?.lua").
# Fails for a relative path, for "." or ".." in the missing tail, and for a
# drive-letter path off Windows.
canon_path() {
  local p=$1 d tail="" base
  case $p in
    [A-Za-z]:[/\\]*) ((windows)) || return 1; p=$(to_unix "$p") ;;
  esac
  case $p in /*) ;; *) return 1 ;; esac
  d=$p
  while [ ! -d "$d" ]; do
    case $(basename "$d") in . | ..) return 1 ;; esac
    tail="/$(basename "$d")$tail"
    d=$(dirname "$d")
  done
  base=$(canon_dir "$d") || return 1
  printf '%s%s\n' "${base%/}" "$tail"
}

within() {   # $1 (canonical) is $2 (canonical) or below it
  local c r
  c=$(fold "$1")
  r=$(fold "$2")
  case "$c" in "$r" | "$r"/*) return 0 ;; esac
  return 1
}

inside() { local c; c=$(canon_path "$1") && within "$c" "$sdk"; }

# Every absolute path written in a launcher, one per line: Unix (/x/y) and
# drive-letter (C:\x, C:/x, and the doubled C:\\x of Lua strings in .bat
# files) spellings, backslashes turned into slashes. In .bat files a path
# without a drive counts only when quoted ("\x", "\\server\x"): /b and /d
# are cmd.exe switches there.
launcher_paths() {
  local rooted="(^#!|[\"'=[;( ])/[A-Za-z0-9_.+@~,?-][A-Za-z0-9_.+/@~,?-]*"
  local drive="(^|[^A-Za-z0-9_])[A-Za-z]:[\\\\/][A-Za-z0-9_.+@~,?\\\\/-]*"
  case $1 in *.bat | *.BAT) rooted="\"[\\\\/][A-Za-z0-9_.+@~,?\\\\/-]+" ;; esac
  LC_ALL=C grep -aoE "$rooted|$drive" "$1" |
    sed -E -e "s/^(#!|[\"'=[;( ])//" -e 's/^[^A-Za-z/\\]([A-Za-z]:)/\1/' -e 's/\\+/\//g' | LC_ALL=C sort -u || true
}

# ---------------------------------------------------------------- preflight

[ -n "${TITAN_PREFIX:-}" ] || die "set TITAN_PREFIX to a dedicated scratch Titan SDK (see the header of this script)"
sdk=$(canon_dir "$TITAN_PREFIX") || die "TITAN_PREFIX=$TITAN_PREFIX is not a directory"
case $sdk in
  *[!A-Za-z0-9/._+,:@~-]*) die "TITAN_PREFIX=$sdk: use a prefix of letters, digits and / . _ + , : @ ~ - only" ;;
esac
sdk_u=$(to_unix "$sdk")
bin_u=$sdk_u/bin

# 1. Never a protected tree, nor inside one, nor containing one.
refuse="$HOME/.local/titan:/tmp/titan-065/int/prefix${CUI_SMOKE_REFUSE:+:$CUI_SMOKE_REFUSE}"
IFS=: read -r -a refused <<< "$refuse"
for r in "${refused[@]}"; do
  [ -n "$r" ] || continue
  rc=$(canon_dir "$r" 2> /dev/null) || rc=$r
  within "$sdk" "$rc" && die "refusing protected SDK $rc (TITAN_PREFIX=$sdk)"
  within "$rc" "$sdk" && die "TITAN_PREFIX=$sdk contains protected SDK $rc"
done

# 2. The launchers that run, as this platform names them, each a file inside
#    the SDK once symlinks are resolved; scripts are read, never run, here.
if ((windows)); then
  exe=.exe
  scripts=(titan-install.bat titan-uninstall.bat)
  binaries=(titanc.exe luarocks.exe lua.exe)
else
  exe=
  scripts=(titanc luarocks titan-install titan-uninstall)
  binaries=(lua)
fi
launcher_names=()
launcher_files=()
for name in "${scripts[@]}" "${binaries[@]}"; do
  [ -e "$bin_u/$name" ] || [ -L "$bin_u/$name" ] || die "missing $sdk/bin/$name"
  f=$(canon_file "$bin_u/$name") || die "$sdk/bin/$name does not resolve to a file"
  within "$f" "$sdk" || die "$sdk/bin/$name resolves to $f, outside $sdk"
  launcher_names+=("$name")
  launcher_files+=("$f")
done
launcher() {   # the checked physical path of launcher $1
  local i
  for i in "${!launcher_names[@]}"; do
    [ "${launcher_names[$i]}" = "$1" ] && printf '%s\n' "${launcher_files[$i]}" && return 0
  done
  return 1
}

# 3. Every absolute path written into the scripts points inside the SDK
#    (system shells in a #! line excepted). This is what rejects a copied SDK.
for name in "${scripts[@]}"; do
  f=$(to_unix "$(launcher "$name")")
  shebang=$(head -n 1 "$f" | tr -d '\r')
  if ((!windows)); then
    case $shebang in "#!"*) ;; *) die "$sdk/bin/$name is not a script launcher; it cannot be checked" ;; esac
  fi
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    inside "$p" && continue
    case "$shebang" in "#!$p" | "#!$p "*)
      case "$p" in /bin/sh | /bin/bash | /usr/bin/sh | /usr/bin/bash | /usr/bin/env) continue ;; esac ;;
    esac
    die "$sdk/bin/$name refers to $p, outside $sdk (a copied or foreign SDK?)"
  done < <(launcher_paths "$f")
done

# 4. titan-install and titan-uninstall run the titan rock's private scripts
#    in this tree, and the installer state they act on names this tree.
private=""
for name in "${scripts[@]}"; do
  case $name in titan-install* | titan-uninstall*) ;; *) continue ;; esac
  tool=${name%.bat}
  target=$(launcher_paths "$(to_unix "$(launcher "$name")")" | grep -E "/lib/luarocks/rocks-5\.5/titan/[^/]+/bin/$tool\$" || true)
  [ "$(printf '%s\n' "$target" | grep -c .)" = 1 ] || die "$sdk/bin/$name: cannot find the one titan rock script it runs"
  target=$(canon_path "$target") || die "$sdk/bin/$name: cannot resolve $target"
  [ -f "$(to_unix "$target")" ] || die "$sdk/bin/$name runs $target, which does not exist"
  here=${target%/bin/$tool}
  [ -z "$private" ] || [ "$(fold "$private")" = "$(fold "$here")" ] ||
    die "titan-install and titan-uninstall belong to different titan rocks ($private, $here)"
  private=$here
done
location=$(to_unix "$private/installer/location.lua")
[ -f "$location" ] || die "missing $private/installer/location.lua (not an installed Titan SDK?)"
[ -f "$(to_unix "$private/installer/titan_install.lua")" ] || die "missing $private/installer/titan_install.lua"
while IFS= read -r p; do
  [ -n "$p" ] || continue
  inside "$p" || die "$private/installer/location.lua refers to $p, outside $sdk"
done < <(launcher_paths "$location")
tree=$(sed -nE 's/.*tree = "([^"]*)".*/\1/p' "$location" | sed -e 's/\\\\/\//g')
tree=$(canon_dir "$tree" 2> /dev/null) || die "$private/installer/location.lua names no existing tree"
[ "$(fold "$tree")" = "$(fold "$sdk")" ] || die "the titan installer's recorded tree is $tree, not $sdk"

# 5. The compiler reports this root (titanc.exe is checked here, by running it).
root=$("$bin_u/titanc$exe" --print-root | tr -d '\r')
root_c=$(canon_dir "$root") || die "titanc --print-root printed $root"
[ "$(fold "$root_c")" = "$(fold "$sdk")" ] || die "titanc --print-root is $root_c, not $sdk"

# 6. LuaRocks, forced to this tree, deploys only inside it, runs the hooks'
#    $(SCRIPTS_DIR) launchers checked above, and builds with this tree's Lua.
#    On Windows the standalone luarocks.exe does not automatically locate
#    <sdk>/etc/luarocks/config-5.5.lua after LUAROCKS_CONFIG was scrubbed, so
#    verify that config file inside $sdk and bind LUAROCKS_CONFIG explicitly.
lr_cfg=""
if ((windows)); then
  lr_cfg_raw="$sdk_u/etc/luarocks/config-5.5.lua"
  [ -f "$lr_cfg_raw" ] || die "missing $sdk/etc/luarocks/config-5.5.lua"
  lr_cfg=$(canon_file "$lr_cfg_raw") || die "cannot resolve $sdk/etc/luarocks/config-5.5.lua"
  within "$lr_cfg" "$sdk" || die "$sdk/etc/luarocks/config-5.5.lua resolves to $lr_cfg, outside $sdk"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    inside "$p" || die "$sdk/etc/luarocks/config-5.5.lua refers to $p, outside $sdk"
  done < <(launcher_paths "$(to_unix "$lr_cfg")")
fi
lr() {
  if ((windows)); then
    LUAROCKS_CONFIG="$lr_cfg" "$bin_u/luarocks.exe" --lua-version=5.5 --tree="$sdk" "$@"
  else
    "$bin_u/luarocks" --tree="$sdk" "$@"
  fi
}
v=$(lr config deploy_bin_dir | tr -d '\r')
v_c=$(canon_dir "$v") || die "luarocks --tree=$sdk config deploy_bin_dir is $v"
[ "$(fold "$v_c")" = "$(fold "$sdk/bin")" ] || die "luarocks deploy_bin_dir is $v_c, not $sdk/bin"
for key in deploy_lib_dir deploy_lua_dir; do
  v=$(lr config "$key" | tr -d '\r')
  inside "$v" || die "luarocks --tree=$sdk config $key is $v, outside $sdk"
done
lua_interp=$(lr config variables.LUA | tr -d '\r')
lua_c=$(canon_file "$lua_interp") || die "luarocks variables.LUA ($lua_interp) is not a file"
within "$lua_c" "$sdk" || die "luarocks variables.LUA is $lua_c, outside $sdk"
lua_interp=$(to_unix "$lua_c")

# 7. With the SDK first on PATH, the commands tools may look up resolve inside it.
export PATH="$bin_u:$PATH"
for cmd in "${scripts[@]}" "${binaries[@]}"; do
  w=$(command -v "$cmd") || die "$cmd does not resolve on PATH"
  f=$(canon_file "$w") || die "$cmd resolves to $w, which is not a file"
  within "$f" "$sdk" || die "$cmd resolves to $f, outside $sdk"
done
# 8. The browser part needs the browser SDK installed in this tree as the
#    titan-browser rock (titan-cui-browser depends on it), not only its files,
#    and Node 26+ and a headless Chromium to run its consumers (host tools, not
#    the SDK's: only their versions are asked).
if [ "$smoke_browser" = 1 ]; then
  [ -f "$sdk_u/lib/titan-browser/0.6/analysis-target" ] ||
    die "CUI_SMOKE_BROWSER=1 needs the Titan browser SDK in $sdk (missing lib/titan-browser/0.6/analysis-target)"
  [ -n "$(ls -d "$sdk_u"/lib/luarocks/rocks-5.5/titan-browser/*/ 2> /dev/null)" ] ||
    die "CUI_SMOKE_BROWSER=1 needs the titan-browser rock installed in $sdk (luarocks --tree=$sdk install titan-browser)"
  node_bin=${TITAN_NODE:-$(command -v node || true)}
  [ -n "$node_bin" ] && [ -x "$node_bin" ] || die "CUI_SMOKE_BROWSER=1 needs Node 26 or newer (TITAN_NODE or node on PATH)"
  node_major=$("$node_bin" --version | tr -d '\r' | sed -nE 's/^v([0-9]+)\..*/\1/p')
  [ "${node_major:-0}" -ge 26 ] || die "CUI_SMOKE_BROWSER=1 needs Node 26 or newer; $node_bin is $("$node_bin" --version)"
  chrome_bin=${TITAN_CHROME:-$(command -v chrome-headless-shell google-chrome chromium 2> /dev/null | head -1 || true)}
  [ -n "$chrome_bin" ] && [ -x "$chrome_bin" ] ||
    die "CUI_SMOKE_BROWSER=1 needs a headless Chromium 137 or newer (TITAN_CHROME, or chrome-headless-shell, google-chrome or chromium on PATH)"
  export TITAN_NODE=$node_bin TITAN_CHROME=$chrome_bin
fi
echo "package-smoke: preflight passed for $sdk"
((preflight_only)) && exit 0

# The verified tools, by absolute path.
titanc=$bin_u/titanc$exe
if ((windows)); then
  uninstall=$(cygpath -w "$(launcher titan-uninstall.bat)")
else
  uninstall=$(to_unix "$(launcher titan-uninstall)")
fi

# ---------------------------------------------------------------- install

workspace=${1:-$(mktemp -d "${TMPDIR:-/tmp}/cui-package-smoke.XXXXXX")}
[ -e "$workspace" ] && [ -n "$(ls -A "$workspace" 2> /dev/null)" ] && die "$workspace is not empty"
mkdir -p "$workspace"
lib=$sdk_u/lib/titan/0.6
blib=$sdk_u/lib/titan-browser/0.6
# The linux provider (every Linux window backend, chosen at run time; the default):
# its programs must need no window system's library. CUI_PLATFORM=x11, wayland or
# headless builds the single-backend provider instead, which is checked as is.
linux=0
if ! ((windows)) && [ "$(uname -s)" = Linux ] && [ "${CUI_PLATFORM:-linux}" = linux ]; then linux=1; fi
# Nothing below may write into a protected tree: checked against this stamp at the end.
stamp=$workspace/protected.stamp
: > "$stamp"

# The checked launcher, by absolute path (the prefix holds no blanks or cmd.exe
# metacharacters, so the cmd.exe line needs no inner quoting).
remove() {
  if ((windows)); then
    MSYS2_ARG_CONV_EXCL='*' cmd.exe /d /c "$uninstall $1 0.1.0-1"
  else
    "$uninstall" "$1" 0.1.0-1
  fi
}
# A run that fails part way still removes every rock it installed, newest first,
# so the scratch SDK is left as it was found.
attempted=()
cleanup() {
  local rc=$? i
  for ((i = ${#attempted[@]} - 1; i >= 0; i--)); do
    if lr show "${attempted[i]}" > /dev/null 2>&1; then
      echo "package-smoke: removing ${attempted[i]} after the failure" >&2
      remove "${attempted[i]}" >&2 || true
    fi
  done
  exit "$rc"
}
trap cleanup EXIT

# Build from a copy of the checkout (without build products), so the shared
# working copy is never written. On Linux every window backend must be built.
src=$workspace/src
mkdir "$src"
(cd "$repo" && tar --exclude=./build --exclude=./dist --exclude=./.git -cf - .) | (cd "$src" && tar -xf -)
if ((linux)); then export CUI_REQUIRE_BACKENDS=wayland,x11; fi
attempted+=(titan-cui)
(cd "$src" && lr make "$rockspec")

rock_dir=$(lr show --rock-dir titan-cui | tr -d '\r')
rock_dir=$(to_unix "$rock_dir")
test -s "$rock_dir/doc/index.md"
test -s "$rock_dir/skills/titan-cui/SKILL.md"
licenses="LICENSE THIRD_PARTY_NOTICES.md licenses/CUI-LICENSE.txt licenses/LICENSE-Inter.txt licenses/LICENSE-Geist.txt
  licenses/LICENSE-Lucide.txt licenses/LICENSE-Unicode.txt licenses/LICENSE-stb.txt"
for f in $licenses; do test -s "$rock_dir/$f" || die "the rock has no $f"; done
paths_file=$sdk_u/lib/titan/.module-rocks/titan-cui.paths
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
test ! -e "$sdk_u/include/cui"   # header-free: no headers are published

# ---------------------------------------------------------------- consumers

consumer=$workspace/consumer
mkdir "$consumer"
cat > "$consumer/main.titan" << 'TITAN'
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

# A Linux program on the installed provider needs no window system's library:
# none in NEEDED, no window-system symbol left for the dynamic linker.
no_window_deps() {
  if readelf -d "$1" | grep -E '\(NEEDED\).*\[(libX11|libxcb|libwayland|libxkbcommon|libEGL|libGL)' >&2; then
    die "$1 needs a window system's library"
  fi
  if nm -D --undefined-only "$1" | awk '{ print $NF }' | grep -E '^(X|_X|wl_|xkb_|egl|glX)' >&2; then
    die "$1 leaves window-system symbols to the dynamic linker"
  fi
}

# CUI_SCREENSHOT proof of a windowed program on one backend: $1 backend, $2 the program.
# Its own runtime directory, and Xvfb for x11, so the developer's display is never used.
draws_on() {
  local backend=$1 exe=$2 png xdg
  png=$workspace/$backend-$(basename "$exe").png
  xdg=$(mktemp -d "${TMPDIR:-/tmp}/cui-smoke-xdg.XXXXXX")
  local run=(env -u DISPLAY -u WAYLAND_DISPLAY XDG_RUNTIME_DIR="$xdg" CUI_BACKEND="$backend"
    CUI_SCREENSHOT="$png" CUI_SCREENSHOT_FRAMES=5 CUI_RENDERER=software)
  if [ "$backend" = x11 ]; then run+=(xvfb-run -a -s "-screen 0 1280x800x24 -noreset"); fi
  "${run[@]}" "$exe"
  rm -rf "$xdg"
  [ "$(head -c 8 "$png" | od -An -c | tr -d ' ')" = '211PNG\r\n032\n' ] || die "no screenshot of $exe on $backend"
  echo "package-smoke: $(basename "$exe") drew on $backend"
}

native_consumer() {   # the dynamic consumer, built and run
  (
    cd "$consumer"
    if ((windows)); then
      "$titanc" --output build --exe build/consumer.exe main
      test "$(./build/consumer.exe | tr -d '\r')" = "$expected"
    else
      "$titanc" --output build --exe build/consumer main
      test "$(./build/consumer)" = "$expected"
    fi
  )
}
native_consumer
if ! ((windows)); then
  # --static with no -l: the provider recorded its system libraries (--export-lib)
  (
    cd "$consumer"
    "$titanc" --static --output build-static --exe build-static/consumer main
    test "$(./build-static/consumer)" = "$expected"
  )
fi
if ((linux)); then
  no_window_deps "$consumer/build/consumer"
  no_window_deps "$consumer/build-static/consumer"
  # a windowed program of the installed provider, --static, on headless and X11
  "$titanc" --static --tree "$src/examples/hello-cui" --output "$workspace/hello-static" \
    --exe "$workspace/hello-static/hello-cui" main
  no_window_deps "$workspace/hello-static/hello-cui"
  draws_on headless "$workspace/hello-static/hello-cui"
  if command -v xvfb-run > /dev/null; then
    draws_on x11 "$workspace/hello-static/hello-cui"
  else
    echo "package-smoke: xvfb-run is not installed; the X11 run is skipped"
  fi
  # the rock's own build: archive, dlopen tables, linked artifacts, B8
  (cd "$src" && "$lua_interp" scripts/build_cui.lua audit-linux --titanc "$titanc" --output build/rock)
fi

# ------------------------------------------------------- the browser companion

browser_installed=0
if [ "$smoke_browser" = 1 ]; then
  # (the companion's luarocks make pinned to this tree too, like every lr call)
  attempted+=(titan-cui-browser)
  (cd "$src" && lr make "$browser_rockspec")
  browser_installed=1
  browser_paths=$sdk_u/lib/titan/.module-rocks/titan-cui-browser.paths
  test -s "$browser_paths"
  test -f "$blib/cui.a" && test ! -L "$blib/cui.a"
  grep -qx "lib/titan-browser/0.6/cui.a" "$browser_paths"
  for f in cui cui-webgl cui-panel cui-page cui-capture cui-clipboard; do
    test -s "$blib/cui/$f.bindings.mjs" || die "the browser rock has no cui/$f.bindings.mjs"
  done
  for f in $licenses; do test -s "$blib/cui/$f" || die "the browser rock has no cui/$f"; done
  # an outside offscreen consumer of the installed cui.a, in Node and Chromium
  profile=$(tr -d ' \n\r' < "$blib/build-profile")
  (
    cd "$consumer"
    TITAN_BUILD_PROFILE=$profile "$titanc" --target browser --output build-browser --exe build-browser/consumer.mjs main
    for engine in node chromium; do
      "$blib/titan-browser-run" --engine $engine build-browser/consumer.mjs > $engine.out
      grep -qxF "$expected" $engine.out || die "the browser consumer printed $(cat $engine.out) in $engine"
      echo "package-smoke: the browser consumer ran in $engine"
    done
  )
  # A real App, built against the installed cui.a and mounted in Chromium with the
  # installed bindings modules (copied byte for byte beside the test page, which the
  # browser tests' harness serves from the checkout copy). BW-1 and BW-2 software:
  # the WebGL2 and Canvas 2D presenters draw a non-blank picture and take clicks.
  # BW-11: the installed manifests refuse what they do not grant (WebGL readback
  # without the capture module, ownerDocument in the confined panel profile).
  mount=$src/smoke-browser
  mkdir -p "$mount/www" "$mount/bindings"
  TITAN_BUILD_PROFILE=$profile "$titanc" --target browser --tree "$src/tests/browser/apps" \
    --output "$mount/obj" --exe "$mount/www/bw-probe.mjs" probe
  cp "$blib"/cui/*.bindings.mjs "$mount/bindings/"
  "$TITAN_NODE" "$src/tests/browser/run.mjs" --images "$mount/www" --bindings "$mount/bindings" \
    --shots "$workspace/browser-shots" BW-1 BW-2:software BW-11 | tee "$workspace/browser-gates.out"
  grep -qx '3/3 browser gates passed' "$workspace/browser-gates.out" ||
    die "an App from the installed titan-cui-browser failed in Chromium"
  echo "package-smoke: an App from the installed browser provider and bindings drew, took input and was refused what it was not granted"
fi

# ---------------------------------------------------------------- uninstall

# In dependency order: the companion only if this run installed it, then the native rock.
if ((browser_installed)); then
  remove titan-cui-browser
  test ! -e "$blib/cui.a" && test ! -e "$blib/cui"
  test ! -e "$browser_paths"
  if lr show titan-cui-browser > /dev/null 2>&1; then die "titan-cui-browser is still installed"; fi
  native_consumer   # the native rock still works without its companion
fi
remove titan-cui
test ! -e "$rock_dir"
test ! -e "$lib/cui.so" && test ! -e "$lib/cui.a" && test ! -e "$lib/cui.dll"
test ! -e "$paths_file"
if lr show titan-cui > /dev/null 2>&1; then die "titan-cui is still installed"; fi

# No residue, and nothing written into a protected tree.
residue=$( (ls -d "$lib"/cui* "$blib"/cui* "$sdk_u"/lib/titan/.module-rocks/titan-cui* 2> /dev/null || true) | head -5)
[ -z "$residue" ] || die "left behind: $residue"
for r in "${refused[@]}"; do
  [ -d "$r" ] || continue
  touched=$(find "$r" -newer "$stamp" -not -path '*/var/cache/titan-probes/*' -print 2> /dev/null | head -5)
  [ -z "$touched" ] || die "a protected tree changed: $touched"
done
echo "PASS: titan-cui$( ((browser_installed)) && echo ' and titan-cui-browser') install, payload, outside consumers and uninstall in $sdk"
