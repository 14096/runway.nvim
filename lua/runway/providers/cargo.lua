local util = require("runway.util")

return {
  name = "cargo",
  files = { "Cargo.toml" },
  parse = function()
    return util.commands({ "cargo" }, { "build", "run", "test", "check", "clippy", "fmt", "build --release" })
  end,
}
