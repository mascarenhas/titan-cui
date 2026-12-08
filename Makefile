# Thin wrapper over scripts/build_cui.lua; all build logic lives there.
#
#   make [build]                 vendored CUI + the cui provider (cui.so/cui.a, Windows cui.dll)
#   make lint                    strict lint (provider, tests, examples as outside consumers)
#   make test [TEST_ARGS=...]    build and run every test executable
#   make examples                build the examples, dynamic and (Unix) --static
#   make screenshot              CUI_SCREENSHOT proof for every example
#   make c-test [CUI_ASAN=1]     the C tests of tests/c (waking, the host's event loop; linux:
#                                choosing the backend at run time)
#   make vendor-test             CUI's own suite on the patched sources (needs CMake)
#   make audit-linux             linux: nothing linked needs a window system's library (B8 too)
#   make browser                 the browser provider (titanc --target browser, wasi-sdk 34)
#   make stage-browser           browser cui.a + bindings + licenses into $(DIST)/browser
#   make lint-browser            strict lint of the browser modules
#   make browser-offscreen-test  the provider's offscreen test suites on the browser target, in
#                                Node (every suite but the native-only ones)
#   make browser-test [NATIVE_SHOT=png]  the examples and test apps linked against the browser
#                                provider, run in headless Chromium ($TITAN_CHROME); NATIVE_SHOT
#                                is a native headless hello-cui screenshot for the byte comparison
#   make check-sources gen-check vendored source list / generated files (C model, bindings) up to date
#   make self-test               build script, package-smoke preflight and bindings generator
#                                checks (no SDK needed)
#
# Outputs go to $(BUILD)/<platform>-<profile>/ (or exactly $(OUTPUT) when set),
# so platforms, profiles and concurrent work never share build products. Every
# target that consumes the cui archive or provider brings them up to date with
# the current sources first, and invocations sharing an output directory take
# turns, so `make -j build test examples` is safe. CUI_PLATFORM defaults to linux
# on Linux (Wayland, X11 and headless chosen at run time); tests run on
# CUI_TEST_BACKEND (x11 under Xvfb, wayland under cage, or headless).

LUA ?= lua
TITANC ?= titanc
TITAN_JOBS ?= 4
BUILD ?= build
OUTPUT ?=
CUI_PLATFORM ?=
ROOTS ?=
TEST_ARGS ?=
DIST ?= dist
NATIVE_SHOT ?=
TITAN_NODE ?= node

BUILD_CUI = $(LUA) scripts/build_cui.lua --titanc "$(TITANC)" --jobs $(TITAN_JOBS) \
	$(if $(OUTPUT),--output "$(OUTPUT)",--root "$(BUILD)") \
	$(if $(ROOTS),--roots $(ROOTS))
NATIVE_CUI = $(BUILD_CUI) $(if $(CUI_PLATFORM),--platform $(CUI_PLATFORM))
BROWSER_CUI = $(BUILD_CUI) --target browser

.PHONY: all build libcui lint lint-browser tests test examples screenshot check-sources \
	c-test vendor-test audit-linux browser browser-offscreen-test browser-test stage-browser print-out self-test gen \
	gen-check vendor vendor-verify package-smoke clean clean-browser

all: build

# The provider first, once, in one make run; each target still refreshes what it uses.
lint tests test examples screenshot: build

build libcui lint lint-browser tests examples screenshot check-sources c-test vendor-test audit-linux print-out:
	+$(NATIVE_CUI) $@

test:
	+$(NATIVE_CUI) test $(if $(TEST_ARGS),-- $(TEST_ARGS))

browser:
	+$(BROWSER_CUI) build

stage-browser: browser
	+$(BROWSER_CUI) stage-browser --from "$$($(BROWSER_CUI) print-out)" --to "$(DIST)/browser"

browser-offscreen-test:
	+$(BROWSER_CUI) browser-offscreen-test $(if $(TEST_ARGS),-- $(TEST_ARGS))

browser-test: browser
	+out="$$($(BROWSER_CUI) print-out)" && sh tests/browser/build.sh "$$out/img" provider && \
	"$(TITAN_NODE)" tests/browser/run.mjs --images "$$out/img/www" --shots "$$out/shots" \
	$(if $(NATIVE_SHOT),--native-shot "$(NATIVE_SHOT)")

self-test:
	$(NATIVE_CUI) self-test
	bash .github/scripts/package-smoke-selftest.sh
	$(LUA) tools/gen_bindings_js_selftest.lua

gen:
	python3 tools/abi_dump.py
	$(LUA) tools/gen_cui_bindings.lua
	$(LUA) tools/gen_bindings_js.lua

gen-check:
	python3 tools/abi_dump.py --check
	$(LUA) tools/gen_cui_bindings.lua --check
	$(LUA) tools/gen_bindings_js.lua --check
	$(LUA) tools/api_surface.lua check

# Maintainer-only (git, python3): re-vendor CUI from upstream plus patches/series.
vendor:
	$(LUA) scripts/vendor_cui.lua $(if $(CUI_UPSTREAM),--upstream "$(CUI_UPSTREAM)")

vendor-verify:
	$(LUA) scripts/vendor_cui.lua --verify $(if $(CUI_UPSTREAM),--upstream "$(CUI_UPSTREAM)")

# Needs TITAN_PREFIX: a dedicated, genuinely installed scratch SDK (see the script).
package-smoke:
	.github/scripts/package-smoke.sh

# Remove only the selected output directory (never other platforms, profiles or roots).
clean:
	rm -rf "$$($(NATIVE_CUI) print-out)"

clean-browser:
	rm -rf "$$($(BROWSER_CUI) print-out)" "$(DIST)/browser"
