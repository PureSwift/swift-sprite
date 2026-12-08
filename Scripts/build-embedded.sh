#!/bin/bash
# Builds the modules that support Embedded Swift, each against the ones before it, and lists the
# outside symbols each target needs. The targets: Linux on this machine's architecture (the
# toolchain has Embedded's hosted standard library only for its own), armv7 and x86_64 bare
# metal, and wasm32, which AppRuntime's guests are built for. With SpriteGraph, it also builds
# each file in Scripts/EmbeddedClient as a module of its own, as an app would be, and links it
# with the modules: Client.swift subclasses every node class, and the others use nodes as
# they're given. On Linux on this machine's architecture it also builds Scripts/EmbeddedApp as
# an executable and runs it.
#
#   Scripts/build-embedded.sh [module ...]
#
# Needs a Swift toolchain with the Embedded standard library, such as the swift:6.4 image:
#
#   docker run --rm -v "$PWD:/src" -w /src swift:6.4.2 Scripts/build-embedded.sh
#
# SwiftMath, from swift-math, comes first: from the package's own checkout, resolved if need be,
# or from SWIFT_MATH_DIR.

set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
modules=("$@")
if [ ${#modules[@]} -eq 0 ]; then
    modules=(SwiftMath SpriteCore SpriteGLSL Physics2D Physics2DBenchmarks SpritePhysics SpriteGraph SpriteScene)
fi
targets=(${EMBEDDED_TARGETS:-$(uname -m)-unknown-linux-gnu armv7-none-none-eabi x86_64-unknown-none-elf wasm32-unknown-none-wasm})
build="${EMBEDDED_BUILD_DIR:-$root/.build/embedded}"
math="${SWIFT_MATH_DIR:-$root/.build/checkouts/swift-math}"
if [[ " ${modules[*]} " == *" SwiftMath "* && ! -d "$math/Sources/SwiftMath" ]]; then
    (cd "$root" && swift package resolve)
fi

status=0
for target in "${targets[@]}"; do
    out="$build/$target"
    mkdir -p "$out"
    for module in "${modules[@]}"; do
        directory="$root/Sources/$module"
        package=(-package-name SwiftSprite)
        if [ "$module" = SwiftMath ]; then
            directory="$math/Sources/SwiftMath"
            package=()
        fi
        sources=()
        while IFS= read -r -d '' file; do sources+=("$file"); done \
            < <(find "$directory" -name '*.swift' -print0 | sort -z)
        if ! swiftc -enable-experimental-feature Embedded -wmo -parse-as-library -Osize -swift-version 6 \
            -target "$target" -I "$out" \
            -module-name "$module" "${package[@]}" \
            -emit-module -emit-module-path "$out/$module.swiftmodule" \
            -c -o "$out/$module.o" "${sources[@]}"; then
            echo "error: $module doesn't build as Embedded Swift for $target" >&2
            status=1
            continue 2
        fi
    done
    # Each client is a module of its own, as each app is: what one emits can hide what another
    # would. An app links the modules with its own code, so a function both emit, such as a
    # private one an inlined setter calls, or a dead vtable entry of a class the app makes, is
    # defined twice.
    if [[ " ${modules[*]} " == *" SpriteGraph "* ]]; then
        linker=ld.lld
        [[ "$target" == wasm32-* ]] && linker=wasm-ld
        for client in "$root"/Scripts/EmbeddedClient/*.swift; do
            name="Embedded$(basename "$client" .swift)"
            if ! swiftc -enable-experimental-feature Embedded -wmo -parse-as-library -Osize -swift-version 6 \
                -target "$target" -I "$out" -module-name "$name" -c -o "$out/$name.o" "$client"; then
                echo "error: $name, an app's code using SpriteGraph, doesn't build as Embedded Swift for $target" >&2
                status=1
                continue 2
            fi
            if command -v "$linker" > /dev/null; then
                objects=("$out/$name.o")
                for module in "${modules[@]}"; do objects+=("$out/$module.o"); done
                if ! "$linker" -r -o "$out/$name-linked.o" "${objects[@]}"; then
                    echo "error: $name, an app's code, doesn't link with the modules for $target" >&2
                    status=1
                    continue 2
                fi
            fi
        done
        # On this machine's Linux, an app that runs: Scripts/EmbeddedApp, linked with the modules.
        if [[ "$target" == "$(uname -m)-unknown-linux-gnu" ]]; then
            objects=()
            for module in "${modules[@]}"; do objects+=("$out/$module.o"); done
            if ! swiftc -enable-experimental-feature Embedded -wmo -parse-as-library -Osize -swift-version 6 \
                -target "$target" -I "$out" -module-name EmbeddedApp -o "$out/EmbeddedApp" \
                "$root/Scripts/EmbeddedApp/App.swift" "${objects[@]}" \
                "$(dirname "$(command -v swiftc)")/../lib/swift/embedded/$target/libswiftUnicodeDataTables.a" -lm \
                || ! "$out/EmbeddedApp"; then
                echo "error: an app using SpriteGraph doesn't run as Embedded Swift on $target" >&2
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
