local util = require("runway.util")

return {
  name = "make",
  files = { "GNUmakefile", "makefile", "Makefile" },
  parse = function(path)
    local tasks, seen = {}, {}
    local comment, in_define = nil, false
    for _, line in ipairs(util.lines(path)) do
      if in_define then
        in_define = not line:match("^%s*endef")
      elseif line:match("^%s*define%s") or line:match("^%s*export%s+define%s") then
        in_define = true
      elseif line:match("^##%s*") then
        comment = line:match("^##%s*(.*)")
      else
        local targets, rest = line:match("^([^%s#:=][^#:=]*):(.*)$")
        if targets and not rest:match("^:?:?=") and not rest:match("^[^#;]-=") then
          local desc = rest:match("##%s*(.*)") or comment
          for name in targets:gmatch("%S+") do
            if not name:match("^%.") and not name:match("[%%$()]") then
              if not seen[name] then
                seen[name] = { name = name, cmd = { "make", name }, desc = desc }
                tasks[#tasks + 1] = seen[name]
              else
                seen[name].desc = seen[name].desc or desc
              end
            end
          end
        end
        comment = nil
      end
    end
    return tasks
  end,
}
