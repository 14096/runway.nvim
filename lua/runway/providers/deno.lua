local util = require("runway.util")

return {
  name = "deno",
  files = { "deno.json", "deno.jsonc" },
  parse = function(path)
    local scripts = util.json(path).tasks
    return vim.tbl_map(function(name)
      local script = scripts[name]
      local desc = type(script) == "table" and (script.description or script.command) or script
      return { name = name, cmd = { "deno", "task", name }, desc = desc and tostring(desc) }
    end, util.sorted_keys(scripts))
  end,
}
