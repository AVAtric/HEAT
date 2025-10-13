#!/usr/bin/env bash
# test_heat.sh — runs HEAT tests using existing build binaries; logs to build/test_compiler
sh build.sh

# Optional shared helpers
if [ -f "$(dirname "$0")/common.sh" ]; then
  # shellcheck source=/dev/null
  source "$(dirname "$0")/common.sh"
fi

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

PASSED=0
FAILED=0

# Resolve directories
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$SCRIPT_DIR"                     # adjust if this script lives in a subfolder
BUILD_DIR="$PROJECT_ROOT/build"
BASE_DIR="$BUILD_DIR/base_compiler"
TEST_DIR="$BUILD_DIR/test_compiler"
LOG_DIR="$TEST_DIR/logs"

cleanup_tests() {
  # shellcheck disable=SC2317
  rm -f "$TEST_DIR"/out_*.o "$TEST_DIR"/out_*.asm "$TEST_DIR"/out_* 2>/dev/null || true
}
trap cleanup_tests EXIT

mkdir -p "$TEST_DIR" "$LOG_DIR"

# Use existing base compiler binary
HEATC="$BASE_DIR/heatc_multi"
if [ ! -x "$HEATC" ]; then
  echo -e "${RED}Missing base compiler: $HEATC${NC}"
  echo "Expected prebuilt binary at: $HEATC" | tee "$LOG_DIR/error_missing_heatc.log"
  exit 1
fi

# Helper: slugify test names for log filenames
slugify() {
  echo "$1" | tr '[:space:]/' '_' | tr -cd '[:alnum:]_.-'
}

# Helper to run a single test
run_test() {
  local name="$1"
  local code="$2"
  local expected_exit="$3"
  local expected_output="$4"

  local slug; slug="$(slugify "$name")"
  local asm="$TEST_DIR/out_${slug}.asm"
  local obj="$TEST_DIR/out_${slug}.o"
  local bin="$TEST_DIR/out_${slug}"

  local log_compile="$LOG_DIR/${slug}_compile.log"
  local log_asm="$LOG_DIR/${slug}_assemble.log"
  local log_link="$LOG_DIR/${slug}_link.log"
  local log_run_out="$LOG_DIR/${slug}_stdout.log"
  local log_run_err="$LOG_DIR/${slug}_stderr.log"

  echo -n "Testing $name... "

  # Compile HEAT code -> ASM using existing compiler
  {
    printf "%s" "$code" | "$HEATC" > "$asm"
  } >"$log_compile" 2>&1 || {
    echo -e "${RED}FAILED${NC}"
    echo "  Compiler error. See $log_compile"
    ((FAILED++))
    return
  }

  # Assemble ASM -> OBJ (system tool; we only log)
  {
    nasm -fmacho64 "$asm" -o "$obj"
  } >"$log_asm" 2>&1 || {
    echo -e "${RED}FAILED${NC}"
    echo "  Assembler error. See $log_asm"
    ((FAILED++))
    return
  }

  # Link OBJ -> BIN (system tool; we only log)
  {
    xcrun clang -arch x86_64 -Wl,-w "$obj" -o "$bin"
  } >"$log_link" 2>&1 || {
    echo -e "${RED}FAILED${NC}"
    echo "  Linker error. See $log_link"
    ((FAILED++))
    return
  }

  # Run program and capture output + exit code
  "$bin" >"$log_run_out" 2>"$log_run_err"
  local exit_code=$?
  local output
  output="$(cat "$log_run_out")"

  if [ "$exit_code" = "$expected_exit" ] && [ "$output" = "$expected_output" ]; then
    echo -e "${GREEN}PASSED${NC}"
    ((PASSED++))
  else
    echo -e "${RED}FAILED${NC}"
    echo "  Expected exit: $expected_exit, got: $exit_code"
    echo "  Expected output: '$expected_output'"
    echo "  Got output:     '$(printf "%s" "$output")'"
    echo "  See logs: $log_compile, $log_asm, $log_link, $log_run_out, $log_run_err"
    ((FAILED++))
  fi
}

echo ""
echo "=== Running Tests ==="

# === Basic Tests ===
run_test "Basic exit" "ext 42;" 42 ""
run_test "Print string" "prt 'Hello'; nl 0; ext 0;" 0 "Hello"
run_test "Multiple prints" "prt 'A'; prt 'B'; prt 'C'; nl 0; ext 0;" 0 "ABC"
run_test "Empty string" "prt ''; ext 0;" 0 ""
run_test "Newline only" "nl 0; ext 0;" 0 ""
run_test "Return value" "ret 99;" 99 ""

# === Arithmetic Tests ===
run_test "Addition" "set 0; ad 5; ad 10; ad 27; xet 0;" 42 ""
run_test "Subtraction" "set 200; sb 44; xet 0;" 156 ""
run_test "Multiplication" "set 6; ml 7; xet 0;" 42 ""
run_test "Division" "set 42; dv 5; xet 0;" 8 ""
run_test "Modulo" "set 42; md 5; xet 0;" 2 ""
run_test "Combined ops" "set 10; ml 2; ad 5; sb 3; xet 0;" 22 ""
run_test "Increment" "set 41; inc 0; xet 0;" 42 ""
run_test "Decrement" "set 43; dec 0; xet 0;" 42 ""
run_test "Negation" "set 214; neg 0; xet 0;" 42 ""

# === Bitwise Tests ===
run_test "Bitwise AND" "set 15; ban 7; xet 0;" 7 ""
run_test "Bitwise OR" "set 8; bor 4; xet 0;" 12 ""
run_test "Bitwise XOR" "set 5; bxr 3; xet 0;" 6 ""
run_test "Shift left" "set 1; shl 3; xet 0;" 8 ""
run_test "Shift right" "set 16; shr 2; xet 0;" 4 ""
run_test "Bitwise NOT" "set 213; not 0; xet 0;" 42 ""

# === Variable Tests ===
run_test "Save and load v0" "set 42; sv0 0; set 10; ld0 0; xet 0;" 42 ""
run_test "Save and load v1" "set 42; sv1 0; set 10; ld1 0; xet 0;" 42 ""
run_test "Save and load v2" "set 42; sv2 0; set 10; ld2 0; xet 0;" 42 ""
run_test "Multi-variable" "set 10; sv0 0; set 20; sv1 0; ld0 0; ld1 0; ad 0; xet 0;" 20 ""

# === Stack Tests ===
run_test "Push and pop" "set 42; psh 0; set 10; pop 0; xet 0;" 42 ""
run_test "Stack arithmetic" "set 5; psh 0; set 10; ml 2; sv0 0; pop 0; aa0 0; xet 0;" 25 ""

# === Complex Tests ===
run_test "Fibonacci-like" "set 1; sv0 0; set 1; aa0 0; xet 0;" 2 ""
run_test "Factorial 5" "set 5; ml 4; ml 3; ml 2; ml 1; dv 10; xet 0;" 12 ""
run_test "Power of 2" "set 1; shl 5; xet 0;" 32 ""
run_test "Bitwise mask" "set 255; ban 15; xet 0;" 15 ""

# === Label and Jump Tests ===
echo ""
echo "=== Label and Jump Tests ==="

run_test "Unconditional jump" "set 42; jmp skip; set 99; skip: xet 0;" 42 ""
run_test "Jump forward" "set 10; jmp end; ad 100; end: xet 0;" 10 ""
run_test "Jump if less (true)" "set 5; cmp 10; jlt yes; set 99; jmp end; yes: set 42; end: xet 0;" 42 ""
run_test "Jump if less (false)" "set 15; cmp 10; jlt yes; set 42; jmp end; yes: set 99; end: xet 0;" 42 ""
run_test "Jump if less/equal (=)" "set 10; cmp 10; jle yes; set 99; jmp end; yes: set 42; end: xet 0;" 42 ""
run_test "Jump if less/equal (<)" "set 5; cmp 10; jle yes; set 99; jmp end; yes: set 42; end: xet 0;" 42 ""
run_test "Loop countdown" "set 3; loop: dec 0; cmp 0; jlt done; jmp loop; done: set 42; xet 0;" 42 ""
run_test "Loop accumulator" "set 0; sv0 0; set 5; loop: ad 1; sv1 0; ld0 0; ad 1; sv0 0; ld1 0; cmp 10; jlt loop; ld0 0; xet 0;" 5 ""
run_test "Multiple labels" "jmp third; first: set 1; jmp end; second: set 2; jmp end; third: set 3; jmp end; end: xet 0;" 3 ""
run_test "Skip section" "set 10; jmp add20; ad 50; jmp end; add20: ad 20; end: xet 0;" 30 ""
run_test "Nested jumps" "set 1; jmp a; b: ad 10; jmp c; a: ad 5; jmp b; c: ad 20; xet 0;" 36 ""
run_test "Loop with print" "set 3; loop: dec 0; prt 'X'; cmp 0; jlt done; jmp loop; done: nl 0; ext 0;" 0 "XXX"
run_test "Conditional var" "set 5; sv0 0; set 3; ld0 0; cmp 0; jlt small; set 99; jmp end; small: set 42; end: xet 0;" 42 ""
run_test "Jump table" "set 2; cmp 1; jlt case0; jmp case1; case0: set 10; jmp end; case1: set 20; end: xet 0;" 20 ""
run_test "Count to 10" "set 0; loop: inc 0; cmp 10; jlt loop; xet 0;" 10 ""

echo ""
echo "=== Results ==="
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${RED}Failed: $FAILED${NC}"

# --- Cleanup: remove all per-test artifacts (bins, .o, and .asm); keep logs ---
rm -f "$TEST_DIR"/out_*.o 2>/dev/null || true
rm -f "$TEST_DIR"/out_*.asm 2>/dev/null || true
rm -f "$TEST_DIR"/out_* 2>/dev/null || true

exit $FAILED