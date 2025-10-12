#!/usr/bin/env bash
# build.sh
# Build base compiler, then compile+run a .ha program.
# Usage:
#   chmod +x build.sh
#   ./build.sh                 # uses project-root sample.ha
#   ./build.sh /path/file.ha   # uses another .ha

# ---------- Safe defaults (portable across bash/zsh invocation) ----------
set -e
set -u
# enable pipefail if supported (bash/zsh)
(set -o pipefail) 2>/dev/null || true

# Script directory (works in bash and zsh)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJ_ROOT="$SCRIPT_DIR"

# Input .ha (default to project-root sample.ha)
RAW_INPUT="${1:-$PROJ_ROOT/sample.ha}"

# Resolve absolute path to INPUT without relying on realpath
INPUT_DIR="$(cd "$(dirname "$RAW_INPUT")" && pwd)"
INPUT_BASENAME="$(basename "$RAW_INPUT")"
INPUT="$INPUT_DIR/$INPUT_BASENAME"

build_dir="$PROJ_ROOT/build"
build_base_compiler="$build_dir/base_compiler"
build_adv_compiler="$build_dir/adv_compiler"

DEFAULT_HA_CONTENT="prt 'Hello World!'; nl 0;prt 'Hello World!'; nl 0; ext 0;"

# ---------- Ensure directories ----------
[ -d "$build_dir" ] || { echo "Creating: $build_dir"; mkdir "$build_dir"; }
[ -d "$build_base_compiler" ] || { echo "Creating: $build_base_compiler"; mkdir "$build_base_compiler"; }
[ -d "$build_adv_compiler" ] || { echo "Creating: $build_adv_compiler"; mkdir "$build_adv_compiler"; }

# ---------- Ensure default sample.ha if missing and default was used ----------
if [ ! -f "$INPUT" ]; then
  if [ "$INPUT" = "$PROJ_ROOT/sample.ha" ]; then
    echo "No sample.ha found at $INPUT — creating it."
    # Write WITHOUT trailing newline to mirror: printf "..."
    printf "%s" "$DEFAULT_HA_CONTENT" > "$INPUT"
  else
    echo "Error: input file '$INPUT' not found." >&2
    exit 1
  fi
fi

# Guard against accidental shell printf inside the .ha file
if grep -qE '^\s*printf\b' "$INPUT"; then
  echo "Error: '$INPUT' contains a shell 'printf'. The .ha must contain only DSL tokens." >&2
  echo "Expected one line:"
  echo "  $DEFAULT_HA_CONTENT"
  exit 1
fi

# ---------- Build base compiler in build/base_compiler ----------
echo "Assembling heatc_multi.asm..."
pushd "$build_base_compiler" >/dev/null
nasm -fmacho64 "$PROJ_ROOT/heatc_multi.asm" -o heatc_multi.o

echo "Linking heatc_multi.o..."
xcrun clang -arch x86_64 -Wl,-w heatc_multi.o -o heatc_multi
echo "Build complete: $build_base_compiler/heatc_multi"
popd >/dev/null

# ---------- Use compiler to translate INPUT -> out.asm; assemble, link, run ----------
pushd "$build_adv_compiler" >/dev/null

echo "Compiling '$INPUT' (no extra newline at EOF) -> out.asm"
# Strip ONLY a single trailing newline if present (mirror printf behavior)
perl -0777 -pe 'chomp if eof' -- "$INPUT" | "$build_base_compiler/heatc_multi" > out.asm

echo "cat out.asm"
cat out.asm

echo "Assembling out.asm -> out.o"
nasm -fmacho64 out.asm -o out.o

echo "Linking out.o -> out"
xcrun clang -arch x86_64 -Wl,-w out.o -o out

echo "Running ./out"
./out

popd >/dev/null