#!/usr/bin/env bash
# Generate machine-local IDE settings (clangd) for HIP completion/highlighting.
# Extracts the minimal HIP prefix from the SDK image into ~/.local/share/gpu-lab/rocm
# (override with ROCM_PREFIX) so the host needs no ROCm installation.
set -euo pipefail

root=$(dirname -- "$(realpath -- "$0")")/..
root=$(cd -- "$root" && pwd)

source "$root/scripts/images.sh"
sdk_ref=${SDK_IMAGE:-ghcr.io/ripopov/gem5-gpu-hsakmt-sdk:latest}
if ! docker image inspect "$sdk_ref" >/dev/null 2>&1; then
    echo "SDK image $sdk_ref is not available locally. Run ./build.sh once (or docker pull it) first." >&2
    exit 1
fi
resolve_sdk

prefix=${ROCM_PREFIX:-$HOME/.local/share/gpu-lab/rocm}
compiler=${CLANGXX:-/usr/bin/clang++}
if [[ ! -x $compiler ]]; then
    compiler=$(command -v clang++ || true)
fi
if [[ -z $compiler || ! -x $compiler ]]; then
    echo 'clang++ not found; set CLANGXX to a clang++ installation.' >&2
    exit 1
fi

mkdir -p "$prefix"
prefix=$(cd -- "$prefix" && pwd)
docker run --rm --platform "$platform" --user "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$prefix:/out" "$sdk" bash -ec '
        libdir=$(find /usr/lib -maxdepth 2 -name libamdhip64.so -printf "%h\n" | head -n1)
        [ -n "$libdir" ] || { echo "libamdhip64.so not found in SDK image" >&2; exit 1; }
        arch=${libdir##*/}
        hip_lang=$(find /usr/lib -type d -path "*/cmake/hip-lang" | head -n1)
        bitcode=$(find /usr/lib/llvm-* -type d -path "*/lib/clang/*/amdgcn/bitcode" | head -n1)
        [ -n "$hip_lang" ] && [ -n "$bitcode" ] || {
            echo "HIP CMake package or device bitcode missing from SDK image" >&2
            exit 1
        }

        rm -rf /out/include/hip /out/amdgcn/bitcode /out/lib/"$arch" /out/lib/cmake/hip-lang
        mkdir -p /out/include /out/amdgcn /out/lib/"$arch"/cmake /out/lib/cmake
        test -f /usr/include/hip/hip_runtime.h
        cp -a /usr/include/hip /out/include/
        cp -a "$bitcode" /out/amdgcn/bitcode
        cp -a "$hip_lang" /out/lib/"$arch"/cmake/hip-lang
        cp -a "$libdir"/libamdhip64.so* "$libdir"/libhsa-runtime64.so* /out/lib/"$arch"/
        for f in /out/lib/"$arch"/lib*.so*; do
            ln -sf "../$arch/${f##*/}" "/out/lib/${f##*/}"
        done
        ln -s "../$arch/cmake/hip-lang" /out/lib/cmake/hip-lang
        test -f /out/lib/cmake/hip-lang/hip-lang-config.cmake
    '

if [[ ! -f $prefix/include/hip/hip_runtime.h ]]; then
    echo "HIP headers were not extracted to $prefix/include/hip/hip_runtime.h." >&2
    exit 1
fi

tmp=$(mktemp "${TMPDIR:-/tmp}/hip-check-XXXXXX.cpp")
trap 'rm -f "$tmp"' EXIT
printf '#include <hip/hip_runtime.h>\n#include <hip/hip_bfloat16.h>\n' > "$tmp"
if "$compiler" -x hip --rocm-path="$prefix" -I"$prefix/include" -std=gnu++17 -fsyntax-only "$tmp" >/dev/null 2>&1; then
    echo "Verified HIP headers with $compiler"
else
    echo "Error: $compiler could not parse the HIP headers in $prefix." >&2
    "$compiler" -x hip --rocm-path="$prefix" -I"$prefix/include" -std=gnu++17 -fsyntax-only "$tmp" >&2 || true
    exit 1
fi

cat > "$root/.clangd" <<EOF
CompileFlags:
  Compiler: $compiler
  Add:
    - -x
    - hip
    - --rocm-path=$prefix
    - -I$prefix/include
    - -I$root/common
    - -std=gnu++17
EOF

mkdir -p "$root/.vscode"
cat > "$root/.vscode/settings.json" <<EOF
{
  "clangd.arguments": [
    "--enable-config",
    "--query-driver=$compiler",
    "--compile-commands-dir=$root/build"
  ],
  "C_Cpp.intelliSenseEngine": "disabled"
}
EOF

cat <<EOF
HIP prefix: $prefix
Wrote $root/.clangd
Wrote $root/.vscode/settings.json

VSCode: install the clangd extension, then run ./build.sh <sample> once to generate build/compile_commands.json.
CLion: set ROCM_PATH=$prefix in the CMake profile environment, delete the stale cmake-build-debug directory, and reload CMake.
Build/run commands are unchanged (./build.sh, ./run.sh, ./test.sh).
EOF
