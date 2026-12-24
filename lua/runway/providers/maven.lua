local util = require("runway.util")

return {
  name = "maven",
  files = { "pom.xml" },
  parse = function(_, dir)
    local mvn = util.exists(util.join(dir, "mvnw")) and "./mvnw" or "mvn"
    return util.commands({ mvn }, { "compile", "test", "package", "verify", "install", "clean" })
  end,
}
