local util = require("runway.util")

local function unquote(value)
  return (value:gsub("^[\"']", ""):gsub("[\"']%s*$", ""))
end

return {
  name = "taskfile",
  files = {
    "Taskfile.yml",
    "Taskfile.yaml",
    "taskfile.yml",
    "taskfile.yaml",
    "Taskfile.dist.yml",
    "Taskfile.dist.yaml",
  },
  parse = function(path)
    local tasks = {}
    local in_tasks, indent, current = false, nil, nil
    for _, line in ipairs(util.lines(path)) do
      local spaces, content = line:match("^( *)(.*)$")
      if content == "" or content:match("^#") then
      elseif #spaces == 0 then
        in_tasks = content:match("^tasks:%s*$") ~= nil
      elseif in_tasks then
        indent = indent or #spaces
        if #spaces == indent then
          local name = content:match("^(.-):%s") or content:match("^(.-):$")
          current = nil
          if name then
            name = unquote(name)
            current = { name = name, cmd = { "task", name } }
            if not name:match("%*") then
              tasks[#tasks + 1] = current
            end
          end
        elseif current then
          local desc = content:match("^desc:%s*(.+)$")
          if desc then
            current.desc = unquote(desc)
          elseif content:match("^internal:%s*true") then
            if tasks[#tasks] == current then
              table.remove(tasks)
            end
            current = nil
          end
        end
      end
    end
    return tasks
  end,
}
