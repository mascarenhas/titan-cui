#!/bin/sh
# Builds the browser images the browser tests run (test-only helper).
#
#   tests/browser/build.sh OUT [provider|source]
#
# provider (default): link the examples and test apps against the built
#   browser provider OUT/../provider/cui.a, exactly as an outside consumer of
#   the titan-cui-browser rock does (TITAN_PATH_0_6).
# source: compile the provider modules into each image from src/ and link
#   OUT/../libcui-browser.a (for SDKs whose browser library mode cannot link
#   a provider that imports the standard library).
#
# Images go to OUT/www/<name>.mjs; OUT/web/ is examples/web/index.html staged
# with the todo-cui image and the bindings modules (BINDINGS, default
# gen/browser). Needs titanc 0.6.5 with the browser SDK on
# PATH and WASI_SDK_PATH; the build profile is the browser SDK's own.
set -eu
out=${1:?usage: tests/browser/build.sh OUT [provider|source]}
mode=${2:-provider}
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$(mkdir -p "$out" && cd "$out" && pwd)
sdk=$(titanc --print-root)
: "${TITAN_BUILD_PROFILE:=$(tr -d '[:space:]' < "$sdk/lib/titan-browser/0.6/build-profile")}"
export TITAN_BUILD_PROFILE
build=$(dirname "$out")
mkdir -p "$out/www"

image() { # name tree main
  name=$1; tree=$2; shift 2
  if [ "$mode" = source ]; then
    titanc -q --incremental -T browser --tree "$root/src;$tree" -I "$root/vendor/cui/include" -I "$root/src" \
      -o "$out/obj-$name" --exe "$out/www/$name.mjs" "$@" -X "$build/libcui-browser.a"
  else
    TITAN_PATH_0_6="$build/provider" titanc -q --incremental -T browser --tree "$tree" \
      -o "$out/obj-$name" --exe "$out/www/$name.mjs" "$@"
  fi
  echo "image: $out/www/$name.mjs"
}

image hello-cui "$root/examples/hello-cui" main
image todo-cui "$root/examples/todo-cui" main
image bw-probe "$root/tests/browser/apps" probe
image bw-hud "$root/tests/browser/apps" hud
image bw-todo-query "$root/tests/browser/apps;$root/examples/todo-cui" todo_query
for f in "$root"/tests/browser/apps/gl_*.titan; do
  [ -e "$f" ] || continue
  n=$(basename "$f" .titan)
  image "bw-$n" "$root/tests/browser/apps" "$n"
done

# examples/web as a host would deploy it.
bindings=${BINDINGS:-$root/gen/browser}
rm -rf "$out/web"
mkdir -p "$out/web/cui"
cp "$root/examples/web/index.html" "$out/web/"
for f in mjs wasm wasm.trace wasm.map worker.mjs sqlite3.wasm; do cp "$out/www/todo-cui.$f" "$out/web/"; done
cp "$bindings/cui.bindings.mjs" "$bindings/cui-panel.bindings.mjs" "$bindings/cui-webgl.bindings.mjs" "$out/web/cui/"
echo "web: $out/web/index.html"
