local util = require("runway.util")

return {
  name = "just",
  files = { "justfile", "Justfile", ".justfile" },
  parse = function(path)
    local tasks = {}
    local comment, private = nil, false
    for _, line in ipairs(util.lines(path)) do
      if line:match("^#") then
        comment = line:match("^#+%s*(.*)")
      elseif line:match("^%[") then
        private = private or line:match("private") ~= nil
      else
        local header = line:match("^(@?[%a_][%w_-]*.*)$")
        local name, params = (header or ""):match("^@?([%a_][%w_-]*)([^:]*):")
        local assignment = header and header:match("^[^:]*:=")
        if name and not assignment and not private and not name:match("^_") then
          local required = false
          for param in params:gmatch("%S+") do
            required = required or not (param:match("=") or param:match("^%*"))
          end
          tasks[#tasks + 1] = { name = name, cmd = { "just", name }, desc = comment, args_required = required }
        end
        comment, private = nil, false
      end
    end
    return tasks
  end,
}
