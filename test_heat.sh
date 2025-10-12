#!/bin/bash

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

# Test counter
PASSED=0
FAILED=0

# Compile the compiler
echo "=== Compiling HEAT Compiler ==="
nasm -fmacho64 heatc_multi.asm -o heatc_multi.o
xcrun clang -arch x86_64 -Wl,-w heatc_multi.o -o heatc_multi

# Helper function to run test
run_test() {
    local name="$1"
    local code="$2"
    local expected_exit="$3"
    local expected_output="$4"
    
    echo -n "Testing $name... "
    
    # Compile HEAT code
    printf "$code" | ./heatc_multi > out.asm 2>/dev/null
    nasm -fmacho64 out.asm -o out.o 2>/dev/null
    xcrun clang -arch x86_64 -Wl,-w out.o -o out 2>/dev/null
    
    # Run and capture output
    output=$(./out 2>&1)
    exit_code=$?
    
    # Check results
    if [ "$exit_code" = "$expected_exit" ] && [ "$output" = "$expected_output" ]; then
        echo -e "${GREEN}PASSED${NC}"
        ((PASSED++))
    else
        echo -e "${RED}FAILED${NC}"
        echo "  Expected exit: $expected_exit, got: $exit_code"
        echo "  Expected output: '$expected_output'"
        echo "  Got output: '$output'"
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
run_test "Multi-variable" "set 10; sv0 0; set 20; sv1 0; ld0 0; ld1 0; ad 0; xet 0;" 20 ""  # 20+0=20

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

# Test 1: Simple unconditional jump
run_test "Unconditional jump" "set 42; jmp skip; set 99; skip: xet 0;" 42 ""

# Test 2: Jump forward over code
run_test "Jump forward" "set 10; jmp end; ad 100; end: xet 0;" 10 ""

# Test 3: Conditional jump - less than (true)
run_test "Jump if less (true)" "set 5; cmp 10; jlt yes; set 99; jmp end; yes: set 42; end: xet 0;" 42 ""

# Test 4: Conditional jump - less than (false)
run_test "Jump if less (false)" "set 15; cmp 10; jlt yes; set 42; jmp end; yes: set 99; end: xet 0;" 42 ""

# Test 5: Conditional jump - less or equal (equal)
run_test "Jump if less/equal (=)" "set 10; cmp 10; jle yes; set 99; jmp end; yes: set 42; end: xet 0;" 42 ""

# Test 6: Conditional jump - less or equal (less)
run_test "Jump if less/equal (<)" "set 5; cmp 10; jle yes; set 99; jmp end; yes: set 42; end: xet 0;" 42 ""

# Test 7: Simple loop (count down)
run_test "Loop countdown" "set 3; loop: dec 0; cmp 0; jlt done; jmp loop; done: set 42; xet 0;" 42 ""

# Test 8: Loop with accumulator
run_test "Loop accumulator" "set 0; sv0 0; set 5; loop: ad 1; sv1 0; ld0 0; ad 1; sv0 0; ld1 0; cmp 10; jlt loop; ld0 0; xet 0;" 5 ""

# Test 9: Multiple labels
run_test "Multiple labels" "jmp third; first: set 1; jmp end; second: set 2; jmp end; third: set 3; jmp end; end: xet 0;" 3 ""

# Test 10: Skip with label
run_test "Skip section" "set 10; jmp add20; ad 50; jmp end; add20: ad 20; end: xet 0;" 30 ""

# Test 11: Nested jumps
run_test "Nested jumps" "set 1; jmp a; b: ad 10; jmp c; a: ad 5; jmp b; c: ad 20; xet 0;" 36 ""

# Test 12: Loop with print
run_test "Loop with print" "set 3; loop: dec 0; prt 'X'; cmp 0; jlt done; jmp loop; done: nl 0; ext 0;" 0 "XXX"

# Test 13: Conditional with variable
run_test "Conditional var" "set 5; sv0 0; set 3; ld0 0; cmp 0; jlt small; set 99; jmp end; small: set 42; end: xet 0;" 42 ""

# Test 14: Jump table simulation
run_test "Jump table" "set 2; cmp 1; jlt case0; jmp case1; case0: set 10; jmp end; case1: set 20; end: xet 0;" 20 ""

# Test 15: Loop with counter
run_test "Count to 10" "set 0; loop: inc 0; cmp 10; jlt loop; xet 0;" 10 ""


echo ""
echo "=== Results ==="
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${RED}Failed: $FAILED${NC}"

# Cleanup
rm -f out.asm out.o out heatc_multi.o heatc_multi

exit $FAILED
