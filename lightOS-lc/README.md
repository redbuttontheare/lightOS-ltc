# lightOS-lc
## This is lua compressor for lightOS
## By redbuttontheare

## Install
```lua
pkg install ltc
```
## 1. `ar` (Archive Utility)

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
* **Extended Filenames:** Names longer than 15 characters are stored in a GNU-style `//` name table; BSD `#1/<length>` headers can also be read.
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
local ar = dofile("/lib/ar.lua")

-- Parse binary archive data into a table of file entries
local entries, err = ar.readArchive(binaryData)

-- Serialize a table of file entries back into .a binary format
local newArchiveData = ar.buildArchive(entries)
```