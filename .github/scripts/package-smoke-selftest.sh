#!/usr/bin/env bash
# Checks package-smoke.sh's preflight without any real SDK and without
# mutating anything: builds stand-in scratch SDKs (shell scripts in place of
# every tool) under a temporary directory, shows that `--preflight-only`
# accepts a self-contained one and refuses each variant whose launchers,
# installer state or tool answers point at a different tree, and that no
# refusal runs a mutating launcher or changes a file. The Unix layout is
# checked as is; the Windows layout (.bat launchers, drive-letter paths, the
# doubled backslashes of Lua strings) is checked through a stand-in cygpath
# that maps the drive Z: to the temporary directory.
#
#   bash .github/scripts/package-smoke-selftest.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
smoke=$here/package-smoke.sh
root=$(mktemp -d "${TMPDIR:-/tmp}/cui-smoke-selftest.XXXXXX")
trap 'rm -rf "$root"' EXIT
root=$(cd "$root" && pwd -P)
version=0.6.4-1
failures=0

fail() { echo "not ok - $*" >&2; failures=$((failures + 1)); }

# ------------------------------------------------------------ stand-in SDKs

# Anything the preflight must never run leaves EXECUTED in its tree.
marker() { printf '#!/bin/sh\ntouch %s/EXECUTED\nexit 1\n' "$1"; }

# A LuaRocks-installed Titan SDK at $1, Unix layout (LuaRocks 3.13 wrappers).
unix_sdk() {
  local p=$1 priv=$1/lib/luarocks/rocks-5.5/titan/$version tool
  mkdir -p "$p/bin" "$p/etc/luarocks" "$p/share/lua/5.5" "$p/lib/lua/5.5" "$priv/bin" "$priv/installer"
  marker "$p" > "$p/bin/lua"
  for tool in titan-install titan-uninstall; do
    marker "$p" > "$priv/bin/$tool"
    cat > "$p/bin/$tool" << EOF
#!/bin/sh

LUAROCKS_SYSCONFDIR='$p/etc/luarocks' exec '$p/bin/lua' -e 'package.path="$p/share/lua/5.5/?.lua;$p/share/lua/5.5/?/init.lua;"..package.path;package.cpath="$p/lib/lua/5.5/?.so;"..package.cpath;local k,l,_=pcall(require,"luarocks.loader") _=k and l.add_context("titan","$version")' '$priv/bin/$tool' "\$@"
EOF
  done
  : > "$priv/installer/titan_install.lua"
  printf 'return { tree = "%s", lua_dir = "%s", luarocks = "%s/bin/luarocks", digests = "lib/titan/0.6/sdk-digests" }\n' \
    "$p" "$p" "$p" > "$priv/installer/location.lua"
  # titanc and luarocks answer only the read-only queries the preflight makes;
  # titanc honours TITAN_ROOT and luarocks LUAROCKS_CONFIG (here: the tree the
  # named file sits in) like the real ones.
  cat > "$p/bin/titanc" << EOF
#!/bin/sh
if [ "\$1" = --print-root ]; then echo "\${TITAN_ROOT:-$p}"; exit 0; fi
touch $p/EXECUTED; exit 1
EOF
  cat > "$p/bin/luarocks" << EOF
#!/bin/sh
if [ -n "\${LUAROCKS_CONFIG:-}" ]; then t=\$(dirname "\$LUAROCKS_CONFIG"); else t='$p'; fi
case "\$*" in
  *"config deploy_bin_dir") echo "\$t/bin" ;;
  *"config deploy_lib_dir") echo "\$t/lib/lua/5.5" ;;
  *"config deploy_lua_dir") echo "\$t/share/lua/5.5" ;;
  *"config variables.LUA") echo "\$t/bin/lua" ;;
  *) touch $p/EXECUTED; exit 1 ;;
esac
EOF
  chmod +x "$p/bin/"* "$priv/bin/"*
}

# The same at $1, Windows layout as $2 (Z:\name): .bat wrappers as LuaRocks
# writes them, stand-in .exe tools.
windows_sdk() {
  local p=$1 w=$2 ww=${2//\\/\\\\} priv=$1/lib/luarocks/rocks-5.5/titan/$version tool
  mkdir -p "$p/bin" "$p/etc/luarocks" "$p/share/lua/5.5" "$p/lib/lua/5.5" "$priv/bin" "$priv/installer"
  marker "$p" > "$p/bin/lua.exe"
  for tool in titan-install titan-uninstall; do
    marker "$p" > "$priv/bin/$tool"
    {
      printf '%s\r\n' '@echo off' 'setlocal' "set \"LUAROCKS_SYSCONFDIR=$w\\etc\\luarocks\""
      printf '%s %%*\r\n' "\"$w\\bin\\lua.exe\" -e \"package.path=\\\"$ww\\\\share\\\\lua\\\\5.5\\\\?.lua;$ww\\\\share\\\\lua\\\\5.5\\\\?\\\\init.lua;\\\"..package.path;package.cpath=\\\"$ww\\\\lib\\\\lua\\\\5.5\\\\?.dll;\\\"..package.cpath;local k,l,_=pcall(require,'luarocks.loader') _=k and l.add_context('titan','$version')\" \"$w\\lib\\luarocks\\rocks-5.5\\titan\\$version\\bin\\$tool\""
      printf '%s\r\n' 'exit /b %ERRORLEVEL%'
    } > "$p/bin/$tool.bat"
  done
  : > "$priv/installer/titan_install.lua"
  printf 'return { tree = "%s", lua_dir = "%s", luarocks = "%s/bin/luarocks.exe", digests = "lib/titan/0.6/sdk-digests" }\n' \
    "${w//\\//}" "${w//\\//}" "${w//\\//}" > "$priv/installer/location.lua"
  printf 'rocks_trees = { { name = "system", root = "%s" } }\nvariables = { LUA = "%s/bin/lua.exe" }\n' \
    "${w//\\//}" "${w//\\//}" > "$p/etc/luarocks/config-5.5.lua"
  cat > "$p/bin/titanc.exe" << EOF
#!/bin/sh
if [ "\$1" = --print-root ]; then printf '%s\r\n' '$w'; exit 0; fi
touch $p/EXECUTED; exit 1
EOF
  cat > "$p/bin/luarocks.exe" << EOF
#!/bin/sh
if [ "\${LUAROCKS_CONFIG:-}" != "${w//\\//}/etc/luarocks/config-5.5.lua" ]; then
  echo "luarocks.exe: expected LUAROCKS_CONFIG=${w//\\//}/etc/luarocks/config-5.5.lua, got '\${LUAROCKS_CONFIG:-}'" >&2
  exit 1
fi
case "\$*" in
  *"config deploy_bin_dir") printf '%s\r\n' '$w\\bin' ;;
  *"config deploy_lib_dir") printf '%s\r\n' '$w\\lib\\lua\\5.5' ;;
  *"config deploy_lua_dir") printf '%s\r\n' '$w\\share\\lua\\5.5' ;;
  *"config variables.LUA") printf '%s\r\n' '$w\\bin\\lua.exe' ;;
  *) touch $p/EXECUTED; exit 1 ;;
esac
EOF
  chmod +x "$p/bin/"* "$priv/bin/"*
}

# MSYS2's cygpath, for the Windows layout: the drive Z: is $root.
mkdir -p "$root/fakebin"
cat > "$root/fakebin/cygpath" << 'EOF'
#!/bin/sh
d=$SELFTEST_DRIVE
case $1 in
  -u) p=$(printf '%s' "$2" | tr '\\' /)
      case $p in [Zz]:/*) p=$d${p#??} ;; [Zz]:) p=$d ;; esac ;;
  -m | -w) p=$(printf '%s' "$2" | tr '\\' /)
      case $p in "$d") p=Z:/ ;; "$d"/*) p=Z:${p#"$d"} ;; esac
      if [ "$1" = -w ]; then p=$(printf '%s' "$p" | tr / '\\'); fi ;;
  *) exit 2 ;;
esac
printf '%s\n' "$p"
EOF
chmod +x "$root/fakebin/cygpath"

# ------------------------------------------------------------ the checks

snapshot() {   # every name, file checksum and symlink target under $root
  (cd "$root" && {
    find . -print
    find . -type f -exec cksum {} +
    find . -type l -exec ls -l {} +
  } | LC_ALL=C sort | cksum)
}

preflight() {   # TITAN_PREFIX, then optional CUI_SMOKE_HOST
  env TITAN_PREFIX="$1" CUI_SMOKE_HOST="${2:-}" CUI_SMOKE_REFUSE="${REFUSE:-}" \
    SELFTEST_DRIVE="$root" PATH="$root/fakebin:$PATH" \
    bash "$smoke" --preflight-only 2>&1
}

accepts() {   # name, prefix, [host]
  local out
  if out=$(preflight "$2" "${3:-}"); then echo "ok - accepts $1"; else fail "$1 was refused: $out"; fi
  if [ -n "$(find "$root" -name EXECUTED)" ]; then fail "$1: a mutating launcher ran"; fi
}

refuses() {   # name, expected message part, prefix, [host]
  local before after out
  before=$(snapshot)
  if out=$(preflight "$3" "${4:-}"); then fail "$1 was accepted"; return; fi
  after=$(snapshot)
  case $out in *"$2"*) ;; *) fail "$1: refused for another reason: $out"; return ;; esac
  [ "$before" = "$after" ] || fail "$1: the scratch trees changed"
  if [ -n "$(find "$root" -name EXECUTED)" ]; then fail "$1: a mutating launcher ran"; return; fi
  echo "ok - refuses $1 ($2)"
}

# A fresh stand-in per case, so one mutation never hides another.
n=0
fresh() { n=$((n + 1)); s=$root/u$n; unix_sdk "$s"; }
other=$root/other
unix_sdk "$other"

# Unix layout
fresh; accepts "a self-contained Unix SDK" "$s"
fresh; TITAN_ROOT=$other accepts "ambient TITAN_ROOT, cleared before titanc --print-root" "$s"
fresh; LUAROCKS_CONFIG=$other/config.lua accepts "ambient LUAROCKS_CONFIG, cleared before the LuaRocks checks" "$s"
fresh; sed -i.bak "s#$s/lib/luarocks/rocks-5.5/titan/$version/bin/titan-uninstall#$other/lib/luarocks/rocks-5.5/titan/$version/bin/titan-uninstall#" "$s/bin/titan-uninstall"; rm "$s/bin/titan-uninstall.bak"
refuses "titan-uninstall running another tree's script" "titan-uninstall refers to $other" "$s"
fresh; sed -i.bak "s#'$s/bin/lua'#'$other/bin/lua'#" "$s/bin/titan-install"; rm "$s/bin/titan-install.bak"
refuses "titan-install running another tree's Lua" "titan-install refers to $other/bin/lua" "$s"
fresh; rm "$s/bin/titan-uninstall"; ln -s "$other/bin/titan-uninstall" "$s/bin/titan-uninstall"
refuses "titan-uninstall symlinked into another tree" "titan-uninstall resolves to $other" "$s"
fresh; mv "$s/bin" "$s/bin.real"; ln -s "$other/bin" "$s/bin"
refuses "bin/ symlinked to another tree's" "resolves to $other" "$s"
fresh; rm "$s/bin/titan-uninstall"
refuses "a missing titan-uninstall" "missing $s/bin/titan-uninstall" "$s"
fresh; sed -i.bak "s#tree = \"$s\"#tree = \"$other\"#" "$s/lib/luarocks/rocks-5.5/titan/$version/installer/location.lua"
rm "$s/lib/luarocks/rocks-5.5/titan/$version/installer/location.lua.bak"
refuses "installer state recording another tree" "location.lua refers to $other" "$s"
# (an answer computed at run time: no foreign path is written in the launcher)
fresh; sed -i.bak 's#^  \*"config deploy_bin_dir").*#  *"config deploy_bin_dir") cd "$(dirname "$0")/../.." \&\& echo "$PWD/other/bin" ;;#' "$s/bin/luarocks"
rm "$s/bin/luarocks.bak"
refuses "LuaRocks deploying launchers to another tree" "deploy_bin_dir is $other/bin" "$s"
fresh; sed -i.bak "s#TITAN_ROOT:-$s#TITAN_ROOT:-$other#" "$s/bin/titanc"; rm "$s/bin/titanc.bak"
refuses "titanc reporting another root" "titanc --print-root is $other" "$s"
fresh; sed -i.bak "s#'$s/bin/lua'#'$s/lib/../../other/bin/lua'#" "$s/bin/titan-install"; rm "$s/bin/titan-install.bak"
refuses "a path leaving the tree through .." "titan-install refers to $s/lib/../../other/bin/lua" "$s"
fresh; cp -pR "$s" "$root/copy"
refuses "a copied SDK" "refers to $s" "$root/copy"
fresh; REFUSE=$s refuses "a protected tree (CUI_SMOKE_REFUSE)" "refusing protected SDK $s" "$s"
fresh; CUI_SMOKE_BROWSER=1 refuses "the browser smoke without a browser SDK" "missing lib/titan-browser/0.6/analysis-target" "$s"
fresh; mkdir -p "$s/lib/titan-browser/0.6"; : > "$s/lib/titan-browser/0.6/analysis-target"
CUI_SMOKE_BROWSER=1 refuses "the browser SDK files without the titan-browser rock" "needs the titan-browser rock installed" "$s"
# stand-in host tools for the browser part: only their versions are asked (wasi-sdk:
# that its clang and llvm-ar are there)
mkdir -p "$root/hosttools/wasi-sdk/bin"
printf '#!/bin/sh\necho v26.1.0\n' > "$root/hosttools/node26"
printf '#!/bin/sh\necho v24.4.0\n' > "$root/hosttools/node24"
printf '#!/bin/sh\nexit 0\n' > "$root/hosttools/chrome"
printf '#!/bin/sh\nexit 0\n' > "$root/hosttools/wasi-sdk/bin/clang"
printf '#!/bin/sh\nexit 0\n' > "$root/hosttools/wasi-sdk/bin/llvm-ar"
chmod +x "$root/hosttools/"* "$root/hosttools/wasi-sdk/bin/"*
browser_sdk() { mkdir -p "$s/lib/titan-browser/0.6" "$s/lib/luarocks/rocks-5.5/titan-browser/0.6.5-1"; : > "$s/lib/titan-browser/0.6/analysis-target"; }
fresh; browser_sdk
CUI_SMOKE_BROWSER=1 TITAN_NODE=$root/hosttools/node26 TITAN_CHROME=$root/hosttools/chrome WASI_SDK_PATH=$root/hosttools/wasi-sdk \
  accepts "the browser smoke with the titan-browser rock, Node 26, a Chromium and wasi-sdk" "$s"
fresh; browser_sdk
CUI_SMOKE_BROWSER=1 TITAN_NODE=$root/hosttools/node24 TITAN_CHROME=$root/hosttools/chrome WASI_SDK_PATH=$root/hosttools/wasi-sdk \
  refuses "the browser smoke with Node 24" "needs Node 26 or newer" "$s"
fresh; browser_sdk
CUI_SMOKE_BROWSER=1 TITAN_NODE=$root/hosttools/node26 TITAN_CHROME=$root/hosttools/missing-chrome WASI_SDK_PATH=$root/hosttools/wasi-sdk \
  refuses "the browser smoke without a Chromium" "needs a headless Chromium" "$s"
fresh; browser_sdk
CUI_SMOKE_BROWSER=1 TITAN_NODE=$root/hosttools/node26 TITAN_CHROME=$root/hosttools/chrome WASI_SDK_PATH=$root/hosttools/missing-wasi-sdk \
  refuses "the browser smoke without wasi-sdk" "needs WASI_SDK_PATH" "$s"
fresh; CUI_SMOKE_BROWSER=yes refuses "a CUI_SMOKE_BROWSER other than 0 or 1" "CUI_SMOKE_BROWSER must be 0 or 1" "$s"
fresh; before=$(snapshot)
if out=$(env TITAN_PREFIX="$s" CUI_SMOKE_HOST=unix bash "$smoke" 2>&1); then
  fail "CUI_SMOKE_HOST without --preflight-only was accepted"
elif [ "$before" != "$(snapshot)" ]; then fail "CUI_SMOKE_HOST without --preflight-only changed files"
else case $out in *"only for --preflight-only"*) echo "ok - refuses CUI_SMOKE_HOST outside --preflight-only" ;;
  *) fail "CUI_SMOKE_HOST without --preflight-only: $out" ;; esac
fi

# Windows layout (Z: is $root)
wfresh() { n=$((n + 1)); s=$root/w$n; windows_sdk "$s" "Z:\\w$n"; }
wfresh; accepts "a self-contained Windows SDK" "$s" windows
wfresh; w=Z:\\${s##*/}; sed -i.bak "s#\"$(printf '%s' "$w" | sed 's#\\#\\\\#g')\\\\bin\\\\lua.exe\"#\"Z:\\\\other\\\\bin\\\\lua.exe\"#" "$s/bin/titan-install.bat"; rm "$s/bin/titan-install.bat.bak"
refuses "titan-install.bat running another tree's lua.exe" "titan-install.bat refers to Z:/other/bin/lua.exe" "$s" windows
wfresh; w=${s##*/}; sed -i.bak "s#Z:\\\\\\\\$w\\\\\\\\share#Z:\\\\\\\\other\\\\\\\\share#g" "$s/bin/titan-uninstall.bat"; rm "$s/bin/titan-uninstall.bat.bak"
refuses "titan-uninstall.bat loading another tree's Lua modules" "titan-uninstall.bat refers to Z:/other/share" "$s" windows
wfresh; w=${s##*/}; sed -i.bak "s#Z:\\\\$w\\\\lib\\\\luarocks#Y:\\\\$w\\\\lib\\\\luarocks#" "$s/bin/titan-uninstall.bat"; rm "$s/bin/titan-uninstall.bat.bak"
refuses "titan-uninstall.bat running a script on another drive" "titan-uninstall.bat refers to Y:/$w/lib" "$s" windows
wfresh; rm "$s/bin/titan-uninstall.bat"; cp "$s/bin/titanc.exe" "$s/bin/titan-uninstall"
refuses "a missing titan-uninstall.bat (an extensionless script is not what runs)" "missing Z:/${s##*/}/bin/titan-uninstall.bat" "$s" windows
wfresh; w=${s##*/}; sed -i.bak "s#tree = \"Z:/$w\"#tree = \"Z:/other\"#" "$s/lib/luarocks/rocks-5.5/titan/$version/installer/location.lua"
rm "$s/lib/luarocks/rocks-5.5/titan/$version/installer/location.lua.bak"
refuses "Windows installer state recording another tree" "location.lua refers to Z:/other" "$s" windows
wfresh; LUAROCKS_CONFIG="Z:/other/etc/luarocks/config-5.5.lua" accepts "Windows ambient LUAROCKS_CONFIG scrubbed and rebound to scratch SDK config" "$s" windows
wfresh; rm "$s/etc/luarocks/config-5.5.lua"
refuses "Windows SDK missing etc/luarocks/config-5.5.lua" "missing Z:/${s##*/}/etc/luarocks/config-5.5.lua" "$s" windows
wfresh; printf 'variables = { LUA = "Z:/other/bin/lua.exe" }\n' > "$s/etc/luarocks/config-5.5.lua"
refuses "Windows config-5.5.lua pointing at another tree" "config-5.5.lua refers to Z:/other/bin/lua.exe" "$s" windows

if ((failures)); then
  echo "package-smoke self-test: $failures check(s) failed" >&2
  exit 1
fi
echo "package-smoke self-test: preflight refusals verified; nothing was run or changed"
