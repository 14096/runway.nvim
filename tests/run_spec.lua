vim.cmd("runtime plugin/runway.lua")

local runway = require("runway")
local runner = require("runway.runner")

local function output(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
end

local function custom(cwd, cmd)
  return { provider = "t", name = "t", cwd = cwd, cmd = cmd }
end

test("runner: runs in the task directory and reports the exit code", function()
  require("runway.config").setup({ terminal = { notify = false } })
  local dir = project({ ["marker.txt"] = "" })
  local window = vim.api.nvim_get_current_win()
  local code
  local _, buf = runner.run(custom(dir, { "sh", "-c", "ls; exit 3" }), function(c)
    code = c
  end)
  assert(vim.wait(5000, function()
    return code ~= nil and output(buf):find("marker.txt") ~= nil
  end))
  eq(3, code)
  eq(window, vim.api.nvim_get_current_win())
end)

test("runner: rerunning replaces the buffer and reuses the window", function()
  require("runway.config").setup({ terminal = { notify = false } })
  local dir = project({})
  local _, first = runner.run(custom(dir, { "sleep", "5" }))
  local windows = #vim.api.nvim_list_wins()
  local _, second = runner.run(custom(dir, { "sleep", "5" }))
  eq(false, vim.api.nvim_buf_is_valid(first))
  eq(true, vim.api.nvim_buf_is_valid(second))
  eq(windows, #vim.api.nvim_list_wins())
  eq(1, runner.stop())
end)

test("runner: tab position reuses its tab", function()
  require("runway.config").setup({ terminal = { position = "tab", notify = false } })
  local dir = project({})
  runner.run(custom(dir, { "sleep", "5" }))
  local tabs = #vim.api.nvim_list_tabpages()
  runner.run(custom(dir, { "sleep", "5" }))
  eq(tabs, #vim.api.nvim_list_tabpages())
  runner.stop()
  vim.cmd("tabonly")
end)

test("runner: missing executable does not open a window", function()
  local windows, notify = #vim.api.nvim_list_wins(), vim.notify
  vim.notify = function() end
  local job = runner.run(custom(project({}), { "definitely-not-a-program" }))
  vim.notify = notify
  eq(nil, job)
  eq(windows, #vim.api.nvim_list_wins())
end)

test("runner: a deleted directory does not open a window", function()
  local windows, notify = #vim.api.nvim_list_wins(), vim.notify
  vim.notify = function() end
  local job = runner.run(custom("/does/not/exist", { "true" }))
  vim.notify = notify
  eq(nil, job)
  eq(windows, #vim.api.nvim_list_wins())
end)

test("extra arguments are separated for npm and composer", function()
  local dir = project({
    ["package.json"] = '{"scripts":{"t":"x"}}',
    ["composer.json"] = '{"scripts":{"c":"x"}}',
  })
  local ran, run, cwd = {}, runner.run, vim.fn.getcwd()
  vim.cmd.cd(dir)
  runner.run = function(t)
    ran[#ran + 1] = t.cmd
  end
  local ok, err = pcall(function()
    runway.run("node:t", { "-v" })
    runway.run("node:t")
    runway.run("composer:c", { "-v" })
    eq({
      { "npm", "run", "t", "--", "-v" },
      { "npm", "run", "t" },
      { "composer", "run-script", "c", "--", "-v" },
    }, ran)
  end)
  runner.run = run
  vim.cmd.cd(cwd)
  assert(ok, err)
end)

test("picker, last, run by name and required arguments", function()
  local dir = project({})
  require("runway.config").setup({
    providers = {
      fake = {
        files = function()
          return true
        end,
        parse = function()
          return { { name = "greet", cmd = { "echo" }, args_required = true } }
        end,
      },
    },
  })
  vim.fn.writefile({}, dir .. "/x")
  local ran, select, input, run, cwd = {}, vim.ui.select, vim.ui.input, runner.run, vim.fn.getcwd()
  vim.cmd.cd(dir)
  vim.ui.select = function(items, opts, choose)
    eq("[fake] greet", opts.format_item(items[1]))
    choose(items[1])
  end
  vim.ui.input = function(_, confirm)
    confirm("a b")
  end
  runner.run = function(t)
    ran[#ran + 1] = t.cmd
  end
  local ok, err = pcall(function()
    runway.pick()
    runway.last()
    vim.cmd("Runway fake:greet c")
    eq({ { "echo", "a", "b" }, { "echo", "a", "b" }, { "echo", "c" } }, ran)
    eq({ "fake:greet" }, runway.complete("fake"))
  end)
  vim.ui.select, vim.ui.input, runner.run = select, input, run
  vim.cmd.cd(cwd)
  assert(ok, err)
end)

local function alive(pid)
  return vim.uv.kill(pid, 0) == 0
end

local function slow_server(dir, delay)
  local child = ("trap 'sleep %s; exit' HUP TERM; echo $$ >> pids; while :; do sleep 0.1; done"):format(delay)
  return custom(dir, { "sh", "-c", 'sh -c "$0" & wait', child })
end

local function pids(dir, count)
  local file = dir .. "/pids"
  assert(vim.wait(5000, function()
    return vim.fn.filereadable(file) == 1 and #vim.fn.readfile(file) >= count
  end))
  return vim.tbl_map(tonumber, vim.fn.readfile(file))
end

test("restart: waits until the previous child processes are gone", function()
  local dir = project({})
  local server = slow_server(dir, "0.5")
  runner.run(server)
  local first = pids(dir, 1)[1]
  runner.run(server)
  eq(false, alive(first))
  local second = pids(dir, 2)[2]
  runner.stop()
  runner.run(server)
  eq(false, alive(second))
  runner.stop()
end)

test("restart: kills children that ignore the signals", function()
  local dir = project({})
  local server = slow_server(dir, "30")
  runner.stop_timeout = 300
  runner.run(server)
  local first = pids(dir, 1)[1]
  runner.run(server)
  eq(false, alive(first))
  pids(dir, 2)
  runner.run(custom(dir, { "true" }))
  runner.stop_timeout = 3000
end)

test("quitting Neovim leaves no process behind", function()
  local dir = project({})
  local repo = vim.fs.dirname(vim.fs.dirname(vim.api.nvim_get_runtime_file("lua/runway/runner.lua", false)[1]))
  repo = vim.fs.dirname(repo)
  local script = dir .. "/quit.lua"
  local server = slow_server(dir, "0.5")
  vim.fn.writefile({
    ("vim.opt.rtp:prepend(%q)"):format(repo),
    ("require('runway.runner').run(%s)"):format(vim.inspect(server, { newline = " ", indent = "" })),
    "vim.wait(5000, function() return vim.fn.filereadable('pids') == 1 and #vim.fn.readfile('pids') > 0 end)",
    "vim.cmd('qa!')",
  }, script)
  local child = { vim.v.progpath, "--headless", "-u", "NONE", "-i", "NONE", "-c", "luafile " .. script }
  eq(0, vim.system(child, { cwd = dir, timeout = 15000 }):wait().code)
  eq(false, alive(pids(dir, 1)[1]))
end)

test("stop: kills children that ignore the signals", function()
  local dir = project({})
  runner.stop_timeout = 300
  runner.run(slow_server(dir, "30"))
  local child = pids(dir, 1)[1]
  runner.stop()
  assert(vim.wait(3000, function()
    return not alive(child)
  end))
  runner.stop_timeout = 3000
end)

test("hiding keeps the task running and toggle brings it back", function()
  require("runway.config").setup({ terminal = { position = "float", notify = false } })
  for _, run in ipairs(runner.list()) do
    vim.api.nvim_buf_delete(run.buf, { force = true })
  end
  local server = custom(project({}), { "sleep", "5" })
  local windows = #vim.api.nvim_list_wins()
  local job, buf = runner.run(server)
  vim.api.nvim_feedkeys("q", "xt", false)
  eq(windows, #vim.api.nvim_list_wins())
  eq(-1, vim.fn.jobwait({ job }, 0)[1])
  runway.toggle()
  eq(buf, vim.api.nvim_get_current_buf())
  eq(job, runner.running(server).job)
  runway.toggle()
  eq(windows, #vim.api.nvim_list_wins())
  runner.stop()
  eq(nil, runner.running(server))
end)

test("picker: a running task is marked and can be shown or stopped", function()
  require("runway.config").setup({ terminal = { notify = false } })
  local server = custom(project({}), { "sleep", "5" })
  runner.run(server)
  runner.hide()
  local select, choice = vim.ui.select, nil
  vim.ui.select = function(items, opts, choose)
    if opts.kind == "runway" then
      for _, item in ipairs(items) do
        if item.cwd == server.cwd then
          assert(vim.startswith(opts.format_item(item), "● "))
          return choose(item)
        end
      end
      error("running task not listed")
    end
    eq({ "Show output", "Restart", "Stop" }, items)
    choose(choice)
  end
  local ok, err = pcall(function()
    choice = "Show output"
    local windows = #vim.api.nvim_list_wins()
    runway.pick()
    assert(vim.wait(1000, function()
      return #vim.api.nvim_list_wins() == windows + 1
    end))
    choice = "Stop"
    runway.pick()
    assert(vim.wait(1000, function()
      return runner.running(server) == nil
    end))
  end)
  vim.ui.select = select
  runner.hide()
  assert(ok, err)
end)

test("setup: maps the configured keys and removes old ones", function()
  runway.setup({ keys = { pick = "gzp", last = false } })
  eq("Pick task", vim.fn.maparg("gzp", "n", false, true).desc)
  runway.setup({ keys = { pick = "gzq", last = false } })
  eq("", vim.fn.maparg("gzp", "n"))
end)
