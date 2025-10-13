# HEAT

![alt text](assets/logo_large.png)

**HEAT** is an experimental programming language built directly in **x86_64 assembler**.  
The goal is to design a simple language that compiles to a custom “HEAT assembler,” which is
then assembled and linked to native executables.

---

## Project Structure

```
.
├── build.sh          # Main build script (compiles, assembles, links, and runs HEAT programs)
├── test_heat.sh      # Automated test suite for HEAT compiler behavior
├── common.sh         # Shared functions and utilities used by multiple scripts
├── heatc_multi.asm   # Core base compiler written in NASM assembler
├── cmd_map.csv       # CSV-based opcode/command mapping table
├── sample.ha         # Example HEAT source file
├── LICENSE           # GNU GPL v3 license
└── README.md         # This documentation
```

---

## How It Works

1. **`heatc_multi.asm`** implements the *base compiler* that translates `.ha` code (HEAT source)
   into an intermediate assembly file (`out.asm`).

2. **`build.sh`** automates the process:
   - Assembles and links the base compiler.
   - Reads a `.ha` source file (default: `sample.ha`).
   - Uses the base compiler to produce `build/adv_compiler/out.asm`.
   - Assembles and links that output into an executable.
   - Runs the final binary.

3. **`cmd_map.csv`** defines the mapping between HEAT language commands and assembler instructions.

4. **`sample.ha`** contains a minimal HEAT program example:

   ```text
   prt 'Hello World!'; nl 0; ext 0;
   ```

   This prints:

   ```
   Hello World!
   ```

---

## Usage

### Build and run the example

```bash
chmod +x build.sh
./build.sh
```

Output should look like:

```
Hello World!
```

### Specify another `.ha` source file

```bash
./build.sh path/to/file.ha
```

---

## Testing the Compiler

The HEAT project includes an automated test suite that verifies compiler correctness.

### Run all tests

```bash
chmod +x test_heat.sh
./test_heat.sh
```

This script:
- Automatically rebuilds the base compiler (`build.sh` is called first).
- Runs dozens of tests covering:
   - Printing and exit codes
   - Arithmetic and bitwise operations
   - Stack and variable behavior
   - Labels, jumps, and loops
- Produces detailed logs under `build/test_compiler/logs/`.
- Deletes all temporary binaries and empty logs after execution.

Example output:

```
=== Running Tests ===
Testing Basic exit... PASSED
Testing Print string... PASSED
Testing Addition... PASSED
Testing Jump forward... PASSED

=== Results ===
Passed: 46
Failed: 0
```

Logs are only kept if they contain actual output or errors.  
Empty logs are automatically removed for cleaner results.

---

## Behavior

Each run of `build.sh` or `test_heat.sh` ensures a clean environment:

- The `build/` folder is cleared before compilation.
- Required subdirectories are recreated automatically:
   - `build/base_compiler`
   - `build/adv_compiler`
   - `build/test_compiler`
- Temporary `.o`, `.asm`, and compiled executables are deleted after tests.

All generated artifacts remain isolated inside the `build/` directory.

---

## License

This project is distributed under the terms of the **GNU General Public License v3.0**.  
See the [LICENSE](LICENSE) file for full details.
