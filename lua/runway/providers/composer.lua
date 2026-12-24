local util = require("runway.util")

return {
  name = "composer",
  files = { "composer.json" },
  parse = function(path)
    local data = util.json(path)
    local tasks = { { name = "install", cmd = { "composer", "install" } } }
    for _, name in ipairs(util.sorted_keys(data.scripts)) do
      local desc = (data["scripts-descriptions"] or {})[name]
      tasks[#tasks + 1] = { name = name, cmd = { "composer", "run-script", name }, desc = desc, args_separator = "--" }
    end
    return tasks
  end,
}
