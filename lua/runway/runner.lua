local config = require("runway.config")

local M = {}

local runs = {}
local order = 0

M.stop_timeout = 3000

function M.key(task)
  return table.concat({ task.provider or "", task.cwd or "", task.name }, "\0")
end

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "runway" })
end

local function is_task_window(win)
  return vim.b[vim.api.nvim_win_get_buf(win)].runway_buffer == true
end

local function task_window()
  local all = config.options.terminal.position == "tab"
  for _, win in ipairs(all and vim.api.nvim_list_wins() or vim.api.nvim_tabpage_list_wins(0)) do
    if is_task_window(win) then
      return win
    end
  end
end

local function open_window(buf)
  local opts = config.options.terminal
  local win = task_window()
  if win then
    vim.api.nvim_win_set_buf(win, buf)
    return win
  end
  if opts.position == "float" then
    local width = math.floor(vim.o.columns * 0.8)
    local height = math.floor(vim.o.lines * 0.7)
    win = vim.api.nvim_open_win(buf, false, {
      relative = "editor",
      width = width,
      height = height,
      row = math.floor((vim.o.lines - height) / 2),
      col = math.floor((vim.o.columns - width) / 2),
      border = "rounded",
    })
  elseif opts.position == "tab" then
    vim.cmd("tab sbuffer " .. buf)
    win = vim.api.nvim_get_current_win()
  else
    local vertical = opts.position == "right"
    local total = vertical and vim.o.columns or vim.o.lines
    local size = opts.size < 1 and math.floor(total * opts.size) or opts.size
    win = vim.api.nvim_open_win(buf, false, {
      split = vertical and "right" or "below",
      win = -1,
      width = vertical and size or nil,
      height = not vertical and size or nil,
    })
  end
  return win
end

local function display(buf, previous, focus)
  local win = open_window(buf)
  vim.api.nvim_win_set_cursor(win, { vim.api.nvim_buf_line_count(buf), 0 })
  if focus then
    vim.api.nvim_set_current_win(win)
  elseif vim.api.nvim_win_is_valid(previous) then
    vim.api.nvim_set_current_win(previous)
  end
end

local function alive(run)
  if vim.fn.has("win32") == 1 then
    return run.running
  end
  return run.running or vim.uv.kill(-run.pid, 0) == 0
end

local function signal(run)
  run.stopping = true
  if run.running then
    vim.fn.jobstop(run.job)
  elseif vim.fn.has("win32") == 0 then
    vim.uv.kill(-run.pid, "sigterm")
  end
end

local function kill(run)
  if vim.fn.has("win32") == 0 then
    vim.uv.kill(-run.pid, "sigkill")
  end
end

local function stop_and_wait(run)
  if not (run.running or run.stopping) then
    return true
  end
  local function gone()
    return not alive(run)
  end
  signal(run)
  if vim.wait(M.stop_timeout, gone, 20) then
    return true
  end
  kill(run)
  return vim.wait(1000, gone, 20)
end

function M.run(task, on_exit)
  local cmd = task.cmd
  local program = type(cmd) == "table" and cmd[1]
  if program then
    local path = program:match("^%./") and vim.fs.joinpath(task.cwd, program) or program
    if vim.fn.executable(path) ~= 1 then
      notify(("'%s' is not executable or not in PATH"):format(program), vim.log.levels.ERROR)
      return
    end
  end

  if task.cwd and vim.fn.isdirectory(task.cwd) == 0 then
    notify(("Directory no longer exists: %s"):format(task.cwd), vim.log.levels.ERROR)
    return
  end

  local key = M.key(task)
  local old = runs[key]
  if old and not stop_and_wait(old) then
    notify(("Could not stop the previous run of %s"):format(task.name), vim.log.levels.ERROR)
    return
  end

  local previous = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].runway_buffer = true
  local position = config.options.terminal.position
  local win = open_window(buf)
  if old and vim.api.nvim_buf_is_valid(old.buf) then
    vim.api.nvim_buf_delete(old.buf, { force = true })
  end

  order = order + 1
  local run = { key = key, task = task, buf = buf, order = order, running = true }
  vim.api.nvim_buf_call(buf, function()
    run.job = vim.fn.jobstart(cmd, {
      term = true,
      cwd = task.cwd,
      env = task.env,
      on_exit = function(_, code)
        run.running, run.code = false, code
        if run.stopping or runs[key] ~= run then
          return
        end
        if config.options.terminal.notify then
          local level = code == 0 and vim.log.levels.INFO or vim.log.levels.WARN
          notify(("%s exited with code %d"):format(task.name, code), level)
        end
        if on_exit then
          on_exit(code)
        end
      end,
    })
  end)
  run.pid = vim.fn.jobpid(run.job)
  runs[key] = run

  vim.bo[buf].bufhidden = "hide"
  vim.keymap.set("n", "q", M.hide, { buffer = buf, desc = "Hide task window" })
  vim.api.nvim_win_set_cursor(win, { vim.api.nvim_buf_line_count(buf), 0 })
  if config.options.terminal.focus or position == "float" then
    vim.api.nvim_set_current_win(win)
  elseif vim.api.nvim_win_is_valid(previous) then
    vim.api.nvim_set_current_win(previous)
  end
  return run.job, buf
end

function M.list()
  local result = {}
  for key, run in pairs(runs) do
    if vim.api.nvim_buf_is_valid(run.buf) then
      result[#result + 1] = run
    else
      runs[key] = nil
    end
  end
  table.sort(result, function(a, b)
    return a.order > b.order
  end)
  return result
end

function M.running(task)
  local run = runs[M.key(task)]
  if run and run.running and not run.stopping and vim.api.nvim_buf_is_valid(run.buf) then
    return run
  end
end

function M.show(run)
  if not vim.api.nvim_buf_is_valid(run.buf) then
    return
  end
  local position = config.options.terminal.position
  local focus = config.options.terminal.focus or position == "float" or position == "tab"
  display(run.buf, vim.api.nvim_get_current_win(), focus)
end

function M.hide()
  local found = false
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_is_valid(win) and is_task_window(win) then
      found = true
      if not pcall(vim.api.nvim_win_close, win, false) then
        vim.api.nvim_win_set_buf(win, vim.api.nvim_create_buf(true, false))
      end
    end
  end
  return found
end

function M.stop(only)
  local count = 0
  for _, run in ipairs(only and { only } or M.list()) do
    if run.running and not run.stopping then
      signal(run)
      count = count + 1
      vim.defer_fn(function()
        if alive(run) then
          kill(run)
        end
      end, M.stop_timeout)
    end
  end
  return count
end

function M.shutdown()
  local remaining = vim.tbl_filter(alive, M.list())
  vim.tbl_map(signal, remaining)
  local function gone()
    return not vim.iter(remaining):any(alive)
  end
  if not vim.wait(M.stop_timeout, gone, 20) then
    vim.tbl_map(kill, vim.tbl_filter(alive, remaining))
    vim.wait(1000, gone, 20)
  end
end

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = vim.api.nvim_create_augroup("runway_shutdown", { clear = true }),
  callback = M.shutdown,
})

return M
