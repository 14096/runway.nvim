local util = require("runway.util")

return {
  name = "mix",
  files = { "mix.exs" },
  parse = function()
    return util.commands({ "mix" }, { "deps.get", "compile", "test", "format" })
  end,
}
