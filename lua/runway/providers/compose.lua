local util = require("runway.util")

return {
  name = "compose",
  files = { "compose.yaml", "compose.yml", "docker-compose.yaml", "docker-compose.yml" },
  parse = function()
    return util.commands({ "docker", "compose" }, { "up", "up -d", "down", "build", "logs -f", "ps" })
  end,
}
