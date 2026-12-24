local config = require("runway.config")
local detect = require("runway.detect")
local runner = require("runway.runner")

local M = {}

local last

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "runway" })
end

local function collect()
  local tasks, errors = detect.tasks()
  for _, err in ipairs(errors) do
    notify("Could not parse " .. err, vim.log.levels.WARN)
  end
  return tasks
end

function M.format(task)
  local text = ("%s[%s] %s"):format(runner.running(task) and "● " or "", task.provider, task.name)
  if task.relative and task.relative ~= "" then
    text = text .. " (" .. task.relative .. ")"
  end
  if task.desc and task.desc ~= "" then
    text = text .. " - " .. vim.fn.strcharpart(task.desc:gsub("%s+", " "), 0, 60)
  end
  return text
end

local function execute(task, args)
  local function start(extra)
    local final = vim.deepcopy(task)
    if #extra > 0 and final.args_separator then
      table.insert(final.cmd, final.args_separator)
    end
    vim.list_extend(final.cmd, extra)
    last = final
    final.args_required = false
    runner.run(final)
  end
  if args and #args > 0 then
    start(args)
  elseif task.args_required then
    vim.ui.input({ prompt = "Arguments for " .. task.name .. ": " }, function(input)
      if input then
        start(vim.split(input, "%s+", { trimempty = true }))
      end
    end)
  else
    start({})
  end
end

local function manage(run)
  local actions = { "Show output", "Restart", "Stop" }
  vim.ui.select(actions, { prompt = run.task.name .. " is running" }, function(action)
    if action == "Show output" then
      runner.show(run)
    elseif action == "Restart" then
      runner.run(run.task)
    elseif action == "Stop" then
      runner.stop(run)
    end
  end)
end

function M.pick()
  local tasks = collect()
  local listed = {}
  for _, task in ipairs(tasks) do
    listed[runner.key(task)] = true
  end
  for _, run in ipairs(runner.list()) do
    if not listed[run.key] and runner.running(run.task) then
      local other = vim.deepcopy(run.task)
      other.relative = vim.fn.fnamemodify(other.cwd, ":~")
      tasks[#tasks + 1] = other
    end
  end
  if #tasks == 0 then
    notify("No tasks found", vim.log.levels.WARN)
    return
  end
  vim.ui.select(tasks, { prompt = "Run task", format_item = M.format, kind = "runway" }, function(task)
    if not task then
      return
    end
    local run = runner.running(task)
    if run then
      vim.schedule(function()
        manage(run)
      end)
    else
      execute(task)
    end
  end)
end

function M.toggle()
  if runner.hide() then
    return
  end
  local runs = runner.list()
  if #runs == 0 then
    notify("No task has been run yet", vim.log.levels.WARN)
  elseif #runs == 1 then
    runner.show(runs[1])
  else
    local function format(run)
      local status = runner.running(run.task) and "running" or "finished"
      local dir = vim.fn.fnamemodify(run.task.cwd, ":~")
      return ("[%s] %s (%s) - %s"):format(run.task.provider, run.task.name, dir, status)
    end
    vim.ui.select(runs, { prompt = "Show task", format_item = format }, function(run)
      if run then
        runner.show(run)
      end
    end)
  end
end

function M.run(name, args)
  local tasks = collect()
  for _, key in ipairs({ "full", "short" }) do
    for _, task in ipairs(tasks) do
      local candidate = key == "full" and task.provider .. ":" .. task.name or task.name
      if candidate == name then
        execute(task, args)
        return true
      end
    end
  end
  notify("Task not found: " .. name, vim.log.levels.ERROR)
  return false
end

function M.last()
  if last then
    runner.run(last)
  else
    M.pick()
  end
end

function M.stop()
  notify(("Stopped %d task(s)"):format(runner.stop()))
end

function M.complete(lead)
  local result = {}
  for _, task in ipairs((detect.tasks())) do
    local full = task.provider .. ":" .. task.name
    if not full:find(" ") and vim.startswith(full, lead) then
      result[#result + 1] = full
    end
  end
  return result
end

local mapped = {}

function M.setup(opts)
  local options = config.setup(opts)
  for _, lhs in ipairs(mapped) do
    pcall(vim.keymap.del, "n", lhs)
  end
  mapped = {}
  local keys = options.keys or {}
  local maps = {
    { keys.pick, M.pick, "Pick task" },
    { keys.last, M.last, "Run last task" },
    { keys.toggle, M.toggle, "Toggle task window" },
  }
  for _, map in ipairs(maps) do
    if map[1] then
      vim.keymap.set("n", map[1], map[2], { desc = map[3] })
      mapped[#mapped + 1] = map[1]
    end
  end
end

return M
