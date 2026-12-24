local util = require("runway.util")

return {
  name = "gradle",
  files = { "build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts" },
  parse = function(_, dir, root)
    local gradle = "gradle"
    local current = dir
    while true do
      local wrapper = util.join(current, "gradlew")
      if util.exists(wrapper) then
        gradle = wrapper
        break
      end
      local parent = vim.fs.dirname(current)
      if current == root or parent == current then
        break
      end
      current = parent
    end
    return util.commands({ gradle }, { "build", "test", "clean", "run", "tasks" })
  end,
}
