local util = require("runway.util")

return {
  name = "rake",
  files = { "Rakefile", "rakefile", "Rakefile.rb" },
  parse = function(path, dir)
    local prefix = util.exists(util.join(dir, "Gemfile")) and { "bundle", "exec", "rake" } or { "rake" }
    local tasks, stack, desc = {}, {}, nil
    for _, line in ipairs(util.lines(path)) do
      local indent = #line:match("^%s*")
      local namespace = line:match("^%s*namespace%s+[:\"']?([%w_]+)")
      local name = line:match("^%s*task%s*%(?%s*[:\"']?([%w_]+)")
      desc = line:match("^%s*desc%s*%(?%s*[\"'](.-)[\"']") or desc
      if namespace then
        stack[#stack + 1] = { name = namespace, indent = indent }
      elseif #stack > 0 and line:match("^%s*end%s*$") and indent == stack[#stack].indent then
        table.remove(stack)
      elseif name then
        local parts = vim.tbl_map(function(item)
          return item.name
        end, stack)
        parts[#parts + 1] = name
        local full = table.concat(parts, ":")
        local cmd = vim.list_extend(vim.deepcopy(prefix), { full })
        tasks[#tasks + 1] = { name = full, cmd = cmd, desc = desc }
        desc = nil
      end
    end
    return tasks
  end,
}
