# lightOS Shell Tools package

# To install run
```lua
pkg addrepo https://githubusercontent.com/redbuttontheare/lightOS-ltc/main/packages && pkg install ltc-tools
```

This document describes the usage, syntax, and command-line options for the core filesystem, text, and binary inspection utilities included in **ltc**: `find`, `tree`, `wc`, `hexdump`, and `grep`.

---

## 1. `find` — Recursive File and Directory Search

Recursively traverses the directory hierarchy starting from a specified path and outputs paths to files and directories matching the given criteria.

### Synopsis
```bash
find [path] [-name <pattern>] [-type <f|d>] [-h|--help]
```

### Options and Arguments

| Parameter | Description |
| :--- | :--- |
| `[path]` | Starting directory for the search. Defaults to the current working directory (`.`). |
| `-name <pattern>` | Filters results by object name. Supports wildcard characters: `*` (matches any sequence of characters) and `?` (matches any single character). Quoting the pattern is recommended. |
| `-type <type>` | Filters results by object type: `f` for regular files only, `d` for directories only. |
| `-h`, `--help` | Displays a short usage message and exits. |

### Examples

* **Find all Lua scripts in the system directory:**
  ```bash
  find /lightOS -name "*.lua"
  ```
* **List all subdirectories in the current directory:**
  ```bash
  find . -type d
  ```
* **Locate a configuration file by exact name:**
  ```bash
  find / -name "config.cfg" -type f
  ```

### Errors
* `find: '<path>': No such file or directory` — The specified starting path does not exist in the filesystem.

---

## 2. `tree` — Directory Structure Visualization

Displays the contents of directories in a tree-like visual format, counting the total number of subdirectories and files. On color-capable terminals, directories are highlighted in `cyan`.

### Synopsis
```bash
tree [-a] [-L <level>] [directory] [-h|--help]
```

### Options and Arguments

| Parameter | Description |
| :--- | :--- |
| `[directory]` | Target directory to visualize. Defaults to the current working directory (`.`). |
| `-a` | Includes hidden files and directories starting with a dot (e.g., `.vfs_meta`, `.lightshl`). By default, hidden entries are ignored. |
| `-L <level>` | Limits the maximum display depth of the directory tree to the specified positive integer. For example, `-L 1` displays only the immediate contents of the root directory. |
| `-h`, `--help` | Displays a short usage message and exits. |

### Examples

* **Display the tree of the current directory:**
  ```bash
  tree
  ```
* **Inspect `/lightOS` up to 2 levels deep, including hidden files:**
  ```bash
  tree /lightOS -L 2 -a
  ```

### Errors
* `tree: '<path>': Not a directory` — The specified path does not exist or points to a regular file instead of a directory.

---

## 3. `wc` — Line, Word, and Byte Count

Analyzes text files and prints newline, word, and byte (character) counts. Supports passing multiple files simultaneously and prints a cumulative `total` line when more than one file is provided.

### Synopsis
```bash
wc [-l] [-w] [-c] <file1> [file2 ...] [-h|--help]
```

### Options and Arguments

Flags can be combined (e.g., `-lw` or `-lc`). If no flags are specified, `wc` outputs all three metrics in the following order: **lines**, **words**, **bytes**.

| Parameter | Description |
| :--- | :--- |
| `<file>` | Required argument. Path to one or more files to analyze. |
| `-l` | Prints only the newline count (`\n`). |
| `-w` | Prints only the word count (sequences of characters separated by whitespace). |
| `-c` | Prints only the byte/character count. |
| `-h`, `--help` | Displays a short usage message and exits. |

### Examples

* **Get full statistics for the kernel file:**
  ```bash
  wc /lightOS/kernel.lua
  ```
  *Sample output:*
  ```text
   142   518   4096 /lightOS/kernel.lua
  ```
* **Count only the number of lines across two utilities:**
  ```bash
  wc -l /lightOS/bin/find.lua /lightOS/bin/tree.lua
  ```
* **Display word and byte counts for a readme file:**
  ```bash
  wc -wc README.md
  ```

### Errors
* `wc: missing file operand` — No file path was provided.
* `wc: invalid option -- '<flag>'` — An unrecognized option flag was passed.
* `wc: <file>: No such file` — The specified file does not exist.
* `wc: <file>: Is a directory` — Attempted to run `wc` on a directory instead of a file.
* `wc: <file>: Permission denied` — Insufficient read permissions for the target file (enforced via the VFS driver).

---

## 4. `hexdump` — Hexadecimal and ASCII File Viewer

Displays the raw contents of binary or text files in canonical hexadecimal plus ASCII format (16 bytes per line). Useful for inspecting `.a` archive headers, byte alignment, or compressed `lc` files.

### Synopsis
```bash
hexdump [-C] [-n <length>] [-s <offset>] <file> [-h|--help]
```

### Options and Arguments

| Parameter | Description |
| :--- | :--- |
| `<file>` | Required argument. Path to the file to inspect. |
| `-C` | Canonical hex+ASCII display (enabled by default for compatibility). |
| `-n <length>` | Interprets and displays only the specified number of bytes from the input. |
| `-s <offset>` | Skips the specified number of bytes from the beginning of the file before dumping. |
| `-h`, `--help` | Displays a short usage message and exits. |

### Examples

* **Inspect the `!<arch>\n` magic header (8 bytes) and first 60-byte member header of an archive:**
  ```bash
  hexdump -n 68 archive.a
  ```
* **Dump 64 bytes starting at offset 128 from a compressed file:**
  ```bash
  hexdump -s 128 -n 64 data.lc
  ```

### Errors
* `hexdump: missing file operand` — No file path was provided.
* `hexdump: invalid option -- '<option>'` — An unrecognized option was passed.
* `hexdump: <file>: No such file` — The specified file does not exist.
* `hexdump: <file>: Is a directory` — Attempted to dump a directory instead of a file.
* `hexdump: <file>: Permission denied` — Insufficient read permissions for the target file.

---

## 5. `grep` — Pattern Search in Files

Searches input files for lines matching a given Lua pattern or literal string and outputs the matching lines. On color-capable terminals, filenames, line numbers, and matched substrings are highlighted.

### Synopsis
```bash
grep [-rinvF] <pattern> <file_or_dir> [...] [-h|--help]
```

### Options and Arguments

Flags can be combined together (e.g., `-rn` or `-riF`).

| Parameter | Description |
| :--- | :--- |
| `<pattern>` | Required argument. A Lua pattern (or literal string when `-F` is used) to search for. |
| `<file_or_dir>` | Required argument. One or more files (or directories when `-r` is specified) to search. |
| `-r` | Recursively traverses subdirectories, ignoring hidden entries starting with `.`. |
| `-i` | Performs case-insensitive matching. |
| `-n` | Prefixes each matching line with its 1-based line number within the file. |
| `-v` | Inverts the sense of matching to select non-matching lines. |
| `-F` | Treats `<pattern>` as a fixed literal string rather than a Lua pattern (escapes magic characters like `%`, `.`, `*`, `[`, `]`). |
| `-h`, `--help` | Displays a short usage message and exits. |

### Examples

* **Recursively search for `installGlobal` across `/lightOS` with line numbers:**
  ```bash
  grep -rn "installGlobal" /lightOS
  ```
* **Find all occurrences of `error` regardless of case in a log file:**
  ```bash
  grep -i "error" boot.log
  ```
* **Search for a literal string containing special characters:**
  ```bash
  grep -F "!<arch>" lib.a
  ```

### Errors
* `grep: missing pattern or target operand` — Fewer than two positional arguments were provided.
* `grep: invalid option -- '<flag>'` — An unrecognized option flag was passed.
* `grep: <path>: No such file or directory` — The target path does not exist.
* `grep: <path>: Is a directory` — A directory was passed without the `-r` flag.
* `grep: <file>: Permission denied` — Insufficient read permissions for the target file.
* `grep: invalid pattern: <details>` — Malformed Lua pattern syntax.
