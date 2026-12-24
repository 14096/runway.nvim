local repo = vim.fs.dirname(vim.fs.dirname(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p")))
vim.opt.runtimepath:prepend(repo)
package.path = repo .. "/lua/?.lua;" .. repo .. "/lua/?/init.lua;" .. package.path

local tests, temps = {}, {}

_G.test = function(name, fn)
  tests[#tests + 1] = { name = name, fn = fn }
end

_G.eq = function(expected, actual)
  if not vim.deep_equal(expected, actual) then
    error(("expected %s, got %s"):format(vim.inspect(expected), vim.inspect(actual)), 2)
  end
end

_G.project = function(files)
  local dir = vim.uv.fs_realpath(vim.fn.fnamemodify(vim.fn.tempname(), ":h")) .. "/" .. #temps .. "-" .. vim.uv.hrtime()
  vim.fn.mkdir(dir .. "/.git", "p")
  for path, content in pairs(files) do
    local full = dir .. "/" .. path
    vim.fn.mkdir(vim.fs.dirname(full), "p")
    local file = assert(io.open(full, "w"))
    file:write(content)
    file:close()
  end
  temps[#temps + 1] = dir
  return dir
end

for _, file in ipairs(vim.fn.glob(repo .. "/tests/*_spec.lua", true, true)) do
  dofile(file)
end

local failed = 0
for _, case in ipairs(tests) do
  require("runway.config").setup()
  local ok, err = xpcall(case.fn, debug.traceback)
  if not ok then
    failed = failed + 1
    io.write("FAIL " .. case.name .. "\n" .. err .. "\n")
  end
end
for _, dir in ipairs(temps) do
  vim.fn.delete(dir, "rf")
end
io.write(("\n%d passed, %d failed\n"):format(#tests - failed, failed))
os.exit(failed == 0 and 0 or 1)
