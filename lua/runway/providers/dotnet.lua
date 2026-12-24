local util = require("runway.util")

return {
  name = "dotnet",
  files = function(name)
    return name:match("%.slnx?$") ~= nil or name:match("%.[cf]sproj$") ~= nil
  end,
  parse = function(path)
    local file = vim.fs.basename(path)
    local tasks = util.commands({ "dotnet" }, { "restore", "build", "test", "clean" })
    for _, task in ipairs(tasks) do
      task.cmd[#task.cmd + 1] = file
    end
    if file:match("proj$") then
      tasks[#tasks + 1] = { name = "run", cmd = { "dotnet", "run", "--project", file } }
    end
    return tasks
  end,
}
