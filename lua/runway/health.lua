local M = {}

function M.check()
  vim.health.start("runway")
  if vim.fn.has("nvim-0.11") == 1 then
    vim.health.ok("Neovim >= 0.11")
  else
    vim.health.error("Neovim >= 0.11 is required")
  end
  local tasks, errors = require("runway.detect").tasks(vim.fn.getcwd())
  for _, err in ipairs(errors) do
    vim.health.warn("Could not parse " .. err)
  end
  vim.health.info(("%d task(s) found from the current directory"):format(#tasks))
  local checked = {}
  for _, task in ipairs(tasks) do
    local program = task.cmd[1]
    if not checked[program] and not program:match("^%./") then
      checked[program] = true
      if vim.fn.executable(program) == 1 then
        vim.health.ok(program .. " found")
      else
        vim.health.warn(program .. " not found in PATH")
      end
    end
  end
end

return M
