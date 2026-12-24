local M = {}

M.defaults = {
  keys = {
    pick = "<leader>tt",
    last = "<leader>tl",
    toggle = "<leader>to",
  },
  terminal = {
    position = "bottom",
    size = 0.3,
    focus = false,
    notify = true,
  },
  root_markers = { ".git", ".hg", ".jj", ".svn" },
  disabled = {},
  providers = {},
}

M.options = vim.deepcopy(M.defaults)

function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts or {})
  return M.options
end

return M
