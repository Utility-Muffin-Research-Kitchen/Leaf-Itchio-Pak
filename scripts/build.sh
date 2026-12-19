#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
cd "$REPO_DIR"

APP_VERSION=${APP_VERSION:-0.2.0}
GIT_COMMIT=${GIT_COMMIT:-$(git rev-parse --short=12 HEAD 2>/dev/null || printf unknown)}
SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct 2>/dev/null || printf 0)}
WORKSPACE_ROOT=${WORKSPACE_ROOT:-$(CDPATH= cd -- "$REPO_DIR/.." && pwd)}
CATASTROPHE_DIR=${CATASTROPHE_DIR:-$WORKSPACE_ROOT/Catastrophe}
XYLEM_CATASTROPHE_DIR=${XYLEM_CATASTROPHE_DIR:-$REPO_DIR/build/deps/Catastrophe}
MLP1_TOOLCHAIN_IMAGE=${MLP1_TOOLCHAIN_IMAGE:-ghcr.io/utility-muffin-research-kitchen/mlp1-toolchain:local}
XYLEM_IMAGE=${XYLEM_IMAGE:-ghcr.io/utility-muffin-research-kitchen/xylem-toolchain@sha256:060271ce8aa5d90043ed1b753da5c76e459d2fbd28628a4bfa96e0ae7eff40e7}
GO_IMAGE=${GO_IMAGE:-docker.io/library/golang:1.27.1-bookworm}
MLP1_BUILD_IMAGE=${MLP1_BUILD_IMAGE:-leaf-itchio-pak-mlp1-go1.27.1}
XYLEM_BUILD_IMAGE=${XYLEM_BUILD_IMAGE:-leaf-itchio-pak-xylem-go1.27.1}

ldflags() {
    printf '%s' "-s -w -buildid= -X main.version=$APP_VERSION -X main.gitCommit=$GIT_COMMIT -X github.com/Utility-Muffin-Research-Kitchen/Leaf-Itchio-Pak/internal/ui.appVersion=$APP_VERSION"
}

build_host() {
    output=$1
    mkdir -p "$(dirname -- "$output")"
    test -f "$CATASTROPHE_DIR/include/catastrophe.h" || { echo "missing Catastrophe: $CATASTROPHE_DIR" >&2; exit 1; }
    CGO_ENABLED=1 CGO_CFLAGS="${CGO_CFLAGS:-} -I$CATASTROPHE_DIR/include" go build \
        -trimpath \
        -buildvcs=false \
        -ldflags "$(ldflags)" \
        -o "$output" \
        ./cmd/itchio-pak
    printf 'Built %s (%s, %s)\n' "$output" "$APP_VERSION" "$GIT_COMMIT"
}

detect_runtime() {
    case ${CONTAINER_RUNTIME:-} in
        docker|podman) printf '%s\n' "$CONTAINER_RUNTIME" ;;
        '')
            if command -v docker >/dev/null 2>&1; then printf 'docker\n'
            elif command -v podman >/dev/null 2>&1; then printf 'podman\n'
            else printf '\n'
            fi
            ;;
        *) echo "unsupported CONTAINER_RUNTIME: $CONTAINER_RUNTIME" >&2; exit 2 ;;
    esac
}

build_target_container() {
    target=$1
    case "$target" in
        mlp1)
            board_define=-DPLATFORM_MLP1
            go_tags=netgo
            rebuild_flag=-a
            default_gocache=/go-cache/build
            ;;
        mlp1-xylem)
            board_define=-DPLATFORM_MLP1
            go_tags="netgo xylem"
            rebuild_flag=
            default_gocache=/go-cache/xylem-build
            ;;
        rgdsplus-xylem)
            board_define=-DPLATFORM_RGDSPLUS
            go_tags="netgo xylem"
            rebuild_flag=
            default_gocache=/go-cache/xylem-build
            ;;
        *)
            echo "unsupported container build target: $target" >&2
            exit 2
            ;;
    esac

    toolchain_dir=${TOOLCHAIN_DIR:-/opt/mlp1-toolchain}
    flags_env=$toolchain_dir/umrk/mlp1-build-flags.env
    test -f "$flags_env" || { echo "missing build flag contract: $flags_env" >&2; exit 1; }
    # shellcheck disable=SC1090
    . "$flags_env"

    export CGO_ENABLED=1 GOOS=linux GOARCH=arm64 GOTOOLCHAIN=local
    export CC=${CC:-aarch64-buildroot-linux-gnu-gcc}
    export CXX=${CXX:-aarch64-buildroot-linux-gnu-g++}
    export PKG_CONFIG_SYSROOT_DIR=${PKG_CONFIG_SYSROOT_DIR:-$SYSROOT}
    export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
    export CGO_CFLAGS="$UMRK_MLP1_PROFILE_CFLAGS $board_define -I$CATASTROPHE_DIR/include"
    export CGO_CXXFLAGS="$UMRK_MLP1_PROFILE_CXXFLAGS"
    export CGO_LDFLAGS="$UMRK_MLP1_PROFILE_LDFLAGS"
    export GOCACHE=${GOCACHE:-$default_gocache}
    export GOMODCACHE=${GOMODCACHE:-/go-cache/mod}

    out_dir="build/$target/bin"
    out_bin="$out_dir/itchio-pak"
    mkdir -p "$out_dir" "$GOCACHE" "$GOMODCACHE"
    # shellcheck disable=SC2086
    go build \
        $rebuild_flag \
        -tags "$go_tags" \
        -trimpath \
        -buildvcs=false \
        -ldflags "$(ldflags)" \
        -o "$out_bin" \
        ./cmd/itchio-pak
    "$READELF" -l "$out_bin" | grep -q '/lib/ld-linux-aarch64.so.1'
    printf 'Built %s (%s, %s)\n' "$out_bin" "$APP_VERSION" "$GIT_COMMIT"
}

run_container_build() {
    target=$1
    toolchain_image=$2
    build_image=$3
    cat_dir=$4
    runtime=$(detect_runtime)
    test -n "$runtime" || { echo "docker or podman is required for make $target" >&2; exit 1; }
    test -f "$cat_dir/include/catastrophe.h" || { echo "missing Catastrophe: $cat_dir" >&2; exit 1; }
    mkdir -p .go_cache/build-cache .go_cache/mod-cache
    "$runtime" build \
        --build-arg "TOOLCHAIN_IMAGE=$toolchain_image" \
        --build-arg "GO_IMAGE=$GO_IMAGE" \
        -t "$build_image" \
        -f docker/Dockerfile.mlp1 .
    # Mount this checkout and Catastrophe at fixed container paths, so the build
    # works from a checkout with any directory name and the build paths stay the
    # same for every checkout.
    "$runtime" run --rm \
        --user "$(id -u):$(id -g)" \
        -v "$REPO_DIR:/workspace/Leaf-Itchio-Pak" \
        -v "$cat_dir:/workspace/Catastrophe:ro" \
        -v "$REPO_DIR/.go_cache:/go-cache" \
        -w /workspace/Leaf-Itchio-Pak \
        -e "APP_VERSION=$APP_VERSION" \
        -e "GIT_COMMIT=$GIT_COMMIT" \
        -e "SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH" \
        -e CATASTROPHE_DIR=/workspace/Catastrophe \
        "$build_image" \
        bash -c 'exec ./scripts/build.sh "$1"' _ "$target-container"
}

case ${1:-} in
    native)
        build_host build/native/bin/itchio-pak
        ;;
    mac)
        test "$(uname -s)" = Darwin || { echo "mac target requires macOS" >&2; exit 1; }
        build_host build/mac/bin/itchio-pak
        ;;
    mlp1)
        run_container_build mlp1 "$MLP1_TOOLCHAIN_IMAGE" "$MLP1_BUILD_IMAGE" "$CATASTROPHE_DIR"
        ;;
    mlp1-xylem)
        run_container_build mlp1-xylem "$XYLEM_IMAGE" "$XYLEM_BUILD_IMAGE" "$XYLEM_CATASTROPHE_DIR"
        ;;
    rgdsplus-xylem)
        run_container_build rgdsplus-xylem "$XYLEM_IMAGE" "$XYLEM_BUILD_IMAGE" "$XYLEM_CATASTROPHE_DIR"
        ;;
    mlp1-container)
        build_target_container mlp1
        ;;
    mlp1-xylem-container)
        build_target_container mlp1-xylem
        ;;
    rgdsplus-xylem-container)
        build_target_container rgdsplus-xylem
        ;;
    *)
        echo "usage: $0 native|mac|mlp1|mlp1-xylem|rgdsplus-xylem" >&2
        exit 2
        ;;
esac
