LARC-RAW
lua-compressor:
 bin/lc:
  -- /bin/lc - Lossless Lua Compressor & Runner
  local args = { ... }
  
  local HEADER = "#!/bin/lc\nLCZ1"
  local WINDOW_SIZE = 4095
  local MIN_MATCH = 3
  local MAX_MATCH = 18
  
  -- Fast LZSS compression (preserves comments and exact formatting)
  local function compress(data)
      local out = { HEADER }
      local len = #data
      local pos = 1
      local hashmap = {}
  
      local char = string.char
      local byte = string.byte
      local sub = string.sub
      local band = bit32.band
      local rshift = bit32.rshift
      local lshift = bit32.lshift
      local bor = bit32.bor
  
      while pos <= len do
          local flags = 0
          local block = {}
  
          for bit = 0, 7 do
              if pos > len then break end
  
              local bestLen = 0
              local bestDist = 0
  
              if pos + MIN_MATCH <= len then
                  local h = bor(
                      lshift(byte(data, pos), 16),
                      lshift(byte(data, pos + 1), 8),
                      byte(data, pos + 2)
                  )
                  local candidates = hashmap[h]
                  if candidates then
                      for i = #candidates, 1, -1 do
                          local cand = candidates[i]
                          local dist = pos - cand
                          if dist > WINDOW_SIZE then
                              table.remove(candidates, i)
                          else
                              local matchLen = 0
                              local maxPossible = math.min(MAX_MATCH, len - pos + 1)
                              while matchLen < maxPossible and byte(data, cand + matchLen) == byte(data, pos + matchLen) do
                                  matchLen = matchLen + 1
                              end
                              if matchLen > bestLen then
                                  bestLen = matchLen
                                  bestDist = dist
                                  if bestLen == MAX_MATCH then break end
                              end
                          end
                      end
                  else
                      candidates = {}
                      hashmap[h] = candidates
                  end
                  candidates[#candidates + 1] = pos
              end
  
              if bestLen >= MIN_MATCH then
                  flags = bor(flags, lshift(1, bit))
                  local packed = bor(lshift(bestDist, 4), bestLen - MIN_MATCH)
                  block[#block + 1] = char(rshift(packed, 8), band(packed, 0xFF))
                  pos = pos + bestLen
              else
                  block[#block + 1] = sub(data, pos, pos)
                  pos = pos + 1
              end
          end
  
          out[#out + 1] = char(flags) .. table.concat(block)
  
          -- Yield periodically on huge files to prevent CC:Tweaked timeout
          if pos % 32768 < 64 then
              os.queueEvent("lc_yield")
              os.pullEvent("lc_yield")
          end
      end
  
      return table.concat(out)
  end
  
  -- Fast LZSS decompression
  local function decompress(comp)
      local out = {}
      local outLen = 0
      local pos = #HEADER + 1
      local len = #comp
  
      local byte = string.byte
      local sub = string.sub
      local band = bit32.band
      local rshift = bit32.rshift
      local lshift = bit32.lshift
      local bor = bit32.bor
  
      while pos <= len do
          local flags = byte(comp, pos)
          pos = pos + 1
  
          for bit = 0, 7 do
              if pos > len then break end
  
              if band(flags, lshift(1, bit)) ~= 0 then
                  local b1, b2 = byte(comp, pos, pos + 1)
                  pos = pos + 2
                  local packed = bor(lshift(b1, 8), b2)
                  local dist = rshift(packed, 4)
                  local matchLen = band(packed, 0x0F) + MIN_MATCH
  
                  local startIdx = outLen - dist + 1
                  for i = 0, matchLen - 1 do
                      outLen = outLen + 1
                      out[outLen] = out[startIdx + i]
                  end
              else
                  outLen = outLen + 1
                  out[outLen] = sub(comp, pos, pos)
                  pos = pos + 1
              end
          end
      end
  
      return table.concat(out)
  end
  
  local function isCompressed(content)
      return content:sub(1, #HEADER) == HEADER
  end
  
  local function printUsage()
      print("Usage:")
      print("  lc -c <input> [output]   Compress file")
      print("  lc -d <input> [output]   Decompress file")
      print("  lc <script> [args...]    Run compressed/plain script")
  end
  
  -- CLI handling
  if #args == 0 then
      printUsage()
      return
  end
  
  local mode = args[1]
  
  if mode == "-c" or mode == "--compress" then
      local inPath = args[2]
      local outPath = args[3] or inPath
      if not inPath or not fs.exists(inPath) or fs.isDir(inPath) then
          printError("Error: Input file not found.")
          return
      end
  
      local f = fs.open(inPath, "rb")
      if not f then
          printError("Error: Cannot open input file.")
          return
      end
      local raw = f.readAll()
      f.close()
  
      if isCompressed(raw) then
          print("File is already compressed.")
          return
      end
  
      local t0 = os.epoch("utc")
      local packed = compress(raw)
      local dt = (os.epoch("utc") - t0) / 1000
  
      local fOut = fs.open(outPath, "wb")
      if not fOut then
          printError("Error: Cannot write output file.")
          return
      end
      fOut.write(packed)
      fOut.close()
  
      local ratio = #raw > 0 and math.floor((1 - #packed / #raw) * 100) or 0
      print(string.format("Compressed in %.2fs: %d -> %d bytes (-%d%%)", dt, #raw, #packed, ratio))
  
  elseif mode == "-d" or mode == "--decompress" then
      local inPath = args[2]
      local outPath = args[3] or inPath
      if not inPath or not fs.exists(inPath) or fs.isDir(inPath) then
          printError("Error: Input file not found.")
          return
      end
  
      local f = fs.open(inPath, "rb")
      if not f then
          printError("Error: Cannot open input file.")
          return
      end
      local packed = f.readAll()
      f.close()
  
      if not isCompressed(packed) then
          print("File is not compressed with lc.")
          return
      end
  
      local raw = decompress(packed)
      local fOut = fs.open(outPath, "wb")
      if not fOut then
          printError("Error: Cannot write output file.")
          return
      end
      fOut.write(raw)
      fOut.close()
  
      print(string.format("Decompressed: %d -> %d bytes", #packed, #raw))
  
  else
      -- Execution mode: lc <file> [script_args...]
      local scriptPath = mode
      if not fs.exists(scriptPath) or fs.isDir(scriptPath) then
          printError("Error: Script not found -> " .. tostring(scriptPath))
          return
      end
  
      local f = fs.open(scriptPath, "rb")
      if not f then
          printError("Error: Cannot open script -> " .. tostring(scriptPath))
          return
      end
      local content = f.readAll()
      f.close()
  
      local code = isCompressed(content) and decompress(content) or content
  
      -- Execution environment with transparent loadfile/dofile for compressed modules
      local execEnv = setmetatable({}, { __index = _ENV })
  
      execEnv.loadfile = function(path, loadMode, env)
          local lf = fs.open(path, "rb")
          if not lf then
              return nil, "Cannot open " .. tostring(path)
          end
          local data = lf.readAll()
          lf.close()
          if isCompressed(data) then
              data = decompress(data)
          end
          return load(data, "@" .. path, loadMode or "t", env or execEnv)
      end
  
      execEnv.dofile = function(path)
          local fn, err = execEnv.loadfile(path)
          if not fn then
              error(err, 2)
          end
          return fn()
      end
  
      local fn, err = load(code, "@" .. scriptPath, "t", execEnv)
      if not fn then
          printError("Syntax error: " .. tostring(err))
          return
      end
  
      local scriptArgs = {}
      for i = 2, #args do
          scriptArgs[#scriptArgs + 1] = args[i]
      end
  
      local ok, runErr = pcall(fn, table.unpack(scriptArgs))
      if not ok then
          printError(tostring(runErr))
      end
  end
  
 package.cfg:
  name=lua-compressor
  ver=0.1
  author=redbutton
  