#!/usr/bin/env bash
# Install titan-cui through LuaRocks into a dedicated scratch Titan SDK (from a
# source rock packed from this checkout), check the published provider and rock
# payload, build and run outside consumers that find `cui` only through that SDK
# (no -I, no checkout on any path): a catalog consumer calling into all eleven
# generated modules, and caffeine-instrument from the rock's own examples/; then
# remove the rock with titan-uninstall. With CUI_SMOKE_BROWSER=1 (needs the
# titan-browser rock in that prefix, wasi-sdk 34, Node 26+ and a headless
# Chromium), also the companion titan-cui-browser: its payload, the catalog
# consumer on the installed cui.a in Node and Chromium, a real App built against
# it and mounted in Chromium with the installed bindings (pixels, input, and the
# refusals of the confined manifests), the refusal of a cui.a member built for
# other Wasm features and of the other build profile, and removal in dependency
# order. On Linux, the consumers (the catalog consumer dynamic and --static, the
# --static hello-cui, caffeine-instrument) must need no window system's library;
# `make audit-linux` is CI's own step, not repeated here.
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
# the developer's own SDK (~/.local/titan); add more protected trees with
# CUI_SMOKE_REFUSE=dir1:dir2.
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
rockspec=titan-cui-0.2.0-1.rockspec
browser_rockspec=titan-cui-browser-0.2.0-1.rockspec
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
refuse="$HOME/.local/titan${CUI_SMOKE_REFUSE:+:$CUI_SMOKE_REFUSE}"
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
# The rocks are installed as source rocks packed from a git repository (below).
command -v git > /dev/null || die "the smoke needs git (the rocks are packed from a git repository)"
# 8. The browser part needs the browser SDK installed in this tree as the
#    titan-browser rock (titan-cui-browser depends on it), not only its files,
#    Node 26+ and a headless Chromium to run its consumers (host tools, not
#    the SDK's: only their versions are asked), and wasi-sdk 34's clang and
#    llvm-ar for the mismatch fixture.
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
  [ -n "${WASI_SDK_PATH:-}" ] && [ -x "$WASI_SDK_PATH/bin/clang" ] && [ -x "$WASI_SDK_PATH/bin/llvm-ar" ] ||
    die "CUI_SMOKE_BROWSER=1 needs WASI_SDK_PATH, a wasi-sdk 34 root with bin/clang and bin/llvm-ar"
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
    MSYS2_ARG_CONV_EXCL='*' cmd.exe /d /c "$uninstall $1 0.2.0-1"
  else
    "$uninstall" "$1" 0.2.0-1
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

# Build from a copy of the checkout's sources (the files git tracks or would track:
# no build products, nothing ignored), so the shared working copy is never written.
# The copy becomes a git repository tagged v0.2.0, like the release, and each rock is
# installed the way users get it: a source rock (`luarocks pack` of a copy of its
# rockspec whose source.url is that repository), built and installed by LuaRocks.
# On Linux every window backend must be built.
src=$workspace/src
mkdir "$src"
(cd "$repo" && git ls-files -z -co --exclude-standard | while IFS= read -r -d '' f; do
  if [ -e "$f" ]; then printf '%s\0' "$f"; fi
done | tar --null -T - -cf -) | (cd "$src" && tar -xf -)
(cd "$src" && git init -q && git add -A &&
  git -c user.name=package-smoke -c user.email=package-smoke@invalid -c commit.gpgsign=false \
    commit -q -m "titan-cui package smoke" && git -c tag.gpgsign=false tag v0.2.0)
rocks=$workspace/rocks
mkdir "$rocks"
src_url=$src
if ((windows)); then src_url=$(cygpath -m "$src"); fi
pack_install() {   # $1 rockspec: packed from $src into $rocks, then installed
  local rock=${1%.rockspec}.src.rock
  sed "s|^   url = \"git+https://github.com/mascarenhas/titan-cui.git\",|   url = \"git+file://$src_url\",|" \
    "$src/$1" > "$rocks/$1"
  grep -qF "url = \"git+file://$src_url\"," "$rocks/$1" || die "cannot point a copy of $1 at $src"
  (cd "$rocks" && lr pack "$1")
  test -s "$rocks/$rock" || die "luarocks pack wrote no $rock"
  (cd "$rocks" && lr install "$rock")
  echo "package-smoke: installed $rock"
}
if ((linux)); then export CUI_REQUIRE_BACKENDS=wayland,x11; fi
attempted+=(titan-cui)
pack_install "$rockspec"

rock_dir=$(lr show --rock-dir titan-cui | tr -d '\r')
rock_dir=$(to_unix "$rock_dir")
test -s "$rock_dir/doc/index.md"
test -s "$rock_dir/skills/titan-cui/SKILL.md"
test -s "$rock_dir/examples/hello-cui/main.titan"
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
# The catalog consumer (design §10.3): one call or more into each of the 11 generated
# modules, offscreen, through record inputs, a result written into the caller's record,
# an in/out array, callbacks through the root adapters (axis labels are asked for while
# the frame is drawn, so counted after render_rgba), and helpers without a Context: an
# output buffer shorter than the result (written < total) and a comparison callback.
cat > "$consumer/main.titan" << 'TITAN'
local io = import "io"
local strings = import "string"
local cui = import "cui"
local layout = import "cui.layout"
local controls = import "cui.controls"
local inputs = import "cui.inputs"
local navigation = import "cui.navigation"
local overlay = import "cui.overlay"
local data = import "cui.data"
local charts = import "cui.charts"
local planning = import "cui.planning"
local devtools = import "cui.devtools"
local ai = import "cui.ai"
local instruments = import "cui.instruments"
local social = import "cui.social"
local views = import "cui.views"
local kanban = import "cui.kanban"
local forms = import "cui.forms"
local commands = import "cui.commands"

local labels = 0

local function frames(ui: cui.Context): string
  const result = instruments.DotChartResult { hovered = 0, x = 0.0, value = 0.0, clicked = false }
  const times: {float} = { 9.0, 13.5 }
  local selected, page = 0, 0
  const tree = views.Tree<|string|>()
  tree:add_branch("src")
  tree:add("main.titan", "src")
  tree:set_open("src", true)
  const tree_cols: {views.Column<|string|>} = {
    views.Column<|string|> { title = "Name", width = 140.0, text = function(s: string): string return s end },
  }
  const tbl = views.Table<|string|>()
  tbl:set_rows({ "beta", "alpha" })
  const tbl_cols: {views.Column<|string|>} = {
    views.Column<|string|> { title = "Item", text = function(s: string): string return s end,
      less = function(a: string, b: string): boolean return a < b end },
  }
  tbl:sort_by(tbl_cols[1])
  const list = views.List<|string|>({ "one", "two" })
  const board = kanban.Board<|string|>()
  const todo_lane = board:add_lane("Todo")
  board:add("ship", todo_lane)
  const mode = forms.Choice<|string|>({ "a", "b" }, { "A", "B" }, "b")
  const form = forms.Form()
  const name_buf = form:text { label = "Name", required = true }
  name_buf:set("titan")
  const palette = commands.Palette()
  palette:add { title = "Ping", run = function() end }
  for _ = 1, 3 do
    ui:begin_frame()
    layout.column { ui = ui, pad = 12.0, gap = 6.0, body = function()
      controls.heading(ui, "Package smoke", 2)
      controls.button(ui, "Hello")
      const _, index = controls.segmented(ui, "seg", { "One", "Two", "Three" }, 2)
      selected = index
      const _, choice = inputs.select(ui, "pick", { "Red", "Green" }, 1)
      if choice ~= 1 then selected = -1 end
      const _, p = navigation.pagination(ui, "pages", 5, 3)
      page = p
      overlay.tooltip(ui, "tip")
      ai.tool_call(ui, "call", "search")
      social.chat_message(ui, "hello", true)
      planning.month_calendar { ui = ui, id = "month", month = cui.Date { year = 2026, month = 12, day = 1 },
        events = { planning.MonthEvent { title = "Ship", start = cui.Date { year = 2026, month = 12, day = 8 },
          all_day = true } }, cell_height = 20.0 }
      charts.sankey { ui = ui, id = "flow", nodes = { "in", "out" },
        links = { charts.SankeyLink { from = 1, to = 2, value = 3.0 } }, height = 60.0 }
      instruments.dot_chart { ui = ui, id = "dots", count = 4, height = 120.0, x_min = 0.0, x_max = 3.0,
        series = { instruments.DotSeries { values = { 1.0, 2.0, 3.0, 4.0 }, name = "cups", accent = true } },
        x_label = function(x: float): string
          labels = labels + 1
          return strings.format("%.0f", x)
        end, into = result }
      instruments.event_track { ui = ui, id = "track", times = times, capacity = 8, min = 0.0, max = 24.0 }
      tree:show { ui = ui, id = "smoke-tree", columns = tree_cols, height = cui.px(64.0) }
      tbl:show { ui = ui, id = "smoke-tbl", columns = tbl_cols }
      tbl:grid { ui = ui, id = "smoke-grid", columns = tbl_cols, height = cui.px(60.0) }
      list:show { ui = ui, id = "smoke-list", row = function(u: cui.Context, item: string) controls.text(u, item) end }
      list:show { ui = ui, id = "smoke-rlist", reorderable = true,
        row = function(u: cui.Context, item: string) controls.text(u, item) end }
      board:show(ui, "smoke-board", function(u: cui.Context, card: string) controls.text(u, card) end)
      mode:segmented(ui, "smoke-choice")
      form:show(ui, "smoke-form")
      palette:show(ui, "smoke-palette", cui.MOD_PRIMARY, cui.KEY_K)
    end }
    ui:end_frame()
  end
  if result.hovered ~= 0 or result.clicked then return "dot_chart reported a pointer that was never there" end
  if selected ~= 2 then return "segmented/select index " .. selected end
  if page ~= 3 then return "pagination page " .. page end
  if #times ~= 2 or times[1] ~= 9.0 or times[2] ~= 13.5 then return "event_track changed its times" end
  if tree:count() ~= 2 or tbl:rows()[1] ~= "alpha" or list:count() ~= 2 then return "views model state mismatch" end
  if todo_lane:count() ~= 1 or mode:get() ~= "b" or not form:is_valid() or palette:is_open() then
    return "high-level model state mismatch"
  end
  return ""
end

-- Helpers without a Context: an output buffer shorter than the result (written < total),
-- a comparison callback, and values that round-trip.
local function helpers(): string
  local before, after = "", ""
  for i = 1, 30 do
    before = before .. "line " .. i .. "\n"
    after = after .. (i == 2 and "changed" or i == 28 and "changed too" or "line " .. i) .. "\n"
  end
  -- two changes far apart, room for one hunk: the count of all of them, the first written
  -- (hunk lines are 0-based line numbers, not indexes)
  const total, hunks, stats = data.diff_compute(before, after, 0, 1)
  if total ~= 2 or #hunks ~= 1 or hunks[1].old_start ~= 1 or stats.added ~= 2 then
    return "diff_compute gave " .. total .. " hunks, " .. #hunks .. " written"
  end
  const written, pairs = devtools.url_params("https://example.test/p?a=1&b=2&c=3", 2)
  if written ~= 2 or #pairs ~= 2 or pairs[1].key ~= "a" or pairs[2].value ~= "2" then
    return "url_params wrote " .. written .. " pairs"
  end
  if devtools.cron_next("0 9 * * *", 0, 0) == nil then return "cron_next found no next run" end
  if devtools.cron_next("not a cron line", 0, 0) ~= nil then return "cron_next accepted nonsense" end
  local calls = 0
  const nodes = {
    data.TreeNode { parent = 0, first_child = 0, next_sibling = 2, flags = 0 },
    data.TreeNode { parent = 0, first_child = 0, next_sibling = 0, flags = 0 },
  }
  const root = data.tree_sort(nodes, 1, function(a: integer, b: integer): integer
    calls = calls + 1
    return b - a
  end)
  if calls == 0 or root ~= 2 or nodes[2].next_sibling ~= 1 then return "tree_sort root " .. root end
  const day = inputs.date_from_days(inputs.date_to_days(cui.Date { year = 2026, month = 12, day = 8 }))
  if day.year ~= 2026 or day.month ~= 12 or day.day ~= 8 then return "date round trip" end
  return ""
end

function main(_args: {string}): integer
  const ui = cui.Context.offscreen(320, 640)
  defer ui:close()
  local problem = frames(ui)
  if problem == "" then problem = helpers() end
  if problem ~= "" then io.print("catalog: " .. problem); return 1 end
  const rgba = ui:render_rgba()
  if #rgba ~= 320 * 640 * 4 then io.print("bad frame size " .. #rgba); return 1 end
  if rgba == strings.rep(strings.sub(rgba, 1, 4), 320 * 640) then io.print("blank frame"); return 1 end
  if labels == 0 then io.print("catalog: the axis labels were never asked for"); return 1 end
  io.print("cui consumer: " .. #rgba .. " bytes")
  return 0
end
TITAN
expected="cui consumer: $((320 * 640 * 4)) bytes"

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
fi
# A showcase from the installed rock's own examples/ copy (copied out, the rock is
# never written): built dynamically against the installed provider (the --static
# path is the consumer's and hello-cui's above); on Linux, also run on the headless
# backend with its screenshot taken.
cp -R "$rock_dir/examples/caffeine-instrument" "$workspace/caffeine-src"
caffeine=$workspace/caffeine/caffeine-instrument
if ((windows)); then caffeine=$caffeine.exe; fi
"$titanc" --tree "$workspace/caffeine-src" --output "$workspace/caffeine" --exe "$caffeine" main
test -s "$caffeine"
if ((linux)); then
  no_window_deps "$caffeine"
  draws_on headless "$caffeine"
fi
echo "package-smoke: caffeine-instrument from the installed rock's examples built"

# ------------------------------------------------------- the browser companion

browser_installed=0
if [ "$smoke_browser" = 1 ]; then
  # (the companion's luarocks pack and install pinned to this tree too, like every lr call)
  attempted+=(titan-cui-browser)
  pack_install "$browser_rockspec"
  browser_installed=1
  browser_paths=$sdk_u/lib/titan/.module-rocks/titan-cui-browser.paths
  test -s "$browser_paths"
  test -f "$blib/cui.a" && test ! -L "$blib/cui.a"
  grep -qx "lib/titan-browser/0.6/cui.a" "$browser_paths"
  bindings=$("$lua_interp" -e "for _, n in ipairs(dofile('$src/scripts/cui_sources.lua').browser_bindings) do print(n) end")
  [ -n "$bindings" ] || die "scripts/cui_sources.lua lists no browser bindings modules"
  for f in $bindings; do
    test -s "$blib/cui/$f" || die "the browser rock has no cui/$f"
  done
  for f in $licenses; do test -s "$blib/cui/$f" || die "the browser rock has no cui/$f"; done
  # every browser module's object is in the installed cui.a (cui.controls -> controls.o)
  members=$("$WASI_SDK_PATH/bin/llvm-ar" t "$blib/cui.a")
  roots=$("$lua_interp" -e "for _, n in ipairs(dofile('$src/scripts/cui_sources.lua').browser_roots) do print(n) end")
  [ -n "$roots" ] || die "scripts/cui_sources.lua lists no browser modules"
  for m in $roots; do
    grep -qx "${m##*.}.o" <<< "$members" || die "the browser cui.a has no member for $m"
  done
  echo "package-smoke: the browser cui.a holds all $(wc -w <<< "$roots") browser modules"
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
  # The fixture of the mismatch check below: a copy of the installed cui.a with one
  # more member, compiled for wasm32 without the browser SDK's exception-handling
  # feature. Every input is made here, in the workspace.
  bad=$workspace/mismatch
  mkdir -p "$bad/lib"
  printf 'int cui_smoke_mismatch(void) { return 1; }\n' > "$bad/mismatch.c"
  "$WASI_SDK_PATH/bin/clang" --target=wasm32-wasip1 -O2 -c "$bad/mismatch.c" -o "$bad/mismatch.o"
  cp "$blib/cui.a" "$bad/lib/cui.a"
  "$WASI_SDK_PATH/bin/llvm-ar" q "$bad/lib/cui.a" "$bad/mismatch.o"
  # Separately, the SDK's profile selection: the other build profile is refused up front.
  other_profile=validation
  if [ "$profile" = validation ]; then other_profile=production; fi
  if (cd "$consumer" && TITAN_BUILD_PROFILE=$other_profile "$titanc" --target browser \
    --output build-profile --exe build-profile/consumer.mjs main) > "$bad/profile.txt" 2>&1; then
    die "a $other_profile build was accepted by the $profile browser SDK"
  fi
  grep -qF "was built with the $profile profile, but this build uses $other_profile" "$bad/profile.txt" ||
    die "the $other_profile build was refused for another reason: $(tail -1 "$bad/profile.txt")"
  echo "package-smoke: the SDK's $profile profile is enforced (a $other_profile build is refused)"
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
    --shots "$workspace/browser-shots" --case BW-1 --case BW-2:software --case BW-11 | tee "$workspace/browser-gates.out"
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
  # A genuine target mismatch (static-compiled-modules.md, "Target selection"): the
  # fixture's cui.a, offered to the browser consumer through TITAN_PATH_0_6, must be
  # refused at the scan, naming the member. (Only now: the SDK's own
  # lib/titan-browser/0.6 is searched first, so an installed cui.a would be chosen.)
  if (cd "$consumer" && TITAN_PATH_0_6="$bad/lib" TITAN_BUILD_PROFILE=$profile "$titanc" --target browser \
    --output build-mismatch --exe build-mismatch/consumer.mjs main) > "$bad/refusal.txt" 2>&1; then
    die "a cui.a with a member built for other Wasm features was accepted"
  fi
  grep -qF "cannot inspect static provider" "$bad/refusal.txt" &&
    grep -qF 'name "mismatch.o": target mismatch: Wasm features' "$bad/refusal.txt" ||
    die "the mismatched cui.a was refused for another reason: $(grep -m1 error "$bad/refusal.txt")"
  echo "package-smoke: a cui.a member built for other Wasm features is refused, naming the member"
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
