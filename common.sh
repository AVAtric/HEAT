#!/bin/bash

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