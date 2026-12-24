local config = require("runway.config")

local M = {}

M.builtin = {
  "make",
  "just",
  "taskfile",
  "node",
  "deno",
  "cargo",
  "go",
  "python",
  "composer",
  "rake",
  "mix",
  "gradle",
  "maven",
  "cmake",
  "dotnet",
  "compose",
}

function M.list()
  local result = {}
  for _, name in ipairs(M.builtin) do
    if not config.options.providers[name] then
      result[#result + 1] = require("runway.providers." .. name)
    end
  end
  for _, name in ipairs(require("runway.util").sorted_keys(config.options.providers)) do
    local provider = config.options.providers[name]
    result[#result + 1] = vim.tbl_extend("keep", { name = name }, provider)
  end
  return vim.tbl_filter(function(provider)
    return not vim.tbl_contains(config.options.disabled, provider.name)
  end, result)
end

return M
