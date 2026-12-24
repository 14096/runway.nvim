local util = require("runway.util")

return {
  name = "go",
  files = { "go.mod" },
  parse = function(_, dir)
    local names = { "build ./...", "test ./...", "vet ./...", "fmt ./...", "mod tidy" }
    if util.exists(util.join(dir, "main.go")) then
      table.insert(names, 1, "run .")
    end
    return util.commands({ "go" }, names)
  end,
}
