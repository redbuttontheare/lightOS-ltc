LARC-RLE
ltc:
 .var/ltc/ltc.txt:
  This package currently contains:
  	lightOS lua compressor by redbuttontheare | 0.2
  	lightOS shell tools by redbuttontheare | v1.0
  
 bin/ar:
  -- /bin/ar - Standard UNIX 'ar' archive utility for lightOS (ltc)
  local args = { ... }
  
  local MAGIC = "!<arch>\n"
  local HEADER_SIZE = 60
  
  local function padRight(str, len)
 if #str >= len then

 return str:sub(1, len)
 end
 return str .. string.rep(" ", len - #str)
  end
  
  local function trimRight(str)
 return (str:gsub("%s+$", ""))
  end
  
  local function parseMode(modeStr)
 return tonumber(trimRight(modeStr), 8) or 420 -- 0644 default
  end
  
  local function formatMode(mode)
 if type(mode) == "number" then

 return string.format("%o", mode)
 end
 return "100644"
  end
  
  -- Read and parse all entries from an archive binary string
  local function readArchive(data)
 if data:sub(1, #MAGIC) ~= MAGIC then

 return nil, "File format not recognized (missing !<arch> header)"
 end
  
 local entries = {}
 local pos = #MAGIC + 1
 local len = #data
  
 while pos + HEADER_SIZE - 1 <= len do

 local rawName = data:sub(pos, pos + 15)

 local mtime   = tonumber(trimRight(data:sub(pos + 16, pos + 27))) or 0

 local uid = tonumber(trimRight(data:sub(pos + 28, pos + 33))) or 0

 local gid = tonumber(trimRight(data:sub(pos + 34, pos + 39))) or 0

 local mode = parseMode(data:sub(pos + 40, pos + 47))

 local size = tonumber(trimRight(data:sub(pos + 48, pos + 57))) or 0

 local fmag = data:sub(pos + 58, pos + 59)
  

 if fmag ~= "`\n" then
 return nil, "Malformed archive header at offset " .. pos

 end
  

 pos = pos + HEADER_SIZE
  

 local name = trimRight(rawName)

 local contentSize = size
  

 -- Support BSD-style extended filenames (#1/len)

 if name:sub(1, 3) == "#1/" then
 local nameLen = tonumber(name:sub(4)) or 0
 name = data:sub(pos, pos + nameLen - 1):gsub("%z+$", "")
 pos = pos + nameLen
 contentSize = size - nameLen

 else
 -- Strip trailing slash used in SysV/GNU format
 name = name:gsub("/$", "")

 end
  

 local content = data:sub(pos, pos + contentSize - 1)

 pos = pos + contentSize
  

 -- 2-byte alignment padding

 if (size % 2) == 1 and pos <= len then
 pos = pos + 1

 end
  

 entries[#entries + 1] = {
 name = name,
 mtime = mtime,
 uid = uid,
 gid = gid,
 mode = mode,
 content = content

 }
 end
  
 return entries
  end
  
  -- Serialize entries list into standard UNIX 'ar' binary format
  local function buildArchive(entries)
 local out = { MAGIC }
  
 for _, entry in ipairs(entries) do

 local name = fs.getName(entry.name)

 local content = entry.content

 local headerName

 local payload

 local totalSize
  

 -- Use extended #1/ format if filename > 15 chars or contains spaces

 if #name > 15 or name:find(" ") then
 local paddedName = name
 if (#paddedName % 2) == 1 then
 paddedName = paddedName .. "\0"
 end
 headerName = padRight("#1/" .. tostring(#paddedName), 16)
 payload = paddedName .. content
 totalSize = #payload

 else
 headerName = padRight(name .. "/", 16)
 payload = content
 totalSize = #content

 end
  

 local mtimeStr = padRight(tostring(entry.mtime or math.floor(os.epoch("utc") / 1000)), 12)

 local uidStr   = padRight(tostring(entry.uid or 0), 6)

 local gidStr   = padRight(tostring(entry.gid or 0), 6)

 local modeStr  = padRight(formatMode(entry.mode), 8)

 local sizeStr  = padRight(tostring(totalSize), 10)

 local fmag = "`\n"
  

 out[#out + 1] = headerName .. mtimeStr .. uidStr .. gidStr .. modeStr .. sizeStr .. fmag

 out[#out + 1] = payload
  

 if (totalSize % 2) == 1 then
 out[#out + 1] = "\n"

 end
 end
  
 return table.concat(out)
  end
  
  local function printUsage()
 print("Usage: ar <flags> <archive.a> [files...]")
 print("Flags:")
 print("  r   Insert/replace files in archive")
 print("  t   List contents of archive")
 print("  x   Extract files from archive")
 print("  d   Delete files from archive")
 print("  v   Verbose output")
 print("  c   Create archive silently")
 print("  y   Overwrite files automatically & suppress output")
 print("Example: ar xy libcore.a")
  end
  
  -- Export as library if loaded via dofile("/bin/ar")
  if #args == 0 and debug and debug.getinfo(2) then
 return {

 readArchive = readArchive,

 buildArchive = buildArchive
 }
  end
  
  if #args < 2 then
 printUsage()
 return
  end
  
  local rawFlags = args[1]:gsub("^%-", "")
  local archivePath = shell and shell.resolve(args[2]) or args[2]
  
  local op = nil
  local verbose = false
  local silentCreate = false
  local autoYes = false
  
  for i = 1, #rawFlags do
 local c = rawFlags:sub(i, i)
 if c == "r" or c == "t" or c == "x" or c == "d" then

 op = c
 elseif c == "v" then

 verbose = true
 elseif c == "c" then

 silentCreate = true
 elseif c == "y" then

 autoYes = true
 elseif c == "s" then

 -- Symbol index flag accepted for Linux CLI compatibility
 end
  end
  
  -- Suppress all informational output when -y is active
  if autoYes then
 verbose = false
 silentCreate = true
  end
  
  if not op then
 if not autoYes then

 printError("ar: no operation specified (use r, t, x, or d)")
 end
 return
  end
  
  -- Load existing archive if available
  local entries = {}
  if fs.exists(archivePath) then
 local f = fs.open(archivePath, "rb")
 if not f then

 if not autoYes then
 printError("ar: cannot open " .. archivePath)

 end

 return
 end
 local data = f.readAll()
 f.close()
  
 local parsed, err = readArchive(data)
 if not parsed then

 if not autoYes then
 printError("ar: " .. tostring(err))

 end

 return
 end
 entries = parsed
  elseif op ~= "r" then
 if not autoYes then

 printError("ar: " .. archivePath .. ": No such file")
 end
 return
  elseif not silentCreate then
 print("ar: creating " .. archivePath)
  end
  
  -- Execute operation
  if op == "t" then
 if not autoYes then

 for _, entry in ipairs(entries) do
 if verbose then
 print(string.format("%o %d/%d %6d %s", entry.mode, entry.uid, entry.gid, #entry.content, entry.name))
 else
 print(entry.name)
 end

 end
 end
  
  elseif op == "x" then
 local filter = {}
 local hasFilter = false
 for i = 3, #args do

 filter[args[i]] = true

 hasFilter = true
 end
  
 for _, entry in ipairs(entries) do

 if not hasFilter or filter[entry.name] then
 local outPath = shell and shell.resolve(entry.name) or entry.name
 local canWrite = true
  
 if fs.exists(outPath) and not autoYes then
 write("ar: overwrite '" .. entry.name .. "'? [y/N/a]: ")
 local ans = read():lower()
 if ans == "a" then
 autoYes = true
 verbose = false
 elseif ans ~= "y" and ans ~= "yes" then
 canWrite = false
 end
 end
  
 if canWrite then
 local f = fs.open(outPath, "wb")
 if f then
 f.write(entry.content)
 f.close()
 if fs.chmod and entry.mode then
 pcall(fs.chmod, outPath, entry.mode)
 end
 if verbose then
 print("x - " .. entry.name)
 end
 elseif not autoYes then
 printError("ar: failed to write " .. entry.name)
 end
 end

 end
 end
  
  elseif op == "r" then
 if #args < 3 then

 if not autoYes then
 printError("ar: no input files specified")

 end

 return
 end
  
 local entryMap = {}
 for idx, entry in ipairs(entries) do

 entryMap[entry.name] = idx
 end
  
 for i = 3, #args do

 local filePath = shell and shell.resolve(args[i]) or args[i]

 if not fs.exists(filePath) or fs.isDir(filePath) then
 if not autoYes then
 printError("ar: " .. args[i] .. ": No such file")
 end
 return

 end
  

 local f = fs.open(filePath, "rb")

 local content = f.readAll()

 f.close()
  

 local baseName = fs.getName(filePath)

 local stat = fs.stat and fs.stat(filePath) or {}

 local newEntry = {
 name = baseName,
 mtime = stat.mtime or math.floor(os.epoch("utc") / 1000),
 uid = stat.uid or 0,
 gid = stat.gid or 0,
 mode = stat.mode or 420,
 content = content

 }
  

 if entryMap[baseName] then
 entries[entryMap[baseName]] = newEntry
 if verbose then print("r - " .. baseName) end

 else
 entries[#entries + 1] = newEntry
 entryMap[baseName] = #entries
 if verbose then print("a - " .. baseName) end

 end
 end
  
 local binary = buildArchive(entries)
 local fOut = fs.open(archivePath, "wb")
 if not fOut then

 if not autoYes then
 printError("ar: cannot write " .. archivePath)

 end

 return
 end
 fOut.write(binary)
 fOut.close()
  
  elseif op == "d" then
 local toDelete = {}
 for i = 3, #args do

 toDelete[args[i]] = true
 end
  
 local kept = {}
 for _, entry in ipairs(entries) do

 if toDelete[entry.name] then
 if verbose then print("d - " .. entry.name) end

 else
 kept[#kept + 1] = entry

 end
 end
  
 local binary = buildArchive(kept)
 local fOut = fs.open(archivePath, "wb")
 if fOut then

 fOut.write(binary)

 fOut.close()
 end
  end
  
 bin/find:
  -- /lightOS/bin/find.lua (ltc)
  local args = { ... }
  
  local function printUsage()
 print("Usage: find [path] [-name pattern] [-type f|d]")
  end
  
  local startPath = "."
  local namePattern = nil
  local typeFilter = nil
  
  local i = 1
  while i <= #args do
 local arg = args[i]
 if arg == "-h" or arg == "--help" then

 printUsage()

 return
 elseif arg == "-name" then

 i = i + 1

 namePattern = args[i]
 elseif arg == "-type" then

 i = i + 1

 typeFilter = args[i]
 elseif not arg:match("^%-") then

 startPath = arg
 end
 i = i + 1
  end
  
  local function globToLuaPattern(glob)
 local p = glob:gsub("([%^%$%(%)%%%.%[%]%+%-])", "%%%1")
 p = p:gsub("%*", ".*"):gsub("%?", ".")
 return "^" .. p .. "$"
  end
  
  local luaPattern = namePattern and globToLuaPattern(namePattern) or nil
  
  local function resolvePath(p)
 if p:sub(1, 1) == "/" then return fs.combine("", p) end
 local cwd = shell and shell.dir() or ""
 return fs.combine(cwd, p)
  end
  
  local root = resolvePath(startPath)
  if not fs.exists(root) then
 printError("find: '" .. startPath .. "': No such file or directory")
 return
  end
  
  local function scan(currentPath, displayPath)
 local isDir = fs.isDir(currentPath)
 local name = fs.getName(currentPath)
  
 local typeMatch = (not typeFilter)

 or (typeFilter == "d" and isDir)

 or (typeFilter == "f" and not isDir)
  
 local nameMatch = (not luaPattern) or (name:match(luaPattern) ~= nil)
  
 if typeMatch and nameMatch then

 print(displayPath == "" and "/" or displayPath)
 end
  
 if isDir then

 local ok, list = pcall(fs.list, currentPath)

 if ok and list then
 table.sort(list)
 for _, item in ipairs(list) do
 local nextReal = fs.combine(currentPath, item)
 local nextDisp = (displayPath == "/" or displayPath == "")
 and ("/" .. item)
 or (displayPath .. "/" .. item)
 scan(nextReal, nextDisp)
 end

 end
 end
  end
  
  local initialDisplay = (startPath == "." or startPath == "./") and "." or startPath
  scan(root, initialDisplay)
  
 bin/grep:
  -- /lightOS/bin/grep.lua (ltc)
  local args = { ... }
  
  local function printUsage()
 print("Usage: grep [-rinvF] <pattern> <file_or_dir> [...]")
  end
  
  local recursive = false
  local ignoreCase = false
  local showLineNum = false
  local invertMatch = false
  local fixedStrings = false
  local positional = {}
  
  for _, arg in ipairs(args) do
 if arg == "-h" or arg == "--help" then

 printUsage()

 return
 elseif arg:sub(1, 1) == "-" and #arg > 1 then

 for c in arg:sub(2):gmatch(".") do
 if c == "r" then recursive = true
 elseif c == "i" then ignoreCase = true
 elseif c == "n" then showLineNum = true
 elseif c == "v" then invertMatch = true
 elseif c == "F" then fixedStrings = true
 else
 printError("grep: invalid option -- '" .. c .. "'")
 return
 end

 end
 else

 table.insert(positional, arg)
 end
  end
  
  if #positional < 2 then
 printError("grep: missing pattern or target operand")
 printUsage()
 return
  end
  
  local rawPattern = positional[1]
  local targets = {}
  for i = 2, #positional do
 table.insert(targets, positional[i])
  end
  
  local function escapeLuaPattern(str)
 return str:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
  end
  
  local searchPattern = fixedStrings and escapeLuaPattern(rawPattern) or rawPattern
  if ignoreCase then
 searchPattern = searchPattern:lower()
  end
  
  local function resolvePath(p)
 if p:sub(1, 1) == "/" then return fs.combine("", p) end
 local cwd = shell and shell.dir() or ""
 return fs.combine(cwd, p)
  end
  
  local isColor = term.isColor and term.isColor()
  local function setColor(c)
 if isColor then term.setTextColor(c) end
  end
  
  local showFilename = (#targets > 1) or recursive
  
  local function searchFile(realPath, displayPath)
 local h = fs.open(realPath, "r")
 if not h then

 printError("grep: " .. displayPath .. ": Permission denied")

 return
 end
  
 local lineNum = 0
 while true do

 local line = h.readLine()

 if not line then break end

 lineNum = lineNum + 1
  

 local hay = ignoreCase and line:lower() or line

 local ok, s, e = pcall(string.find, hay, searchPattern)

 if not ok then
 h.close()
 printError("grep: invalid pattern: " .. tostring(s))
 os.exit()

 end
  

 local matched = (s ~= nil)

 if invertMatch then matched = not matched end
  

 if matched then
 if showFilename then
 setColor(colors.magenta)
 term.write(displayPath)
 setColor(colors.cyan)
 term.write(":")
 end
 if showLineNum then
 setColor(colors.lime)
 term.write(tostring(lineNum))
 setColor(colors.cyan)
 term.write(":")
 end
  
 setColor(colors.white)
 if not invertMatch and s and e and isColor then
 term.write(line:sub(1, s - 1))
 setColor(colors.red)
 term.write(line:sub(s, e))
 setColor(colors.white)
 print(line:sub(e + 1))
 else
 print(line)
 end

 end
 end
 h.close()
  end
  
  local function processTarget(realPath, displayPath)
 if not fs.exists(realPath) then

 printError("grep: " .. displayPath .. ": No such file or directory")

 return
 end
  
 if fs.isDir(realPath) then

 if not recursive then
 printError("grep: " .. displayPath .. ": Is a directory")
 return

 end

 local ok, list = pcall(fs.list, realPath)

 if ok and list then
 table.sort(list)
 for _, item in ipairs(list) do
 if item:sub(1, 1) ~= "." then
 local nextReal = fs.combine(realPath, item)
 local nextDisp = (displayPath == "/" or displayPath == "")
 and ("/" .. item)
 or (displayPath .. "/" .. item)
 processTarget(nextReal, nextDisp)
 end
 end

 end
 else

 searchFile(realPath, displayPath)
 end
  end
  
  for _, t in ipairs(targets) do
 processTarget(resolvePath(t), t)
  end
  
 bin/hexdump:
  -- /lightOS/bin/hexdump.lua (ltc)
  local args = { ... }
  
  local function printUsage()
 print("Usage: hexdump [-n length] [-s offset] <file>")
  end
  
  local maxLen = math.huge
  local skipOffset = 0
  local targetFile = nil
  
  local i = 1
  while i <= #args do
 local arg = args[i]
 if arg == "-h" or arg == "--help" then

 printUsage()

 return
 elseif arg == "-n" then

 i = i + 1

 maxLen = tonumber(args[i]) or math.huge
 elseif arg == "-s" then

 i = i + 1

 skipOffset = tonumber(args[i]) or 0
 elseif arg == "-C" then

 -- Canonical hex+ASCII display (enabled by default)
 elseif not arg:match("^%-") then

 targetFile = arg
 else

 printError("hexdump: invalid option -- '" .. arg .. "'")

 return
 end
 i = i + 1
  end
  
  if not targetFile then
 printError("hexdump: missing file operand")
 printUsage()
 return
  end
  
  local function resolvePath(p)
 if p:sub(1, 1) == "/" then return fs.combine("", p) end
 local cwd = shell and shell.dir() or ""
 return fs.combine(cwd, p)
  end
  
  local realPath = resolvePath(targetFile)
  if not fs.exists(realPath) then
 printError("hexdump: " .. targetFile .. ": No such file")
 return
  elseif fs.isDir(realPath) then
 printError("hexdump: " .. targetFile .. ": Is a directory")
 return
  end
  
  local h = fs.open(realPath, "rb")
  if not h then
 printError("hexdump: " .. targetFile .. ": Permission denied")
 return
  end
  
  local data = h.readAll() or ""
  h.close()
  
  local totalSize = #data
  if skipOffset > 0 then
 if skipOffset >= totalSize then

 print(string.format("%08x", totalSize))

 return
 end
 data = data:sub(skipOffset + 1)
  end
  
  if maxLen < #data then
 data = data:sub(1, maxLen)
  end
  
  local isColor = term.isColor and term.isColor()
  local function setColor(c)
 if isColor then term.setTextColor(c) end
  end
  
  local width = 16
  local len = #data
  
  for offset = 0, len - 1, width do
 local currentAddr = skipOffset + offset
 local chunk = data:sub(offset + 1, offset + width)
  
 -- Адреса (зміщення)
 setColor(colors.cyan)
 term.write(string.format("%08x  ", currentAddr))
  
 -- Шістнадцяткові байти
 setColor(colors.white)
 local hexParts = {}
 local asciiParts = {}
  
 for j = 1, width do

 if j <= #chunk then
 local b = chunk:byte(j)
 table.insert(hexParts, string.format("%02x", b))
 if b >= 32 and b <= 126 then
 table.insert(asciiParts, string.char(b))
 else
 table.insert(asciiParts, ".")
 end

 else
 table.insert(hexParts, "  ")

 end
  

 if j == 8 then
 table.insert(hexParts, "") -- додатковий пробіл посередині

 end
 end
  
 term.write(table.concat(hexParts, " ") .. "  ")
  
 -- ASCII-представлення
 setColor(colors.lightGray)
 print("|" .. table.concat(asciiParts) .. "|")
  end
  
  setColor(colors.cyan)
  print(string.format("%08x", skipOffset + len))
  setColor(colors.white)
  
 bin/lc:
  -- /bin/lc - Lossless Lua Compressor & Runner
  local args = { ... }
  
  local HEADER = "#!/bin/lc\nLCZ1"
  local WINDOW_SIZE = 4095
  local MIN_MATCH = 3
  local MAX_MATCH = 18
  
  -- Fast LZSS compression (preserves comments and exact formatting)
  local function compress(data)
 local out = { HEADER }
 local len = #data
 local pos = 1
 local hashmap = {}
  
 local char = string.char
 local byte = string.byte
 local sub = string.sub
 local band = bit32.band
 local rshift = bit32.rshift
 local lshift = bit32.lshift
 local bor = bit32.bor
  
 while pos <= len do

 local flags = 0

 local block = {}
  

 for bit = 0, 7 do
 if pos > len then break end
  
 local bestLen = 0
 local bestDist = 0
  
 if pos + MIN_MATCH <= len then
 local h = bor(
 lshift(byte(data, pos), 16),
 lshift(byte(data, pos + 1), 8),
 byte(data, pos + 2)
 )
 local candidates = hashmap[h]
 if candidates then
 for i = #candidates, 1, -1 do
 local cand = candidates[i]
 local dist = pos - cand
 if dist > WINDOW_SIZE then
 table.remove(candidates, i)
 else
 local matchLen = 0
 local maxPossible = math.min(MAX_MATCH, len - pos + 1)
 while matchLen < maxPossible and byte(data, cand + matchLen) == byte(data, pos + matchLen) do
" matchLen = matchLen + 1
 end
 if matchLen > bestLen then
" bestLen = matchLen
" bestDist = dist
" if bestLen == MAX_MATCH then break end
 end
 end
 end
 else
 candidates = {}
 hashmap[h] = candidates
 end
 candidates[#candidates + 1] = pos
 end
  
 if bestLen >= MIN_MATCH then
 flags = bor(flags, lshift(1, bit))
 local packed = bor(lshift(bestDist, 4), bestLen - MIN_MATCH)
 block[#block + 1] = char(rshift(packed, 8), band(packed, 0xFF))
 pos = pos + bestLen
 else
 block[#block + 1] = sub(data, pos, pos)
 pos = pos + 1
 end

 end
  

 out[#out + 1] = char(flags) .. table.concat(block)
  

 -- Yield periodically on huge files to prevent CC:Tweaked timeout

 if pos % 32768 < 64 then
 os.queueEvent("lc_yield")
 os.pullEvent("lc_yield")

 end
 end
  
 return table.concat(out)
  end
  
  -- Fast LZSS decompression
  local function decompress(comp)
 local out = {}
 local outLen = 0
 local pos = #HEADER + 1
 local len = #comp
  
 local byte = string.byte
 local sub = string.sub
 local band = bit32.band
 local rshift = bit32.rshift
 local lshift = bit32.lshift
 local bor = bit32.bor
  
 while pos <= len do

 local flags = byte(comp, pos)

 pos = pos + 1
  

 for bit = 0, 7 do
 if pos > len then break end
  
 if band(flags, lshift(1, bit)) ~= 0 then
 local b1, b2 = byte(comp, pos, pos + 1)
 pos = pos + 2
 local packed = bor(lshift(b1, 8), b2)
 local dist = rshift(packed, 4)
 local matchLen = band(packed, 0x0F) + MIN_MATCH
  
 local startIdx = outLen - dist + 1
 for i = 0, matchLen - 1 do
 outLen = outLen + 1
 out[outLen] = out[startIdx + i]
 end
 else
 outLen = outLen + 1
 out[outLen] = sub(comp, pos, pos)
 pos = pos + 1
 end

 end
 end
  
 return table.concat(out)
  end
  
  local function isCompressed(content)
 return content:sub(1, #HEADER) == HEADER
  end
  
  local function printUsage()
 print("Usage:")
 print("  lc -c <input> [output]   Compress file")
 print("  lc -d <input> [output]   Decompress file")
 print("  lc <script> [args...] Run compressed/plain script")
  end
  
  -- CLI handling
  if #args == 0 then
 printUsage()
 return
  end
  
  local mode = args[1]
  
  if mode == "-c" or mode == "--compress" then
 local inPath = args[2]
 local outPath = args[3] or inPath
 if not inPath or not fs.exists(inPath) or fs.isDir(inPath) then

 printError("Error: Input file not found.")

 return
 end
  
 local f = fs.open(inPath, "rb")
 if not f then

 printError("Error: Cannot open input file.")

 return
 end
 local raw = f.readAll()
 f.close()
  
 if isCompressed(raw) then

 print("File is already compressed.")

 return
 end
  
 local t0 = os.epoch("utc")
 local packed = compress(raw)
 local dt = (os.epoch("utc") - t0) / 1000
  
 local fOut = fs.open(outPath, "wb")
 if not fOut then

 printError("Error: Cannot write output file.")

 return
 end
 fOut.write(packed)
 fOut.close()
  
 local ratio = #raw > 0 and math.floor((1 - #packed / #raw) * 100) or 0
 print(string.format("Compressed in %.2fs: %d -> %d bytes (-%d%%)", dt, #raw, #packed, ratio))
  
  elseif mode == "-d" or mode == "--decompress" then
 local inPath = args[2]
 local outPath = args[3] or inPath
 if not inPath or not fs.exists(inPath) or fs.isDir(inPath) then

 printError("Error: Input file not found.")

 return
 end
  
 local f = fs.open(inPath, "rb")
 if not f then

 printError("Error: Cannot open input file.")

 return
 end
 local packed = f.readAll()
 f.close()
  
 if not isCompressed(packed) then

 print("File is not compressed with lc.")

 return
 end
  
 local raw = decompress(packed)
 local fOut = fs.open(outPath, "wb")
 if not fOut then

 printError("Error: Cannot write output file.")

 return
 end
 fOut.write(raw)
 fOut.close()
  
 print(string.format("Decompressed: %d -> %d bytes", #packed, #raw))
  
  else
 -- Execution mode: lc <file> [script_args...]
 local scriptPath = mode
 if not fs.exists(scriptPath) or fs.isDir(scriptPath) then

 printError("Error: Script not found -> " .. tostring(scriptPath))

 return
 end
  
 local f = fs.open(scriptPath, "rb")
 if not f then

 printError("Error: Cannot open script -> " .. tostring(scriptPath))

 return
 end
 local content = f.readAll()
 f.close()
  
 local code = isCompressed(content) and decompress(content) or content
  
 -- Execution environment with transparent loadfile/dofile for compressed modules
 local execEnv = setmetatable({}, { __index = _ENV })
  
 execEnv.loadfile = function(path, loadMode, env)

 local lf = fs.open(path, "rb")

 if not lf then
 return nil, "Cannot open " .. tostring(path)

 end

 local data = lf.readAll()

 lf.close()

 if isCompressed(data) then
 data = decompress(data)

 end

 return load(data, "@" .. path, loadMode or "t", env or execEnv)
 end
  
 execEnv.dofile = function(path)

 local fn, err = execEnv.loadfile(path)

 if not fn then
 error(err, 2)

 end

 return fn()
 end
  
 local fn, err = load(code, "@" .. scriptPath, "t", execEnv)
 if not fn then

 printError("Syntax error: " .. tostring(err))

 return
 end
  
 local scriptArgs = {}
 for i = 2, #args do

 scriptArgs[#scriptArgs + 1] = args[i]
 end
  
 local ok, runErr = pcall(fn, table.unpack(scriptArgs))
 if not ok then

 printError(tostring(runErr))
 end
  end
  
 bin/tree:
  -- /lightOS/bin/tree.lua (ltc)
  local args = { ... }
  
  local target = "."
  local maxDepth = math.huge
  local showHidden = false
  
  local i = 1
  while i <= #args do
 local arg = args[i]
 if arg == "-h" or arg == "--help" then

 print("Usage: tree [-a] [-L level] [directory]")

 return
 elseif arg == "-a" then

 showHidden = true
 elseif arg == "-L" then

 i = i + 1

 maxDepth = tonumber(args[i]) or math.huge
 elseif not arg:match("^%-") then

 target = arg
 end
 i = i + 1
  end
  
  local function resolvePath(p)
 if p:sub(1, 1) == "/" then return fs.combine("", p) end
 local cwd = shell and shell.dir() or ""
 return fs.combine(cwd, p)
  end
  
  local root = resolvePath(target)
  if not fs.exists(root) or not fs.isDir(root) then
 printError("tree: '" .. target .. "': Not a directory")
 return
  end
  
  local dirCount, fileCount = 0, 0
  local isColor = term.isColor and term.isColor()
  
  local function setColor(c)
 if isColor then term.setTextColor(c) end
  end
  
  print(target)
  
  local function drawTree(path, prefix, depth)
 if depth >= maxDepth then return end
  
 local ok, rawList = pcall(fs.list, path)
 if not ok or not rawList then return end
  
 local list = {}
 for _, name in ipairs(rawList) do

 if showHidden or name:sub(1, 1) ~= "." then
 table.insert(list, name)

 end
 end
 table.sort(list)
  
 for idx, name in ipairs(list) do

 local isLast = (idx == #list)

 local connector = isLast and "`-- " or "|-- "

 local fullPath = fs.combine(path, name)

 local isDir = fs.isDir(fullPath)
  

 setColor(colors.lightGray)

 term.write(prefix .. connector)
  

 if isDir then
 dirCount = dirCount + 1
 setColor(colors.cyan)
 print(name .. "/")
 local nextPrefix = prefix .. (isLast and " " or "|   ")
 drawTree(fullPath, nextPrefix, depth + 1)

 else
 fileCount = fileCount + 1
 setColor(colors.white)
 print(name)

 end
 end
  end
  
  drawTree(root, "", 0)
  setColor(colors.white)
  print(string.format("\n%d directories, %d files", dirCount, fileCount))
  
 bin/wc:
  -- /lightOS/bin/wc.lua (ltc)
  local args = { ... }
  
  local showLines, showWords, showBytes = false, false, false
  local files = {}
  
  for _, arg in ipairs(args) do
 if arg == "-h" or arg == "--help" then

 print("Usage: wc [-l] [-w] [-c] <file1> [file2 ...]")

 return
 elseif arg:sub(1, 1) == "-" and #arg > 1 then

 for c in arg:sub(2):gmatch(".") do
 if c == "l" then showLines = true
 elseif c == "w" then showWords = true
 elseif c == "c" then showBytes = true
 else
 printError("wc: invalid option -- '" .. c .. "'")
 return
 end

 end
 else

 table.insert(files, arg)
 end
  end
  
  if #files == 0 then
 printError("wc: missing file operand")
 return
  end
  
  -- Якщо прапорці не вказані, виводимо все (як у GNU wc)
  if not (showLines or showWords or showBytes) then
 showLines, showWords, showBytes = true, true, true
  end
  
  local function resolvePath(p)
 if p:sub(1, 1) == "/" then return fs.combine("", p) end
 local cwd = shell and shell.dir() or ""
 return fs.combine(cwd, p)
  end
  
  local function formatStats(l, w, c, name)
 local out = {}
 if showLines then table.insert(out, string.format("%4d", l)) end
 if showWords then table.insert(out, string.format("%5d", w)) end
 if showBytes then table.insert(out, string.format("%6d", c)) end
 table.insert(out, name)
 print(table.concat(out, " "))
  end
  
  local totalL, totalW, totalC = 0, 0, 0
  
  for _, file in ipairs(files) do
 local realPath = resolvePath(file)
 if not fs.exists(realPath) then

 printError("wc: " .. file .. ": No such file")
 elseif fs.isDir(realPath) then

 printError("wc: " .. file .. ": Is a directory")
 else

 local h = fs.open(realPath, "r")

 if h then
 local content = h.readAll() or ""
 h.close()
  
 local bytes = #content
 local lines = 0
 for _ in content:gmatch("\n") do
 lines = lines + 1
 end
 if bytes > 0 and content:sub(-1) ~= "\n" then
 lines = lines + 1
 end
  
 local words = 0
 for _ in content:gmatch("%S+") do
 words = words + 1
 end
  
 totalL = totalL + lines
 totalW = totalW + words
 totalC = totalC + bytes
  
 formatStats(lines, words, bytes, file)

 else
 printError("wc: " .. file .. ": Permission denied")

 end
 end
  end
  
  if #files > 1 then
 formatStats(totalL, totalW, totalC, "total")
  end
  
 package.cfg:
  name=ltc
  ver=1.0
  author=redbuttontheare
  