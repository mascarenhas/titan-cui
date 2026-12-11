# Thin wrapper over scripts/build_cui.lua; all build logic lives there.
#
#   make [build]                 vendored CUI + the cui provider (cui.so/cui.a, Windows cui.dll)
#   make lint                    strict lint (provider, tests, examples as outside consumers)
#   make test [TEST_ARGS=...]    build and run every test executable
#   make examples [STATIC=1] [EXAMPLE=name]  build the example programs (main, <p>_main), dynamic;
#                                STATIC=1 (Unix) adds the --static programs; EXAMPLE picks one
#   make screenshot [STATIC=1] [EXAMPLE=name]  CUI_SCREENSHOT proof for the examples (--snapshot);
#                                STATIC=1: of the --static programs, into <out>/shots/static/
#   make site-shots              screenshot, then site/public/shots/<example>.webp (lossless WebP, <= 2 MB)
#   make c-test [CUI_ASAN=1]     the C tests of tests/c (waking, the host's event loop; linux:
#                                choosing the backend at run time)
#   make vendor-test             CUI's own suite on the patched sources (needs CMake)
#   make audit-linux             linux: nothing linked needs a window system's library (the
#                                provider, hello-cui dynamic and --static; B8 too)
#   make browser                 the browser provider (titanc --target browser, wasi-sdk 34)
#   make stage-browser           browser cui.a + bindings + licenses into $(DIST)/browser
#   make lint-browser            strict lint of the browser modules, then of every example against
#                                the browser provider
#   make browser-examples        every example as a deployed page: <browser out>/www/<example>/
#   make browser-offscreen-test  the provider's offscreen test suites on the browser target, in
#                                Node (every suite but the native-only ones)
#   make browser-test [NATIVE_SHOT=png] [CASES="ID ..."]  the example pages and test apps linked
#                                against the browser provider, run in headless Chromium
#                                ($TITAN_CHROME); NATIVE_SHOT is a native headless hello-cui
#                                screenshot for the byte comparison; CASES selects cases by id
#   make check-sources gen-check vendored source list / generated files (C model, bindings, API
#                                compatibility, reference coverage) up to date, and the doc-check
#                                self-test (with the TITANC SDK)
#   make doc-coverage            every hand-written public declaration has its doc/reference heading
#   make api-contract            the high-level modules as outside consumers see them: plain Titan
#                                (no foreign code, ffi or source imports, by the SDK's parser), and
#                                tests/contract fixtures linted against the native and browser
#                                providers (after build, browser); first the tool's own self-test
#   make doc-check               every titan code block in the docs and the skill type-checks
#   make size-report [RECORD=1]  provider and example sizes against tools/size_budget.lua (after
#                                build and examples; missing baselines fail, RECORD=1 writes them);
#                                size-report-browser: the browser provider's cui.a (production: the
#                                release's gzip -9 budget, 12,062,233 bytes for 0.3.1, under the 12
#                                MiB ceiling) and every example program's .wasm (after browser-examples)
#   make self-test               build script, package-smoke preflight, JavaScript bindings and
#                                component generator (golden) checks (no SDK needed)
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
CASES ?=
STATIC ?=
EXAMPLE ?=

BUILD_CUI = $(LUA) scripts/build_cui.lua --titanc "$(TITANC)" --jobs $(TITAN_JOBS) \
	$(if $(OUTPUT),--output "$(OUTPUT)",--root "$(BUILD)") \
	$(if $(ROOTS),--roots $(ROOTS))
NATIVE_CUI = $(BUILD_CUI) $(if $(CUI_PLATFORM),--platform $(CUI_PLATFORM))
BROWSER_CUI = $(BUILD_CUI) --target browser

.PHONY: all build libcui lint lint-browser tests test examples screenshot site-shots check-sources \
	c-test vendor-test audit-linux browser browser-examples browser-offscreen-test browser-test stage-browser \
	print-out self-test gen gen-check doc-coverage api-contract doc-check size-report size-report-browser vendor vendor-verify \
	package-smoke clean clean-browser

all: build

# The provider first, once, in one make run; each target still refreshes what it uses.
lint tests test examples screenshot site-shots: build

build libcui lint tests check-sources c-test vendor-test audit-linux print-out:
	+$(NATIVE_CUI) $@

examples screenshot site-shots:
	+$(NATIVE_CUI) $@ $(if $(STATIC),--static) $(if $(EXAMPLE),--example $(EXAMPLE))

test:
	+$(NATIVE_CUI) test $(if $(TEST_ARGS),-- $(TEST_ARGS))

size-report:
	+$(NATIVE_CUI) size-report $(if $(RECORD),--record)

size-report-browser:
	+$(BROWSER_CUI) size-report $(if $(RECORD),--record)

browser:
	+$(BROWSER_CUI) build

lint-browser browser-examples:
	+$(BROWSER_CUI) $@

stage-browser: browser
	+$(BROWSER_CUI) stage-browser --from "$$($(BROWSER_CUI) print-out)" --to "$(DIST)/browser"

browser-offscreen-test:
	+$(BROWSER_CUI) browser-offscreen-test $(if $(TEST_ARGS),-- $(TEST_ARGS))

browser-test: browser-examples
	+out="$$($(BROWSER_CUI) print-out)" && sh tests/browser/build.sh "$$out/img" provider && \
	"$(TITAN_NODE)" tests/browser/run.mjs --images "$$out/img/www" --web-root "$$out/www" --shots "$$out/shots" \
	$(if $(NATIVE_SHOT),--native-shot "$(NATIVE_SHOT)") $(foreach c,$(CASES),--case "$(c)")

self-test:
	$(NATIVE_CUI) self-test
	bash .github/scripts/package-smoke-selftest.sh
	$(LUA) tools/gen_bindings_js_selftest.lua
	$(LUA) tools/gen_cui_bindings_selftest.lua

gen:
	python3 tools/abi_dump.py
	$(LUA) tools/gen_cui_bindings.lua
	$(LUA) tools/gen_bindings_js.lua

gen-check: doc-coverage
	python3 tools/abi_dump.py --check
	$(LUA) tools/gen_cui_bindings.lua --check
	$(LUA) tools/gen_bindings_js.lua --check
	$(LUA) tools/api_surface.lua --titanc "$(TITANC)" check
	$(LUA) scripts/doc_snippets_selftest.lua --titanc "$(TITANC)"

doc-coverage:
	$(LUA) tools/api_surface.lua --titanc "$(TITANC)" doc-coverage

api-contract: build browser
	$(LUA) tools/api_contract_selftest.lua --titanc "$(TITANC)"
	$(LUA) tools/api_contract.lua --titanc "$(TITANC)" --native "$$($(NATIVE_CUI) print-out)" \
		--browser "$$($(BROWSER_CUI) print-out)/provider"

# Native blocks against the native provider, browser blocks against the browser one.
doc-check: build browser
	+$(LUA) scripts/doc_snippets.lua --titanc "$(TITANC)" --native "$$($(NATIVE_CUI) print-out)" \
	--browser "$$($(BROWSER_CUI) print-out)/provider"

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
