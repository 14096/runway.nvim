local config = require("runway.config")
local providers = require("runway.providers")
local util = require("runway.util")

local M = {}

function M.start_dir()
  local name = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype == "" and name ~= "" then
    local dir = vim.fs.dirname(name)
    if util.exists(dir) then
      return dir
    end
  end
  return vim.fn.getcwd()
end

function M.directories(start)
  local home = vim.fs.normalize(vim.uv.os_homedir() or "")
  local dir = vim.fs.normalize(vim.fn.fnamemodify(start, ":p")):gsub("(.)/$", "%1")
  local dirs = {}
  while true do
    dirs[#dirs + 1] = dir
    for _, marker in ipairs(config.options.root_markers) do
      if util.exists(util.join(dir, marker)) then
        return dirs, dir
      end
    end
    local parent = vim.fs.dirname(dir)
    if parent == dir or parent == home then
      return dirs, dir
    end
    dir = parent
  end
end

local function find(provider, dir, entries)
  if type(provider.files) == "function" then
    for _, name in ipairs(entries) do
      if provider.files(name) then
        return util.join(dir, name)
      end
    end
  else
    for _, name in ipairs(provider.files) do
      if vim.tbl_contains(entries, name) then
        return util.join(dir, name)
      end
    end
  end
end

local function entries_of(dir)
  local entries = {}
  for name, kind in vim.fs.dir(dir) do
    if kind ~= "directory" then
      entries[#entries + 1] = name
    end
  end
  table.sort(entries)
  return entries
end

function M.tasks(start)
  local dirs, root = M.directories(start or M.start_dir())
  local tasks, errors = {}, {}
  local active = providers.list()
  for _, dir in ipairs(dirs) do
    local entries = entries_of(dir)
    for _, provider in ipairs(active) do
      local path = find(provider, dir, entries)
      if path then
        local ok, result = pcall(provider.parse, path, dir, root)
        if ok then
          for _, task in ipairs(result or {}) do
            task.provider = provider.name
            task.cwd = task.cwd or dir
            task.file = path
            task.relative = dir == root and "" or dir:sub(#root + 1):gsub("^/", "")
            tasks[#tasks + 1] = task
          end
        else
          errors[#errors + 1] = ("%s: %s"):format(path, result)
        end
      end
    end
  end
  return tasks, errors
end

return M
