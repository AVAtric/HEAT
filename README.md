# HEAT

![Logo](https://github.com/AVAtric/HEAT/blob/main/logo_large.png)

**HEAT** is an experimental programming language built directly in **x86_64 assembler**.  
The goal is to design a simple language that compiles to a custom “HEAT assembler,” which is
then assembled and linked to native executables.

---

## Project Structure

```
.
├── build.sh          # Main build script (compiles, assembles, links, and runs HEAT programs)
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

## Behavior

Each run of `build.sh` ensures a clean environment:

- If the `build/` folder exists, its contents are deleted.
- Required subdirectories are recreated:
  - `build/base_compiler`
  - `build/adv_compiler`

All generated object and binary files are stored inside these subdirectories.
