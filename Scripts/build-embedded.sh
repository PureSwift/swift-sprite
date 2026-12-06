#!/bin/bash
# Builds the modules that support Embedded Swift, each against the ones before it, and lists the
# outside symbols each target needs. The targets: Linux on this machine's architecture (the
# toolchain has Embedded's hosted standard library only for its own), armv7 and x86_64 bare
# metal, and wasm32, which AppRuntime's guests are built for. With SpriteGraph, it also builds
# Scripts/EmbeddedClient, a module subclassing every node class, as an app would.
#
#   Scripts/build-embedded.sh [module ...]
#
# Needs a Swift toolchain with the Embedded standard library, such as the swift:6.4 image:
#
#   docker run --rm -v "$PWD:/src" -w /src swift:6.4.2 Scripts/build-embedded.sh

set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
modules=("$@")
if [ ${#modules[@]} -eq 0 ]; then
    modules=(SpriteMath SpriteCore SpriteGLSL Physics2D SpritePhysics SpriteGraph)
fi
targets=(${EMBEDDED_TARGETS:-$(uname -m)-unknown-linux-gnu armv7-none-none-eabi x86_64-unknown-none-elf wasm32-unknown-none-wasm})
build="${EMBEDDED_BUILD_DIR:-$root/.build/embedded}"

status=0
for target in "${targets[@]}"; do
    out="$build/$target"
    mkdir -p "$out"
    for module in "${modules[@]}"; do
        sources=()
        while IFS= read -r -d '' file; do sources+=("$file"); done \
            < <(find "$root/Sources/$module" -name '*.swift' -print0 | sort -z)
        if ! swiftc -enable-experimental-feature Embedded -wmo -parse-as-library -Osize -swift-version 6 \
            -target "$target" -I "$out" \
            -module-name "$module" -package-name SwiftSprite \
            -emit-module -emit-module-path "$out/$module.swiftmodule" \
            -c -o "$out/$module.o" "${sources[@]}"; then
            echo "error: $module doesn't build as Embedded Swift for $target" >&2
            status=1
            continue 2
        fi
    done
    if [[ " ${modules[*]} " == *" SpriteGraph "* ]] && ! swiftc -enable-experimental-feature Embedded -wmo \
        -parse-as-library -Osize -swift-version 6 -target "$target" -I "$out" -module-name EmbeddedClient \
        -c -o "$out/EmbeddedClient.o" "$root/Scripts/EmbeddedClient/Client.swift"; then
        echo "error: a module subclassing SpriteGraph's nodes doesn't build as Embedded Swift for $target" >&2
        status=1
        continue
    fi
    # An app links the modules with its own code: a function both emit, such as a private one
    # an inlined setter calls, is defined twice.
    if [[ " ${modules[*]} " == *" SpriteGraph "* ]]; then
        linker=ld.lld
        [[ "$target" == wasm32-* ]] && linker=wasm-ld
        if command -v "$linker" > /dev/null; then
            objects=("$out/EmbeddedClient.o")
            for module in "${modules[@]}"; do objects+=("$out/$module.o"); done
            if ! "$linker" -r -o "$out/linked.o" "${objects[@]}"; then
                echo "error: an app's code doesn't link with the modules for $target" >&2
                status=1
                continue
            fi
        fi
    fi
    echo "$target: ${modules[*]}"
    if command -v llvm-nm > /dev/null; then
        for module in "${modules[@]}"; do
            llvm-nm -u "$out/$module.o"
        done | awk '{print $2}' | grep -v '^\$s' | sort -u | tr '\n' ' '
        echo
    fi
done
exit $status
