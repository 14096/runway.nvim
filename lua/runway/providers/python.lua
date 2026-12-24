local util = require("runway.util")

local script_sections = {
  ["project.scripts"] = true,
  ["tool.poetry.scripts"] = true,
  ["tool.pdm.scripts"] = "pdm",
  ["tool.poe.tasks"] = "poe",
}

local function scan(path)
  local sections, scripts = {}, {}
  local section, open = "", 0
  for _, line in ipairs(util.lines(path)) do
    local header = open == 0 and line:match("^%s*%[%[?%s*([^%[%]]-)%s*%]%]?%s*$")
    if header then
      section = header
      sections[section] = true
      local sub = section:match("^tool%.poe%.tasks%.([%w_-]+)$")
      if sub then
        scripts[#scripts + 1] = { name = sub, kind = "poe" }
      end
    else
      local key = open == 0 and (line:match("^%s*([%w_-]+)%s*=") or line:match('^%s*"([^"]+)"%s*='))
      if key and script_sections[section] and key ~= "_" then
        scripts[#scripts + 1] = { name = key, kind = script_sections[section] }
      end
      local code = line:gsub('"[^"]*"', ""):gsub("'[^']*'", ""):gsub("#.*", "")
      local _, opened = code:gsub("[%[{]", "")
      local _, closed = code:gsub("[%]}]", "")
      open = math.max(0, open + opened - closed)
    end
  end
  return sections, scripts
end

local function manager(dir, sections)
  if util.exists(util.join(dir, "uv.lock")) then
    return "uv"
  elseif util.exists(util.join(dir, "poetry.lock")) or sections["tool.poetry"] then
    return "poetry"
  elseif util.exists(util.join(dir, "pdm.lock")) then
    return "pdm"
  end
end

return {
  name = "python",
  files = { "pyproject.toml", "requirements.txt", "setup.py" },
  parse = function(path, dir)
    local sections, scripts = {}, {}
    if vim.fs.basename(path) == "pyproject.toml" then
      sections, scripts = scan(path)
    end
    local pm = manager(dir, sections)
    local run = pm and { pm, "run" } or {}
    local function with(...)
      return vim.list_extend(vim.deepcopy(run), { ... })
    end

    local tasks = {}
    if pm then
      tasks[#tasks + 1] = { name = "install", cmd = { pm, pm == "uv" and "sync" or "install" } }
    elseif util.exists(util.join(dir, "requirements.txt")) then
      tasks[#tasks + 1] = { name = "install", cmd = { "python3", "-m", "pip", "install", "-r", "requirements.txt" } }
    end
    for _, script in ipairs(scripts) do
      local cmd
      if script.kind == "poe" then
        cmd = with("poe", script.name)
      elseif script.kind == "pdm" then
        cmd = { "pdm", "run", script.name }
      else
        cmd = with(script.name)
      end
      tasks[#tasks + 1] = { name = script.name, cmd = cmd }
    end
    local has_pytest = sections["tool.pytest.ini_options"]
      or util.exists(util.join(dir, "pytest.ini"))
      or util.exists(util.join(dir, "tests"))
    if has_pytest then
      tasks[#tasks + 1] = { name = "pytest", cmd = with("pytest") }
    end
    return tasks
  end,
}
