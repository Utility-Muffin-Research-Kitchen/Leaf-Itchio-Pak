SHELL := /bin/bash

APP_VERSION ?= 0.2.0
MIN_JAWAKA_VERSION ?= 0.5.5
GIT_COMMIT ?= $(shell git rev-parse --short=12 HEAD 2>/dev/null || printf unknown)
SOURCE_DATE_EPOCH ?= $(shell git log -1 --format=%ct 2>/dev/null || printf 0)
WORKSPACE_ROOT ?= $(abspath ..)
CATASTROPHE_DIR ?= $(WORKSPACE_ROOT)/Catastrophe
XYLEM_CATASTROPHE_REF := ecc90d27c0e1552dbb08b477fbbb658441b4e21f
XYLEM_CAT_FETCHED := $(CURDIR)/build/deps/Catastrophe
XYLEM_CATASTROPHE_DIR ?= $(XYLEM_CAT_FETCHED)
XYLEM_CATASTROPHE_DIR := $(abspath $(XYLEM_CATASTROPHE_DIR))
ifeq ($(XYLEM_CATASTROPHE_DIR),$(XYLEM_CAT_FETCHED))
XYLEM_CAT_READY := $(XYLEM_CAT_FETCHED)/.leaf-ref-$(XYLEM_CATASTROPHE_REF)
else
XYLEM_CAT_READY := $(XYLEM_CATASTROPHE_DIR)/include/catastrophe.h
endif
MLP1_TOOLCHAIN_IMAGE ?= ghcr.io/utility-muffin-research-kitchen/mlp1-toolchain:local
XYLEM_IMAGE ?= ghcr.io/utility-muffin-research-kitchen/xylem-toolchain@sha256:060271ce8aa5d90043ed1b753da5c76e459d2fbd28628a4bfa96e0ae7eff40e7
GO_IMAGE ?= docker.io/library/golang:1.27.1-bookworm
MLP1_BUILD_IMAGE ?= leaf-itchio-pak-mlp1-go1.27.1
XYLEM_BUILD_IMAGE ?= leaf-itchio-pak-xylem-go1.27.1

export APP_VERSION MIN_JAWAKA_VERSION GIT_COMMIT SOURCE_DATE_EPOCH
export WORKSPACE_ROOT CATASTROPHE_DIR XYLEM_CATASTROPHE_DIR MLP1_TOOLCHAIN_IMAGE XYLEM_IMAGE GO_IMAGE MLP1_BUILD_IMAGE XYLEM_BUILD_IMAGE

# internal/catui's cgo include path assumes a sibling Catastrophe checkout.
# Put CATASTROPHE_DIR's headers first so worktrees and other layouts build.
CATASTROPHE_CGO = CGO_CFLAGS="$${CGO_CFLAGS:-} -I$(CATASTROPHE_DIR)/include"

.DEFAULT_GOAL := native
.PHONY: test test-race test-native cat-only-audit public-assets-check pakrat-metadata-check native mac run-mac run-cat-fixtures cat-fixture-snapshots cat-main-list-snapshots cat-input-snapshots mlp1 mlp1-xylem rgdsplus-xylem package-platform package-mlp1 package-mlp1-xylem package-rgdsplus-xylem dist-pakrat package-smoke package-smoke-xylem package-smoke-all clean check-catastrophe check-sdl

test: check-catastrophe cat-only-audit public-assets-check pakrat-metadata-check
	$(CATASTROPHE_CGO) go test -count=1 -tags headless ./...

test-race: check-catastrophe cat-only-audit public-assets-check pakrat-metadata-check
	$(CATASTROPHE_CGO) go test -count=1 -race -tags headless ./...

# Untagged suite: the Catastrophe download flows and workers build only without
# the headless tag, so test-race alone does not cover them.
test-native: check-catastrophe check-sdl
	$(CATASTROPHE_CGO) go test -count=1 -race ./...

cat-only-audit:
	./scripts/cat-only-audit.sh

public-assets-check:
	./scripts/public-assets-check.py

pakrat-metadata-check:
	./scripts/pakrat-metadata-check.py
	./scripts/pakrat-metadata-check-test.py

check-catastrophe:
	@test -f "$(CATASTROPHE_DIR)/include/catastrophe.h" || { \
		echo "Catastrophe not found at $(CATASTROPHE_DIR) (set CATASTROPHE_DIR to its checkout)." >&2; \
		exit 1; \
	}

check-sdl:
	@pkg-config --exists sdl2 SDL2_image SDL2_ttf 2>/dev/null || { \
		echo "SDL2 dependencies not found. On macOS: brew install pkg-config sdl2 sdl2_image sdl2_ttf" >&2; \
		exit 1; \
	}

native: check-catastrophe check-sdl cat-only-audit
	./scripts/build.sh native

mac: check-catastrophe check-sdl cat-only-audit
	@case "$$(uname -s)" in Darwin) ;; *) echo "make mac requires macOS" >&2; exit 1 ;; esac
	./scripts/build.sh mac

run-mac: mac
	@mkdir -p "$(CURDIR)/build/mac/sdcard"
	ITCHIO_RES_DIR="$(CURDIR)/assets" \
		PLATFORM=mlp1 \
		SDCARD_PATH="$(CURDIR)/build/mac/sdcard" \
		SDCARD_PATHS="$(CURDIR)/build/mac/sdcard" \
		UMRK_PLATFORM_PATH="$(WORKSPACE_ROOT)/miniloong-launcher-switcher/device/mlp1" \
		USERDATA_PATH="$(CURDIR)/build/mac/userdata" \
		LOGS_PATH="$(CURDIR)/build/mac/logs" \
		"$(CURDIR)/build/mac/bin/itchio-pak"

run-cat-fixtures: mac
	CAT_ENV=DEV \
		CAT_WINDOW_WIDTH=960 CAT_WINDOW_HEIGHT=720 \
		CAT_FONT_PATH="$(CATASTROPHE_DIR)/res/font.ttf" \
		CAT_STATUS_ASSETS_DIR="$(CATASTROPHE_DIR)/res/assets" \
		ITCHIO_RES_DIR="$(CURDIR)/assets" \
		LOGS_PATH="$(CURDIR)/build/cat-fixtures/logs" \
		"$(CURDIR)/build/mac/bin/itchio-pak" --cat-fixtures

cat-fixture-snapshots: mac
	./scripts/cat-fixtures-smoke.sh

cat-main-list-snapshots: mac
	./scripts/cat-main-list-smoke.sh

cat-input-snapshots: mac
	./scripts/cat-input-smoke.sh

ifeq ($(XYLEM_CATASTROPHE_DIR),$(XYLEM_CAT_FETCHED))
$(XYLEM_CAT_READY):
	rm -rf "$(XYLEM_CAT_FETCHED)"
	@mkdir -p "$(XYLEM_CAT_FETCHED)"
	git -C "$(XYLEM_CAT_FETCHED)" init --quiet
	git -C "$(XYLEM_CAT_FETCHED)" fetch --quiet --depth=1 https://github.com/Utility-Muffin-Research-Kitchen/Catastrophe.git $(XYLEM_CATASTROPHE_REF)
	git -C "$(XYLEM_CAT_FETCHED)" checkout --quiet --detach FETCH_HEAD
	@touch "$@"
else
$(XYLEM_CAT_READY):
	@echo "Catastrophe not found at $(XYLEM_CATASTROPHE_DIR) (set XYLEM_CATASTROPHE_DIR to its checkout)." >&2; exit 1
endif

mlp1: check-catastrophe cat-only-audit
	./scripts/build.sh mlp1

mlp1-xylem: $(XYLEM_CAT_READY) cat-only-audit
	./scripts/build.sh mlp1-xylem

rgdsplus-xylem: $(XYLEM_CAT_READY) cat-only-audit
	./scripts/build.sh rgdsplus-xylem

package-platform:
	@test -n "$(PLATFORM)" || { echo "usage: make package-platform PLATFORM=mlp1|mlp1-xylem|rgdsplus-xylem" >&2; exit 1; }
	@case "$(PLATFORM)" in \
		mlp1) $(MAKE) package-mlp1 ;; \
		mlp1-xylem) $(MAKE) package-mlp1-xylem ;; \
		rgdsplus-xylem) $(MAKE) package-rgdsplus-xylem ;; \
		*) echo "unsupported Leaf-Itchio-Pak platform: $(PLATFORM)" >&2; exit 1 ;; \
	esac

package-mlp1: mlp1
	./scripts/package.sh

package-mlp1-xylem: mlp1-xylem
	./scripts/package.sh mlp1-xylem

package-rgdsplus-xylem: rgdsplus-xylem
	./scripts/package.sh rgdsplus-xylem

dist-pakrat: package-mlp1 package-mlp1-xylem package-rgdsplus-xylem
	@mkdir -p dist
	@cp build/mlp1/Itch-io.mlp1.pak.zip dist/Itch-io.mlp1.pak.zip
	@(cd dist && if command -v sha256sum >/dev/null 2>&1; then \
		sha256sum Itch-io.mlp1.pak.zip Itch-io.mlp1-xylem.pak.zip Itch-io.rgdsplus-xylem.pak.zip; \
	else \
		shasum -a 256 Itch-io.mlp1.pak.zip Itch-io.mlp1-xylem.pak.zip Itch-io.rgdsplus-xylem.pak.zip; \
	fi) | tee dist/SHA256SUMS

package-smoke: package-mlp1
	./scripts/package-smoke.py \
		--package build/mlp1/package/Itch-io.pak \
		--archive build/mlp1/Itch-io.mlp1.pak.zip \
		--version "$(APP_VERSION)" \
		--min-jawaka-version "$(MIN_JAWAKA_VERSION)" \
		--toolchain-image "$(MLP1_TOOLCHAIN_IMAGE)"
	./scripts/launch-smoke.sh build/mlp1/package/Itch-io.pak/launch.sh

package-smoke-xylem: package-mlp1-xylem package-rgdsplus-xylem
	./scripts/package-smoke.py \
		--package build/mlp1-xylem/package/Itch-io.pak \
		--archive dist/Itch-io.mlp1-xylem.pak.zip \
		--version "$(APP_VERSION)" \
		--min-jawaka-version "$(MIN_JAWAKA_VERSION)" \
		--toolchain-image "$(XYLEM_IMAGE)" \
		--platform mlp1-xylem
	./scripts/launch-smoke.sh build/mlp1-xylem/package/Itch-io.pak/launch.sh mlp1-xylem
	./scripts/package-smoke.py \
		--package build/rgdsplus-xylem/package/Itch-io.pak \
		--archive dist/Itch-io.rgdsplus-xylem.pak.zip \
		--version "$(APP_VERSION)" \
		--min-jawaka-version "$(MIN_JAWAKA_VERSION)" \
		--toolchain-image "$(XYLEM_IMAGE)" \
		--platform rgdsplus-xylem
	./scripts/launch-smoke.sh build/rgdsplus-xylem/package/Itch-io.pak/launch.sh rgdsplus-xylem

package-smoke-all: package-smoke package-smoke-xylem

clean:
	rm -rf build dist
