#!/usr/bin/env bash

build_dir="./build"
build_base_compiler="$build_dir/base_compiler"
build_adv_compiler="$build_dir/adv_compiler"

# --- Ensure directories exist ---
if [ -d "$build_dir" ]; then
    echo "Build directory exists: $build_dir"
else
    echo "The build directory does not exist. Creating it now..."
    mkdir "$build_dir"
fi

if [ -d "$build_base_compiler" ]; then
    echo "The build_base_compiler directory exists: $build_base_compiler"
else
    echo "The build_base_compiler directory does not exist. Creating it now..."
    mkdir "$build_base_compiler"
fi

# --- Move into build_base_compiler ---
cd "$build_base_compiler" || exit 1

# --- Build commands ---
echo "Assembling heatc_multi.asm..."
nasm -fmacho64 ../../heatc_multi.asm -o heatc_multi.o

echo "Linking heatc_multi.o..."
xcrun clang -arch x86_64 -Wl,-w heatc_multi.o -o heatc_multi

echo "Build complete: $build_base_compiler/heatc_multi"