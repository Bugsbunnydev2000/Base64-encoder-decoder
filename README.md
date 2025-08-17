# What do you expect to find here? You could write this with 15-20 lines of code in Python :)

# asm64-base64
A fast, dependency-free **Base64 encoder/decoder** written in **x86-64 assembly (NASM)** for Linux.  
Works purely with Linux syscalls (`read`, `write`, `exit`), so there is no libc dependency.

## Build
```bash
sudo apt update && sudo apt install -y nasm make
make
```

## Usage
- **Encode (default or `-e`)**:
  ```bash
  echo -n 'hello world' | ./asm64-base64
  echo -n 'hello world' | ./asm64-base64 -e
  ```
- **Decode (`-d`)**:
  ```bash
  echo -n 'aGVsbG8gd29ybGQ=' | ./asm64-base64 -d
  ```

The program reads from **stdin** and writes to **stdout** (so it composes nicely with pipes).

## Examples
```bash
# Encode a file
cat /bin/ls | ./asm64-base64 | head

# Round trip
echo -n 'OpenAI' | ./asm64-base64 -e | ./asm64-base64 -d
```

## Notes
- Ignores ASCII whitespace when decoding (`space`, `\t`, `\r`, `\n`).
- On invalid Base64 input, exits with code `1`.
- License: MIT
