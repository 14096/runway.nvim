local util = require("runway.util")

local lockfiles = {
  { "bun.lock", "bun" },
  { "bun.lockb", "bun" },
  { "pnpm-lock.yaml", "pnpm" },
  { "yarn.lock", "yarn" },
  { "package-lock.json", "npm" },
}

local function manager(dir, package, root)
  if type(package.packageManager) == "string" then
    local name = package.packageManager:match("^(%a+)@")
    if name == "npm" or name == "pnpm" or name == "yarn" or name == "bun" then
      return name
    end
  end
  while true do
    for _, lock in ipairs(lockfiles) do
      if util.exists(util.join(dir, lock[1])) then
        return lock[2]
      end
    end
    local parent = vim.fs.dirname(dir)
    if dir == root or parent == dir then
      return "npm"
    end
    dir = parent
  end
end

return {
  name = "node",
  files = { "package.json" },
  parse = function(path, dir, root)
    local package = util.json(path)
    local pm = manager(dir, package, root)
    local tasks = { { name = "install", cmd = { pm, "install" } } }
    for _, name in ipairs(util.sorted_keys(package.scripts)) do
      tasks[#tasks + 1] = {
        name = name,
        cmd = { pm, "run", name },
        desc = tostring(package.scripts[name]),
        args_separator = pm == "npm" and "--" or nil,
      }
    end
    return tasks
  end,
}
