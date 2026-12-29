SHELL := /bin/sh

# Toolchain overrides are intentional: CI and local research checkouts can use
# different pinned installations without changing the project files.
BLOOD ?= blood
BLOOD_CC ?= clang
BLOOD_WASM_LD ?= wasm-ld

# Keep compiler state outside the checkout.  BLOOD_DB and BLOOD_PKG_CACHE can
# be supplied by callers that need a more specific cache location.
BLOOD_DB ?= $(if $(XDG_CACHE_HOME),$(XDG_CACHE_HOME)/blood/radyard,$(HOME)/.cache/blood/radyard)
BLOOD_PKG_CACHE ?= $(if $(XDG_CACHE_HOME),$(XDG_CACHE_HOME)/blood/pkgs,$(HOME)/.cache/blood/pkgs)

# The verify gate is offline and never asks Blood to download a toolchain.
BLOOD_OFFLINE ?= 1
BLOOD_TOOLCHAIN_AUTO ?= 0
export BLOOD BLOOD_CC BLOOD_WASM_LD BLOOD_DB BLOOD_PKG_CACHE BLOOD_OFFLINE BLOOD_TOOLCHAIN_AUTO

BLOOD_GLOBAL := --db "$(BLOOD_DB)"
ARCHITECTURE_ENTRY := tools/architecture_check/src/main.blood

.PHONY: verify check-tools architecture-check blood-check blood-test packaging-check package-audit installer-test browser-test

verify: check-tools architecture-check blood-check blood-test packaging-check

check-tools:
	@command -v "$(BLOOD)" >/dev/null 2>&1 || { \
		echo "error: Blood compiler not found: $(BLOOD) (set BLOOD to its absolute path)" >&2; exit 1; \
	}
	@command -v "$(BLOOD_CC)" >/dev/null 2>&1 || { \
		echo "error: Clang not found: $(BLOOD_CC) (set BLOOD_CC to a Clang 16+ executable)" >&2; exit 1; \
	}
	@command -v "$(BLOOD_WASM_LD)" >/dev/null 2>&1 || { \
		echo "error: wasm-ld not found: $(BLOOD_WASM_LD) (set BLOOD_WASM_LD to its absolute path)" >&2; exit 1; \
	}

architecture-check:
	@echo "==> architecture check (offline)"
	$(BLOOD) $(BLOOD_GLOBAL) run --offline "$(ARCHITECTURE_ENTRY)" -- "$(CURDIR)"

blood-check:
	@if [ -f workspace.blood ]; then \
		echo "==> blood check (offline)"; \
		$(BLOOD) $(BLOOD_GLOBAL) check --offline; \
	else \
		echo "SKIP blood check: workspace.blood is not present yet"; \
	fi

blood-test:
	@if [ -f workspace.blood ]; then \
		echo "==> blood test (offline)"; \
		$(BLOOD) $(BLOOD_GLOBAL) test --offline; \
	else \
		echo "SKIP blood test: workspace.blood is not present yet"; \
	fi

# These checks use only shell and binutils; they do not add a target runtime
# dependency. package-audit is run after binaries have been built.
packaging-check:
	@bash .github/scripts/check-production-assets.sh

package-audit:
	@if [ -z "$(RUNTIME_BINARIES)" ]; then \
		echo "error: set RUNTIME_BINARIES to the built executable paths" >&2; exit 2; \
	fi
	@bash .github/scripts/audit-runtime.sh $(RUNTIME_BINARIES)

installer-test:
	@bash .github/scripts/test-installer.sh

# Browser tests are deliberately separate from verify: Node/npm and a real
# browser are development/CI tools, not target runtime requirements.
browser-test:
	@command -v node >/dev/null 2>&1 || { echo "error: Node is required only for browser-test" >&2; exit 1; }
	@command -v npm >/dev/null 2>&1 || { echo "error: npm is required only for browser-test" >&2; exit 1; }
	@npm ci --prefix .github/browser
	@npm --prefix .github/browser test
