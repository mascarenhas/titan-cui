# Thin wrapper over scripts/build_cui.lua; all build logic lives there.
#
#   make [build]                 vendored CUI + the cui provider (cui.so/cui.a, Windows cui.dll)
#   make lint                    strict lint (provider, tests, examples as outside consumers)
#   make test [TEST_ARGS=...]    build and run every test executable
#   make examples                build the examples, dynamic and (Unix) --static
#   make screenshot              CUI_SCREENSHOT proof for every example
#   make check-sources gen-check vendored source list / generated bindings up to date
#
# Outputs go to $(BUILD)/<platform>-<profile>/ (or exactly $(OUTPUT) when set),
# so platforms, profiles and concurrent work never share build products.

LUA ?= lua
TITANC ?= titanc
TITAN_JOBS ?= 4
BUILD ?= build
OUTPUT ?=
CUI_PLATFORM ?=
ROOTS ?=
TEST_ARGS ?=

BUILD_CUI = $(LUA) scripts/build_cui.lua --titanc "$(TITANC)" --jobs $(TITAN_JOBS) \
	$(if $(OUTPUT),--output "$(OUTPUT)",--root "$(BUILD)") \
	$(if $(CUI_PLATFORM),--platform $(CUI_PLATFORM)) \
	$(if $(ROOTS),--roots $(ROOTS))

.PHONY: all build libcui lint lint-browser tests test examples screenshot check-sources \
	print-static-libs print-out gen gen-check vendor vendor-verify package-smoke clean

all: build

build libcui lint lint-browser tests examples screenshot check-sources print-static-libs print-out:
	+$(BUILD_CUI) $@

test:
	+$(BUILD_CUI) test $(if $(TEST_ARGS),-- $(TEST_ARGS))

gen:
	$(LUA) tools/gen_cui_bindings.lua

gen-check:
	$(LUA) tools/gen_cui_bindings.lua --check

# Maintainer-only (git, python3): re-vendor CUI from upstream plus patches/series.
vendor:
	$(LUA) scripts/vendor_cui.lua $(if $(CUI_UPSTREAM),--upstream "$(CUI_UPSTREAM)")

vendor-verify:
	$(LUA) scripts/vendor_cui.lua --verify $(if $(CUI_UPSTREAM),--upstream "$(CUI_UPSTREAM)")

# Needs TITAN_PREFIX: a dedicated, genuinely installed scratch SDK (see the script).
package-smoke:
	.github/scripts/package-smoke.sh

# Removes only the selected output directory (never other platforms, profiles or roots).
clean:
	rm -rf "$$($(BUILD_CUI) print-out)"
