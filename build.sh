#!/usr/bin/env bash
# build.sh — build base compiler, then compile & run a .ha program via file input.
# Usage:
#   chmod +x build.sh
#   ./build.sh                         # uses ./sample.ha
#   ./build.sh /absolute/path/foo.ha   # or any other .ha

set -e
set -u
(set -o pipefail) 2>/dev/null || true

# Resolve project root (works in bash/zsh)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJ_ROOT="$SCRIPT_DIR"

# Input .ha file (defaults to project-root sample.ha)
RAW_INPUT="${1:-$PROJ_ROOT/sample.ha}"
INPUT_DIR="$(cd "$(dirname "$RAW_INPUT")" && pwd)"
INPUT_BASENAME="$(basename "$RAW_INPUT")"
INPUT="$INPUT_DIR/$INPUT_BASENAME"

build_dir="build"
build_base_compiler="$build_dir/base_compiler"
build_adv_compiler="$build_dir/adv_compiler"

# Function to prepare build directory
prepare_build_dir() {
  local dir="$1"
  if [ -d "$dir" ]; then
    echo "Cleaning existing directory: $dir"
    # shellcheck disable=SC2115
    rm -rf "$dir"/*
  else
    echo "Creating directory: $dir"
  fi
  mkdir -p "$dir"
}

# Prepare build directories
prepare_build_dir "$build_base_compiler"
prepare_build_dir "$build_adv_compiler"

# Build base compiler
echo "Assembling heatc_multi.asm -> $build_base_compiler/heatc_multi.o"
pushd "$build_base_compiler" >/dev/null
nasm -fmacho64 "../../heatc_multi.asm" -o heatc_multi.o
echo "Linking $build_base_compiler/heatc_multi.o -> $build_base_compiler/heatc_multi"
xcrun clang -arch x86_64 -Wl,-w heatc_multi.o -o heatc_multi
echo "Build complete: $build_base_compiler/heatc_multi"
popd >/dev/null

# Make sure INPUT exists
if [ ! -f "$INPUT" ]; then
  echo "Error: input file not found: $INPUT" >&2
  echo "Tip: create it with EXACT content on one line, no shell 'printf' inside the file." >&2
  exit 1
fi

# Hard fail if someone accidentally put a shell 'printf' inside the .ha file
if grep -qE '^\s*printf\b' "$INPUT"; then
  echo "Error: '$INPUT' contains a shell 'printf'. The .ha must contain ONLY your DSL tokens." >&2
  exit 1
fi

# Use the compiler from project root so it can find cmd_map.csv
echo "Compiling '$INPUT' -> $build_adv_compiler/out.asm"
cat "$INPUT" | "$build_base_compiler/heatc_multi" > "$build_adv_compiler/out.asm"

# Generated assembly, link and run
pushd "$build_adv_compiler" >/dev/null

echo "Assembling $build_adv_compiler/out.asm -> $build_adv_compiler/out.o"
nasm -fmacho64 out.asm -o out.o

echo "Linking $build_adv_compiler/out.o -> $build_adv_compiler/out"
xcrun clang -arch x86_64 -Wl,-w out.o -o out

echo "Running $build_adv_compiler/out"
./out
popd >/dev/null
