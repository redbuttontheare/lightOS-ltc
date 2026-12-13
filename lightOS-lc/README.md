# lightOS-lc
## This is lua compressor for lightOS
## By redbuttontheare

## Install
```lua
pkg install lua-compressor
```

## 1. `lc` (Lua Compressor & Runner)

**Purpose:** Lossless LZSS compression for large Lua scripts while preserving comments, formatting, and original line numbers, along with transparent execution.

### Synopsis

```text
lc -c <input_file> [output_file]
lc -d <input_file> [output_file]
lc <script> [args...]
```

### Flags & Modes

| Mode / Flag | Description |
| :--- | :--- |
| `-c`, `--compress` | Compresses the file and prepends the `#!/bin/lc\nLCZ1` header. Overwrites the input file if no output path is specified. |
| `-d`, `--decompress` | Decompresses an `LCZ1`-formatted file back to its original plain-text source. |
| *(no flags)* | Decompresses the script in memory and executes it, forwarding all subsequent CLI arguments. |

### Key Features

* **Shell Integration:** Thanks to the `#!/bin/lc` shebang header, compressed files with execute permission (`+x`) can be invoked directly by name.
* **Transparent Module Loading:** Inside any script executed via `lc`, `dofile()` and `loadfile()` automatically detect and decompress nested `LCZ1` files.

### Usage Examples

```text
# Compress the kernel or a large utility in place
lc -c /lightOS/kernel.lua

# Compress a script into a separate file
lc -c app.lua app.bin

# Restore a compressed file to plain Lua
lc -d app.bin app_restored.lua

# Execute a compressed script with arguments
lc app.bin --port 8080
```

### Lua Library API

```lua
local lc = dofile("/bin/lc")

local packed = lc.compress(rawCode)
if lc.isCompressed(packed) then
    local original = lc.decompress(packed)
end
```

---

## 2. `ar` (Archive Utility)

**Purpose:** Creates, inspects, and extracts standard **UNIX `ar` (`!<arch>\n`)** binary archives (`.a`) to bundle multiple `.lua` libraries or modules into a single file.

### Synopsis

```text
ar <flags> <archive.a> [files...]
```

### Flags

| Flag | Description |
| :--- | :--- |
| `r` | Insert or replace specified files in the archive. Creates the archive if it does not exist. |
| `t` | List the contents of the archive. |
| `x` | Extract all files (or only specified files) into the current working directory. |
| `d` | Delete specified files from the archive. |
| `v` | Verbose output (prints filenames, permissions `mode`, `uid`/`gid`, and byte sizes). |
| `c` | Create the archive silently (suppresses the `ar: creating ...` notice). |
| `s` | Symbol index flag (accepted for Linux CLI compatibility). |
| `y` | Automatically overwrite existing files without prompting and suppress all console output. |

### Key Features

* **Linux Compatibility:** Uses standard 60-byte headers with 2-byte alignment padding, making `.a` archives compatible with GNU/BSD `ar`.
* **Extended Filenames:** Automatically uses BSD-style `#1/<length>` headers when filenames exceed 15 characters or contain spaces.
* **Metadata Preservation:** Preserves and restores VFS file permissions (`chmod`) during archiving and extraction.

### Usage Examples

```text
# Create or update a library archive with verbose output
ar rcv libcore.a fs.lua task.lua net.lua

# List archive contents with permissions and file sizes
ar tv libcore.a

# Extract a specific script from an archive
ar x libcore.a task.lua

# Silently extract all files and overwrite existing ones (ideal for build scripts)
ar xy libcore.a

# Remove a module from an archive
ar dv libcore.a net.lua
```

### Lua Library API

```lua
local ar = dofile("/bin/ar")

-- Parse binary archive data into a table of file entries
local entries, err = ar.readArchive(binaryData)

-- Serialize a table of file entries back into .a binary format
local newArchiveData = ar.buildArchive(entries)
```
