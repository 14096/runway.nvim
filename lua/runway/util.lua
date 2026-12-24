local M = {}

function M.join(dir, name)
  return vim.fs.joinpath(dir, name)
end

function M.exists(path)
  return vim.uv.fs_stat(path) ~= nil
end

function M.read(path)
  local file = io.open(path, "r")
  if not file then
    return nil
  end
  local content = file:read("*a")
  file:close()
  return content
end

function M.lines(path)
  local content = M.read(path) or ""
  return vim.split(content:gsub("\r\n", "\n"), "\n", { plain = true })
end

local function strip_jsonc(text)
  local out, i, n = {}, 1, #text
  while i <= n do
    local c, pair = text:sub(i, i), text:sub(i, i + 1)
    if c == '"' then
      local j = i + 1
      while j <= n and text:sub(j, j) ~= '"' do
        j = j + (text:sub(j, j) == "\\" and 2 or 1)
      end
      out[#out + 1] = text:sub(i, j)
      i = j + 1
    elseif pair == "//" then
      i = text:find("\n", i, true) or n + 1
    elseif pair == "/*" then
      local _, stop = text:find("*/", i + 2, true)
      i = (stop or n) + 1
    else
      if c == "}" or c == "]" then
        local k = #out
        while k > 0 and out[k]:match("^%s$") do
          k = k - 1
        end
        if out[k] == "," then
          table.remove(out, k)
        end
      end
      out[#out + 1] = c
      i = i + 1
    end
  end
  return table.concat(out)
end

function M.json(path)
  local data = vim.json.decode(strip_jsonc(M.read(path) or ""), { luanil = { object = true, array = true } })
  assert(type(data) == "table", "expected a JSON object")
  return data
end

function M.sorted_keys(tbl)
  local keys = type(tbl) == "table" and vim.tbl_keys(tbl) or {}
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  return keys
end

function M.commands(prefix, names)
  return vim.tbl_map(function(name)
    local cmd = vim.list_extend(vim.deepcopy(prefix), vim.split(name, " ", { trimempty = true }))
    return { name = name, cmd = cmd }
  end, names)
end

return M
