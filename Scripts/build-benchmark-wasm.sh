#!/bin/bash
# Builds Physics2D's benchmark (Physics2D, Physics2DBenchmarks and
# Scripts/BenchmarkWasm) as a WASI reactor module, the way AppRuntime builds a
# guest: Embedded Swift, -Osize, wasm32-unknown-wasip1, linked with
# --gc-sections. Its only imports are WASI's. Writes
# .build/benchmark/Physics2DBenchmark.wasm.
#
#   Scripts/build-benchmark-wasm.sh
#
# Needs a Swift toolchain and the matching swift.org wasm Swift SDK, found in
# $WASM_SDK or under ~/.swiftpm/swift-sdks, such as in the swift:6.4 image:
#
#   docker run --rm -v "$PWD:/src" -w /src -e HOME=/tmp \
#       -v "$HOME/Library/org.swift.swiftpm/swift-sdks:/tmp/.swiftpm/swift-sdks:ro" \
#       swift:6.4.2 Scripts/build-benchmark-wasm.sh

set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/.build/benchmark"
target=wasm32-unknown-wasip1

sdk="${WASM_SDK:-}"
if [ -z "$sdk" ]; then
    for candidate in "$HOME"/.swiftpm/swift-sdks/*/*/"$target" "$HOME"/Library/org.swift.swiftpm/swift-sdks/*/*/"$target"; do
        if [ -f "$candidate/embedded-swift-sdk.json" ]; then
            sdk="$candidate"
        fi
    done
fi
if [ -z "$sdk" ]; then
    echo "error: no Embedded wasm Swift SDK; install the swift.org one or set WASM_SDK" >&2
    exit 1
fi
resources="$sdk/swift.xctoolchain/usr/lib/swift"

mkdir -p "$out"
flags=(-enable-experimental-feature Embedded -wmo -parse-as-library -Osize -swift-version 6
    -Xfrontend -disable-stack-protector -target "$target"
    -sdk "$sdk/WASI.sdk" -resource-dir "$resources" -I "$out")

objects=()
for module in Physics2D Physics2DBenchmarks BenchmarkWasm; do
    if [ "$module" = BenchmarkWasm ]; then
        directory="$root/Scripts/BenchmarkWasm"
    else
        directory="$root/Sources/$module"
    fi
    sources=()
    while IFS= read -r -d '' file; do sources+=("$file"); done \
        < <(find "$directory" -name '*.swift' -print0 | sort -z)
    swiftc "${flags[@]}" -module-name "$module" -package-name SwiftSprite \
        -emit-module -emit-module-path "$out/$module.swiftmodule" \
        -c -o "$out/$module.o" "${sources[@]}"
    objects+=("$out/$module.o")
done

swiftc -target "$target" -emit-executable \
    -sdk "$sdk/WASI.sdk" -sysroot "$sdk/WASI.sdk" \
    -resource-dir "$resources" -Xclang-linker -resource-dir -Xclang-linker "$resources/clang" \
    -static-stdlib -enable-experimental-feature Embedded \
    -Xclang-linker -mexec-model=reactor -Xlinker --gc-sections \
    "${objects[@]}" -o "$out/Physics2DBenchmark.wasm"

# Its imports: WASI's only, so any wasm engine with WASI runs it.
python3 - "$out/Physics2DBenchmark.wasm" <<'PY'
import sys

data = open(sys.argv[1], "rb").read()

def leb(i):
    value = shift = 0
    while True:
        byte = data[i]
        i += 1
        value |= (byte & 0x7F) << shift
        shift += 7
        if byte < 0x80:
            return value, i

def name(i):
    length, i = leb(i)
    return data[i:i + length].decode(), i + length

i, imports, exports = 8, [], []
while i < len(data):
    section = data[i]
    size, i = leb(i + 1)
    end = i + size
    if section == 2:
        count, i = leb(i)
        for _ in range(count):
            module, i = name(i)
            field, i = name(i)
            kind = data[i]
            i += 1
            if kind == 0:
                _, i = leb(i)
            elif kind == 1:
                i += 1
                flags, i = leb(i)
                _, i = leb(i)
                if flags & 1:
                    _, i = leb(i)
            elif kind == 2:
                flags, i = leb(i)
                _, i = leb(i)
                if flags & 1:
                    _, i = leb(i)
            else:
                i += 2
            imports.append(f"{module}.{field}")
    elif section == 7:
        count, i = leb(i)
        for _ in range(count):
            field, i = name(i)
            i += 1
            _, i = leb(i)
            exports.append(field)
    i = end

problems = [f"import outside WASI preview 1: {n}" for n in imports if not n.startswith("wasi_snapshot_preview1.")]
for export in ("_initialize", "memory", "bench_count", "bench_steps", "bench_name", "bench_setup", "bench_step",
               "bench_checksum", "bench_teardown"):
    if export not in exports:
        problems.append(f"missing export {export}")
for problem in problems:
    print(f"error: {problem}", file=sys.stderr)
if problems:
    sys.exit(1)
print(f"{sys.argv[1]}: {len(data)} bytes, imports {', '.join(sorted(n.split('.', 1)[1] for n in imports))}")
PY
