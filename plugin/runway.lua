if vim.g.loaded_runway then
  return
end
vim.g.loaded_runway = true

vim.api.nvim_create_user_command("Runway", function(opts)
  local runway = require("runway")
  if #opts.fargs == 0 then
    runway.pick()
  else
    runway.run(opts.fargs[1], vim.list_slice(opts.fargs, 2))
  end
end, {
  nargs = "*",
  desc = "Pick or run a project task",
  complete = function(lead, line)
    if line:match("^%s*%S+%s+%S+%s") then
      return {}
    end
    return require("runway").complete(lead)
  end,
})

vim.api.nvim_create_user_command("RunwayLast", function()
  require("runway").last()
end, { desc = "Run the last task again" })

vim.api.nvim_create_user_command("RunwayToggle", function()
  require("runway").toggle()
end, { desc = "Show or hide the task window" })

vim.api.nvim_create_user_command("RunwayStop", function()
  require("runway").stop()
end, { desc = "Stop running tasks" })

vim.keymap.set("n", "<Plug>(runway-pick)", function()
  require("runway").pick()
end)
vim.keymap.set("n", "<Plug>(runway-last)", function()
  require("runway").last()
end)
vim.keymap.set("n", "<Plug>(runway-toggle)", function()
  require("runway").toggle()
end)
